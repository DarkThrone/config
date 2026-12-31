return {
  "folke/tokyonight.nvim",
  lazy = false,
  priority = 1000,
  opts = {
    transparent = true,
    styles = {
      sidebars = "transparent",
      floats = "transparent",
    },
    on_highlights = function(hl, c)
      hl.LineNr = { fg = c.comment }
      hl.LineNrAbove = { fg = c.comment }
      hl.LineNrBelow = { fg = c.comment }
      hl.CursorLineNr = { fg = c.fg, bold = true }
      hl.ColorColumn = { bg = c.bg_highlight }
    end,
  },
  config = function(_, opts)
    require("tokyonight").setup(opts)
    vim.cmd.colorscheme("tokyonight")
  end,
}
