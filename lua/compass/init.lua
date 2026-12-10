local M = {}

local config = {
  keymap = nil, -- e.g. "<leader>nn"; maps it in normal mode to :Compass
}

-- The keyboard, row by row. `indent` shifts a row right (in screen cells) so
-- the rows are staggered like a real keyboard. Keycaps show what's printed on
-- the key, not the shifted symbol ($ lives on 4). Every page draws this same
-- keyboard; only the colors and the legend change.
local ROWS = {
  { indent = 0, keys = { "`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" } },
  { indent = 2, keys = { "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]" } },
  { indent = 3, keys = { "a", "s", "d", "f", "g", "h", "j", "k", "l", ";", "'" } },
  { indent = 5, keys = { "z", "x", "c", "v", "b", "n", "m", ",", ".", "/" } },
}

-- A page's groups take these colors in order: its first group links to
-- String, the second to Function, and so on. Each group gets its own highlight
-- group named after it (step -> CompassStep), so group names are unique
-- across pages.
local LINKS = { "String", "Function", "Type", "Constant", "Keyword" }

-- The pages of the card, switched with <Tab>. In each group:
--   keys    the keycaps it lights up. A key in two groups takes the first one's
--           color, so list the lowercase motion's group first (h is a step,
--           even though H jumps to the top of the screen).
--   legend  the motions as typed (with Shift: $ is ⇧4) and what they do.
local PAGES = {
  {
    name = "move",
    groups = {
      { name = "step", keys = "hjkl", legend = { { "h j k l", "← ↓ ↑ →" } } },
      { name = "word", keys = "wbe", legend = { { "w b e", "next · back · end" } } },
      {
        name = "line",
        keys = "046ft;,", -- 0 $ ^ f t ; ,
        legend = {
          { "0 ^ $", "start · first · end" },
          { "f t", "find · till char" },
          { "; ,", "repeat f t · back" },
        },
      },
      {
        name = "screen",
        keys = "m[]du", -- M { } ^d ^u
        legend = {
          { "H M L", "top · mid · bottom" },
          { "{ }", "paragraph up · down" },
          { "^d ^u", "half page down · up" },
        },
      },
      {
        name = "file",
        keys = "g5", -- gg G %
        legend = { { "gg G", "top · end" }, { "%", "matching bracket" } },
      },
    },
  },
  {
    name = "edit",
    groups = {
      { name = "select", keys = "v", legend = { { "v V ^v", "chars · lines · block" } } },
      {
        name = "op",
        keys = "dcy",
        legend = { { "d c y", "cut · change · copy" }, { "dd cc yy", "whole line" } },
      },
      { name = "put", keys = "p", legend = { { "p P", "paste after · before" } } },
      {
        name = "object",
        keys = "ia",
        legend = { { "iw aw", "inside · around word" }, { 'i( i" ip', '( ) · " " · paragraph' } },
      },
      { name = "undo", keys = "ur.", legend = { { "u ^r .", "undo · redo · repeat" } } }, -- ^r on r
    },
  },
  {
    name = "insert",
    groups = {
      {
        name = "insert",
        keys = "ia",
        legend = { { "i a", "before · after cursor" }, { "I A", "line start · end" } },
      },
      { name = "open", keys = "o", legend = { { "o O", "new line below · above" } } },
      {
        name = "change",
        keys = "scd", -- s S C D
        legend = { { "s S", "char · whole line" }, { "C D", "change · cut to end" } },
      },
      {
        name = "quick",
        keys = "rxj`", -- r x X J ~
        legend = {
          { "r", "replace one char" },
          { "x X", "cut char · before" },
          { "~ J", "toggle case · join" },
        },
      },
    },
  },
  {
    name = "search",
    groups = {
      {
        name = "search",
        keys = "/n83", -- / ? n N * #
        legend = {
          { "/ ?", "forward · backward" },
          { "n N", "next · previous match" },
          { "* #", "word under cursor" },
        },
      },
      {
        name = "marks",
        keys = "m'`",
        legend = { { "m", "set mark (ma)" }, { "' `", "to line · exact spot" } },
      },
      { name = "jumps", keys = "oi", legend = { { "^o ^i", "back · forward" } } },
      {
        name = "scroll",
        keys = "zey", -- zz zt zb ^e ^y
        legend = { { "zz zt zb", "center · top · bottom" }, { "^e ^y", "one line down · up" } },
      },
    },
  },
}

