local M = {}

local config = {
  keymap = nil, -- e.g. "<leader>nn"; maps it in normal mode to :Compass
}

-- The keyboard, row by row. `indent` shifts a row right (in screen cells) so
-- the rows are staggered like a real keyboard. Keycaps show what's printed on
-- the key, not the shifted symbol ($ lives on 4).
local ROWS = {
  { indent = 0, keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" } },
  { indent = 2, keys = { "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]" } },
  { indent = 3, keys = { "a", "s", "d", "f", "g", "h", "j", "k", "l" } },
  { indent = 5, keys = { "z", "x", "c", "v", "b", "n", "m" } },
}

-- What the motions do. Each group has its own highlight group, linked to a
-- standard one so the card follows whatever colorscheme is active.
local GROUPS = {
  { name = "step", hl = "CompassStep", link = "String" },
  { name = "word", hl = "CompassWord", link = "Function" },
  { name = "line", hl = "CompassLine", link = "Type" },
  { name = "screen", hl = "CompassScreen", link = "Constant" },
  { name = "file", hl = "CompassFile", link = "Keyword" },
}

-- Which keycap lights up in which group. A key with both a lowercase and a
-- Shift motion (h = step, H = screen) takes the lowercase group.
local KEY_GROUP = {
  h = "step", j = "step", k = "step", l = "step",
  w = "word", b = "word", e = "word",
  ["0"] = "line", ["4"] = "line", ["6"] = "line", f = "line", t = "line", -- 0 $ ^ f t
  m = "screen", ["["] = "screen", ["]"] = "screen", d = "screen", u = "screen", -- M { } ^d ^u
  g = "file", ["5"] = "file", -- gg G %
}

local DIM = "NonText" -- keys that aren't navigation keys

local MARGIN = " " -- space between the popup border and the keyboard

local popup_win = nil
local ns = vim.api.nvim_create_namespace("compass")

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
end
set_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("compass_highlights", { clear = true }),
  callback = set_highlights,
})

-- A block is a list of lines; a line is a list of { text, hl_group } pieces
-- (hl_group may be nil). Turns a block into plain strings for the buffer, plus
-- the byte range of every colored piece for extmarks. Box characters like ╭
-- are 3 bytes, so columns come from #text, not from the display width.
local function render(block)
  local lines, marks = {}, {}
  for row, pieces in ipairs(block) do
    local parts, col = {}, 0
    for _, piece in ipairs(pieces) do
      local text, hl = piece[1], piece[2]
      table.insert(parts, text)
      if hl then
        table.insert(marks, { row = row - 1, col = col, end_col = col + #text, hl = hl })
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

  local lines, marks = render(draw_keyboard())
  local longest = 0
  for _, line in ipairs(lines) do
    longest = math.max(longest, vim.fn.strdisplaywidth(line))
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark.row, mark.col, { end_col = mark.end_col, hl_group = mark.hl })
  end
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "compass"

  -- + #MARGIN on the right too, so the keyboard sits centered in the border
  local width = math.min(longest + #MARGIN, vim.o.columns - 4)
  local height = #lines

  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = " compass ",
    title_pos = "left",
  })
  popup_win = win
  -- Same background as the editor (like dye and eina), not the theme's float color
  vim.wo[win].winhighlight = "NormalFloat:Normal"

  -- Leaving the popup any other way (<C-w>w, a mouse click, ...) closes it.
  -- Scheduled because a window can't be closed from inside this event.
  vim.api.nvim_create_autocmd("WinLeave", {
    buffer = buf,
    once = true,
    callback = function()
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
