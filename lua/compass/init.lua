local M = {}

local config = {
  keymap = nil, -- e.g. "<leader>nn"; maps it in normal mode to :Compass
}

-- The keyboard, row by row. `indent` shifts a row right (in screen cells) so
-- the rows are staggered like a real keyboard. Keycaps show what's printed on
-- the key, not the shifted symbol ($ lives on 4).
local ROWS = {
  { indent = 0, keys = { "`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" } },
  { indent = 2, keys = { "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]" } },
  { indent = 3, keys = { "a", "s", "d", "f", "g", "h", "j", "k", "l", ";", "'" } },
  { indent = 5, keys = { "z", "x", "c", "v", "b", "n", "m", ",", ".", "/" } },
}

-- What the motions do. Each group has its own highlight group, linked to a
-- standard one so the card follows whatever colorscheme is active. `legend`
-- lists the motions as typed (with Shift: $ is ⇧4) and what they do.
local GROUPS = {
  {
    name = "step",
    hl = "CompassStep",
    link = "String",
    legend = { { "h j k l", "← ↓ ↑ →" } },
  },
  {
    name = "word",
    hl = "CompassWord",
    link = "Function",
    legend = { { "w b e", "next · back · end" } },
  },
  {
    name = "line",
    hl = "CompassLine",
    link = "Type",
    legend = {
      { "0 ^ $", "start · first · end" },
      { "f t", "find · till char" },
      { "; ,", "repeat f t · back" },
    },
  },
  {
    name = "screen",
    hl = "CompassScreen",
    link = "Constant",
    legend = {
      { "H M L", "top · mid · bottom" },
      { "{ }", "paragraph up · down" },
      { "^d ^u", "half page down · up" },
    },
  },
  {
    name = "file",
    hl = "CompassFile",
    link = "Keyword",
    legend = { { "gg G", "top · end" }, { "%", "matching bracket" } },
  },
}

-- Which keycap lights up in which group. A key with both a lowercase and a
-- Shift motion (h = step, H = screen) takes the lowercase group.
local KEY_GROUP = {
  h = "step", j = "step", k = "step", l = "step",
  w = "word", b = "word", e = "word",
  ["0"] = "line", ["4"] = "line", ["6"] = "line", f = "line", t = "line", -- 0 $ ^ f t
  [";"] = "line", [","] = "line",
  m = "screen", ["["] = "screen", ["]"] = "screen", d = "screen", u = "screen", -- M { } ^d ^u
  g = "file", ["5"] = "file", -- gg G %
}

local DIM = "NonText" -- keys that aren't navigation keys
local BOLD = "@markup.strong" -- built-in bold-only group, stacked on a color

local MARGIN = " " -- space between the popup border and the keyboard
local GAP = "    " -- space between the keyboard and the legend beside it

local popup_win = nil
local saved_guicursor = nil -- the user's 'guicursor' while the popup hides it
local ns = vim.api.nvim_create_namespace("compass")

local function notify(msg, level)
  vim.notify("compass.nvim: " .. msg, level or vim.log.levels.INFO)
end

local function hl_for(key)
  for _, group in ipairs(GROUPS) do
    if group.name == KEY_GROUP[key] then
      return group.hl
    end
  end
  return DIM
end

-- `default = true` keeps any color the user set for these groups themselves.
-- A new colorscheme clears all highlights, so they're set again on ColorScheme.
local function set_highlights()
  for _, group in ipairs(GROUPS) do
    vim.api.nvim_set_hl(0, group.hl, { link = group.link, default = true })
  end
  -- A cursor drawn with blend=100 is fully transparent: Nvim hides it
  -- (see :h tui-cursor-shape). `reverse` is there because a group with only
  -- blend is easy to lose: nvim_get_hl() doesn't even report it.
  vim.api.nvim_set_hl(0, "CompassCursor", { reverse = true, blend = 100 })
end
set_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("compass_highlights", { clear = true }),
  callback = set_highlights,
})

-- The card isn't for moving around in, so the cursor would only sit on the
-- first keycap. Hide it in the modes you can be in on the card; command-line
-- mode keeps it, so typing a : command still shows where you are.
local function hide_cursor()
  if saved_guicursor == nil then
    saved_guicursor = vim.o.guicursor
    local hidden = "n-v-ve-o:CompassCursor"
    vim.o.guicursor = saved_guicursor == "" and hidden or saved_guicursor .. "," .. hidden
  end
end

local function show_cursor()
  if saved_guicursor ~= nil then
    vim.o.guicursor = saved_guicursor
    saved_guicursor = nil
  end
end

