-- Terminals via snacks.terminal (replaces toggleterm.nvim, which is
-- unmaintained and calls vim.F.if_nil, deprecated in Neovim 0.13).
-- Lazy merges these keys into the main snacks.lua spec.
local function bottom()
  Snacks.terminal.toggle(nil, { count = 1, win = { position = "bottom" } })
end

local function float()
  Snacks.terminal.toggle(nil, { count = 2, win = { position = "float" } })
end

return {
  "folke/snacks.nvim",
  keys = {
    -- Terminals send Ctrl-/ as <C-_> unless they speak the kitty protocol.
    { "<c-/>", bottom, mode = { "n", "t" }, desc = "Toggle bottom terminal" },
    { "<c-_>", bottom, mode = { "n", "t" }, desc = "which_key_ignore" },
    { "<c-`>", float, mode = { "n", "t" }, desc = "Toggle floating terminal" },
  },
}
