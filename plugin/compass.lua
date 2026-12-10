-- Only defines the :Compass command; the real work lives in
-- lua/compass/init.lua and is loaded on first use.
if vim.g.loaded_compass then
  return
end
vim.g.loaded_compass = true

vim.api.nvim_create_user_command("Compass", function(opts)
  require("compass").toggle(opts.args ~= "" and opts.args or nil)
end, {
  nargs = "?",
  complete = function(arglead)
    return vim.tbl_filter(function(name)
      return vim.startswith(name, arglead)
    end, require("compass").pages())
  end,
  desc = "Toggle the navigation keyboard map, optionally on a given page",
})
