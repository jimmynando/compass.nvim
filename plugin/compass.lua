-- Only defines the :Compass command; the real work lives in
-- lua/compass/init.lua and is loaded on first use.
if vim.g.loaded_compass then
  return
end
vim.g.loaded_compass = true

vim.api.nvim_create_user_command("Compass", function()
  require("compass").toggle()
end, { desc = "Toggle the navigation keyboard map" })