-- A block is a list of lines; a line is a list of { text, hl_group } pieces.
-- hl_group may be nil, or a list of groups to stack (a color plus bold), each
-- getting its own extmark. Turns a block into plain strings for the buffer,
-- plus the byte range of every colored piece for extmarks. Box characters like
-- ╭ are 3 bytes, so columns come from #text, not from the display width.
local function render(block)
  local lines, marks = {}, {}
  for row, pieces in ipairs(block) do
    local parts, col = {}, 0
    for _, piece in ipairs(pieces) do
      local text, hl = piece[1], piece[2]
      table.insert(parts, text)
      if hl and text ~= "" then
        for _, group in ipairs(type(hl) == "table" and hl or { hl }) do
          table.insert(marks, { row = row - 1, col = col, end_col = col + #text, hl = group })
        end
      end
      col = col + #text
    end
    lines[row] = table.concat(parts)
  end
  return lines, marks
end

-- Each keycap is a 3-line box, so each keyboard row becomes 3 lines:
--   ╭───╮
--   │ g │
--   ╰───╯
local function draw_keyboard()
  local block = {}
  for _, row in ipairs(ROWS) do
    local pad = MARGIN .. string.rep(" ", row.indent)
    local top, mid, bottom = { { pad } }, { { pad } }, { { pad } }
    for _, key in ipairs(row.keys) do
      local hl = hl_for(key) -- border and letter share the key's color
      table.insert(top, { "╭───╮", hl })
      table.insert(mid, { "│ " .. key .. " │", hl })
      table.insert(bottom, { "╰───╯", hl })
    end
    vim.list_extend(block, { top, mid, bottom })
  end
  return block
end

-- Screen width of a line of pieces.
local function width(pieces)
  local w = 0
  for _, piece in ipairs(pieces) do
    w = w + vim.fn.strdisplaywidth(piece[1])
  end
  return w
end

-- One line per motion set, in three aligned columns:
--   screen  H M L  top · mid · bottom
--           { }    paragraph up · down
-- The group name (only on its first line) takes the group's color, the keys
-- the same color in bold, the descriptions Comment.
local function draw_legend()
  local name_w, keys_w = 0, 0
  for _, group in ipairs(GROUPS) do
    name_w = math.max(name_w, #group.name)
    for _, entry in ipairs(group.legend) do
      keys_w = math.max(keys_w, vim.fn.strdisplaywidth(entry[1]))
    end
  end

  local block = {}
  for _, group in ipairs(GROUPS) do
    for i, entry in ipairs(group.legend) do
      local name = i == 1 and group.name or ""
      local keys, desc = entry[1], entry[2]
      table.insert(block, {
        { string.rep(" ", name_w - #name) },
        { name, group.hl },
        { "  " },
        { keys, { group.hl, BOLD } },
        { string.rep(" ", keys_w - vim.fn.strdisplaywidth(keys)) .. "  " },
        { desc, "Comment" },
      })
    end
  end
  return block
end

-- The legend to the right of the keyboard, centered on it vertically.
local function side_by_side(left, right)
  local left_w = 0
  for _, line in ipairs(left) do
    left_w = math.max(left_w, width(line))
  end
  local offset = math.max(0, math.floor((#left - #right) / 2))

  local block = {}
  for i = 1, math.max(#left, #right + offset) do
    local line = vim.list_extend({}, left[i] or {})
    local r = right[i - offset]
    if r then
      table.insert(line, { string.rep(" ", left_w - width(line)) .. GAP })
      vim.list_extend(line, r)
    end
    block[i] = line
  end
  return block
end

-- The legend below the keyboard, for narrow editors.
local function stacked(top, bottom)
  local block = vim.list_extend({}, top)
  table.insert(block, {})
  for _, line in ipairs(bottom) do
    table.insert(block, vim.list_extend({ { MARGIN } }, line))
  end
  return block
end

-- The widest layout that fits the editor, as rendered lines and marks, or nil.
-- The width includes the right margin; 4 cells and lines are left for the
-- border and some room around it.
local function layout()
  local keyboard, legend = draw_keyboard(), draw_legend()
  for _, block in ipairs({ side_by_side(keyboard, legend), stacked(keyboard, legend) }) do
    local lines, marks = render(block)
    local w = 0
    for _, line in ipairs(lines) do
      w = math.max(w, vim.fn.strdisplaywidth(line))
    end
    w = w + #MARGIN
    if w <= vim.o.columns - 4 and #lines <= vim.o.lines - 4 then
      return lines, marks, w
    end
  end
end

function M.setup(opts)
  config = vim.tbl_extend("force", config, opts or {})

  if config.keymap then
    vim.keymap.set("n", config.keymap, "<cmd>Compass<cr>", { desc = "Compass: navigation keyboard map" })
  end
end

function M.is_open()
  return popup_win ~= nil and vim.api.nvim_win_is_valid(popup_win)
end

function M.close()
  show_cursor()
  local win = popup_win
  popup_win = nil
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
  end
end

function M.open()
  if M.is_open() then
    vim.api.nvim_set_current_win(popup_win)
    return
  end

  local lines, marks, win_width = layout()
  if not lines then
    notify("window too small", vim.log.levels.WARN)
    return
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark.row, mark.col, { end_col = mark.end_col, hl_group = mark.hl })
  end
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "compass"

  local height = #lines

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = win_width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - win_width) / 2),
    style = "minimal",
    border = "rounded",
    title = " compass ",
    title_pos = "left",
  })
  popup_win = win
  -- Same background as the editor (like dye and eina), not the theme's float color
  vim.wo[win].winhighlight = "NormalFloat:Normal"
  hide_cursor()

  -- Leaving the popup any other way (<C-w>w, a mouse click, ...) closes it.
  -- The cursor comes back right away, for the window being entered; closing
  -- is scheduled because a window can't be closed from inside this event.
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = function()
      show_cursor()
      vim.schedule(M.close)
    end,
  })

  local function map(lhs)
    vim.keymap.set("n", lhs, M.close, { buffer = buf, nowait = true, silent = true })
  end
  map("q")
  map("<Esc>")
end

function M.toggle()
  if M.is_open() then
    M.close()
  else
    M.open()
  end
end

return M
