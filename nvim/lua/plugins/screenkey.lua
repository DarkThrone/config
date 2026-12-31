return {
  "NStefan002/screenkey.nvim",
  lazy = false,
  -- No release since v2.4.2 (2024-12); main has the vim.validate fix for
  -- Neovim 0.13. lazy-lock.json pins the commit.
  branch = "main",
  config = function()
    require("screenkey").setup({
      group_mappings = true,
    })
  end,
}
