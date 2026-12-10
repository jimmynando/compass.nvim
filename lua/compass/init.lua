local M = {}

local config = {
  keymap = nil, -- e.g. "<leader>nn"; maps it in normal mode to :Compass
}

local popup_win = nil

-- Placeholder until the keyboard is drawn.
local function build_lines()
  return { " navigation keyboard map " }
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

  local lines = build_lines()
  local longest = 0
  for _, line in ipairs(lines) do
    longest = math.max(longest, vim.fn.strdisplaywidth(line))
  end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "compass"

  local width = math.min(longest, vim.o.columns - 4)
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
