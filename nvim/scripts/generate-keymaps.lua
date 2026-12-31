-- Standalone entry point: run with `nvim -l scripts/generate-keymaps.lua`.
-- Deliberately uses `-l` mode so init.lua/lazy.nvim never load: this stays
-- a fast, side-effect-free static scan of the config's source files.
local this_file = debug.getinfo(1, "S").source:sub(2)
local script_dir = vim.fn.fnamemodify(this_file, ":p:h")
package.path = script_dir .. "/../lua/?.lua;" .. package.path

local keymap_doc = require("keymap_doc")
local path, count, files = keymap_doc.generate()
print(string.format("Wrote %s (%d keymaps across %d files)", path, count, files))
