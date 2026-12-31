vim.api.nvim_create_user_command("GenerateKeymapDoc", function()
  local path, count, files = require("keymap_doc").generate()
  vim.notify(string.format("Keymap cheatsheet written to %s (%d keymaps, %d files)", path, count, files))
end, {})
