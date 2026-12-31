return {
  "christoomey/vim-tmux-navigator",
  event = "VeryLazy",
  init = function()
    -- Our maps live in remap.lua: normal mode everywhere and, inside tmux,
    -- Neovim-compatible terminal-mode maps. The plugin's stock terminal maps use
    -- Vim's <C-w>: idiom, which Neovim forwards to the shell as literal text.
    vim.g.tmux_navigator_no_mappings = 1
  end,
}