local DIM = "NonText" -- keys a page doesn't light up
local BOLD = "@markup.strong" -- built-in bold-only group, stacked on a color

local MARGIN = " " -- space between the popup border and the keyboard
local GAP = "    " -- space between the keyboard and the legend beside it

-- Fill in each group's highlight group and color, and each page's key -> color
-- lookup, from the data above.
for _, page in ipairs(PAGES) do
  page.key_hl = {}
  for i, group in ipairs(page.groups) do
    group.hl = "Compass" .. group.name:sub(1, 1):upper() .. group.name:sub(2)
    group.link = LINKS[i]
    for key in group.keys:gmatch(".") do
      page.key_hl[key] = page.key_hl[key] or group.hl
    end
  end
end

local popup_win = nil
local popup_buf = nil
local current = 1 -- index in PAGES of the page shown
local rendered = nil -- every page drawn for the open popup: { lines, marks }
local saved_guicursor = nil -- the user's 'guicursor' while the popup hides it
local ns = vim.api.nvim_create_namespace("compass")

local function notify(msg, level)
  vim.notify("compass.nvim: " .. msg, level or vim.log.levels.INFO)
end

local function page_index(name)
  for i, page in ipairs(PAGES) do
    if page.name == name then
      return i
    end
  end
end

-- `default = true` keeps any color the user set for these groups themselves.
-- A new colorscheme clears all highlights, so they're set again on ColorScheme.
local function set_highlights()
  for _, page in ipairs(PAGES) do
    for _, group in ipairs(page.groups) do
      vim.api.nvim_set_hl(0, group.hl, { link = group.link, default = true })
    end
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
local function draw_keyboard(page)
  local block = {}
  for _, row in ipairs(ROWS) do
    local pad = MARGIN .. string.rep(" ", row.indent)
    local top, mid, bottom = { { pad } }, { { pad } }, { { pad } }
    for _, key in ipairs(row.keys) do
      local hl = page.key_hl[key] or DIM -- border and letter share the key's color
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

