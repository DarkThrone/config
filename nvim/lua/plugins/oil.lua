return {
  "stevearc/oil.nvim",
  opts = {
    view_options = {
      show_hidden = true,
    },
    keymaps = {
      ["<Esc>"] = { "actions.close", mode = "n" },
      ["q"] = { "actions.close", mode = "n" },
    },
  },
  dependencies = { { "echasnovski/mini.icons", opts = {} } },
  lazy = false,
  keys = {
    { "-", "<CMD>Oil<CR>", desc = "Open oil in the parent directory" },
    {
      "<leader>-",
      function()
        require("oil").toggle_float()
      end,
      desc = "Open oil in a floating window",
    },
  },
}