-- Column widths and line count of the legend, taken over all pages, so the
-- legend doesn't shift around when switching pages.
local function legend_size()
  local size = { name = 0, keys = 0, lines = 0 }
  for _, page in ipairs(PAGES) do
    local lines = 0
    for _, group in ipairs(page.groups) do
      size.name = math.max(size.name, #group.name)
      for _, entry in ipairs(group.legend) do
        size.keys = math.max(size.keys, vim.fn.strdisplaywidth(entry[1]))
        lines = lines + 1
      end
    end
    size.lines = math.max(size.lines, lines)
  end
  return size
end

-- One line per motion set, in three aligned columns:
--   screen  H M L  top · mid · bottom
--           { }    paragraph up · down
-- The group name (only on its first line) takes the group's color, the keys
-- the same color in bold, the descriptions Comment. Shorter pages get empty
-- lines at the end, so every page has the same height.
local function draw_legend(page, size)
  local block = {}
  for _, group in ipairs(page.groups) do
    for i, entry in ipairs(group.legend) do
      local name = i == 1 and group.name or ""
      local keys, desc = entry[1], entry[2]
      table.insert(block, {
        { string.rep(" ", size.name - #name) },
        { name, group.hl },
        { "  " },
        { keys, { group.hl, BOLD } },
        { string.rep(" ", size.keys - vim.fn.strdisplaywidth(keys)) .. "  " },
        { desc, "Comment" },
      })
    end
  end
  while #block < size.lines do
    table.insert(block, {})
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
    if r and #r > 0 then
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

-- The widest arrangement that fits the editor, with every page drawn in it,
-- or nil. The popup takes the size of the largest page, so it stays still
-- when switching pages. The width includes the right margin; 4 cells and
-- lines are left for the border and some room around it.
local function layout()
  local size = legend_size()
  for _, arrange in ipairs({ side_by_side, stacked }) do
    local pages, w, h = {}, 0, 0
    for i, page in ipairs(PAGES) do
      local lines, marks = render(arrange(draw_keyboard(page), draw_legend(page, size)))
      pages[i] = { lines = lines, marks = marks }
      for _, line in ipairs(lines) do
        w = math.max(w, vim.fn.strdisplaywidth(line))
      end
      h = math.max(h, #lines)
    end
    w = w + #MARGIN
    if w <= vim.o.columns - 4 and h <= vim.o.lines - 4 then
      return pages, w, h
    end
  end
end

-- The page names along the bottom border, the shown one in the title's color.
local function footer()
  local chunks = {}
  for i, page in ipairs(PAGES) do
    if i > 1 then
      table.insert(chunks, { "·", "FloatBorder" })
    end
    table.insert(chunks, { " " .. page.name .. " ", i == current and "FloatTitle" or "FloatBorder" })
  end
  return chunks
end

-- Put page `index` in the open popup: its text, its colors, the footer.
local function show_page(index)
  current = index
  local page = rendered[index]
  vim.bo[popup_buf].modifiable = true
  vim.api.nvim_buf_set_lines(popup_buf, 0, -1, false, page.lines)
  vim.bo[popup_buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(popup_buf, ns, 0, -1)
  for _, mark in ipairs(page.marks) do
    vim.api.nvim_buf_set_extmark(popup_buf, ns, mark.row, mark.col, { end_col = mark.end_col, hl_group = mark.hl })
  end
  local win_config = vim.api.nvim_win_get_config(popup_win)
  win_config.footer = footer()
  win_config.footer_pos = "left"
  vim.api.nvim_win_set_config(popup_win, win_config)
end

function M.setup(opts)
  config = vim.tbl_extend("force", config, opts or {})

  if config.keymap then
    vim.keymap.set("n", config.keymap, "<cmd>Compass<cr>", { desc = "Compass: navigation keyboard map" })
  end
end

-- Page names, for :Compass completion.
function M.pages()
  return vim.tbl_map(function(page)
    return page.name
  end, PAGES)
end

function M.is_open()
  return popup_win ~= nil and vim.api.nvim_win_is_valid(popup_win)
end

function M.close()
  show_cursor()
  local win = popup_win
  popup_win, popup_buf, rendered = nil, nil, nil
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
  end
end

-- Open the card on page `name` (default: the first page). If it's already
-- open, focus it and switch to that page.
function M.open(name)
  local index = 1
  if name then
    index = page_index(name)
    if not index then
      notify(("no page %q; pages: %s"):format(name, table.concat(M.pages(), ", ")), vim.log.levels.ERROR)
      return
    end
  end

  if M.is_open() then
    vim.api.nvim_set_current_win(popup_win)
    show_page(index)
    return
  end

  local pages, win_width, height = layout()
  if not pages then
    notify("window too small", vim.log.levels.WARN)
    return
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "compass"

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
  popup_win, popup_buf, rendered = win, buf, pages
  -- Same background as the editor (like dye and eina), not the theme's float color
  vim.wo[win].winhighlight = "NormalFloat:Normal"
  show_page(index)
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

  local function map(lhs, fn)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, silent = true })
  end
  map("q", M.close)
  map("<Esc>", M.close)
  map("<Tab>", function()
    show_page(current % #PAGES + 1)
  end)
  map("<S-Tab>", function()
    show_page((current - 2) % #PAGES + 1)
  end)
end

-- Open the card, or close it if it's open. With a page name while it's open
-- on another page, switch to that page instead of closing.
function M.toggle(name)
  if M.is_open() and (name == nil or name == PAGES[current].name) then
    M.close()
  else
    M.open(name)
  end
end

return M
