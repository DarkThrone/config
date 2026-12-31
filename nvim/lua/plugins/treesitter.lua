return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  lazy = false,
  build = ":TSUpdate",
  config = function()
    -- `main` has no auto_install: every language that should get treesitter
    -- highlighting and indentation is listed here.
    -- No "jsonc": `main` has no such parser; its plugin/filetypes.lua registers
    -- the jsonc filetype to the json parser (json queries handle comments).
    local parsers = {
      "vimdoc",
      "vim",
      "lua",
      "javascript",
      "typescript",
      "tsx",
      "jsdoc",
      "rust",
      "go",
      "c",
      "cpp",
      "java",
      "odin",
      "python",
      "html",
      "css",
      "json",
      "yaml",
      "toml",
      "markdown",
      "markdown_inline",
      "bash",
      "make",
      "starlark",
    }

    require("nvim-treesitter").install(parsers)

    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
      callback = function(ev)
        local ok = pcall(vim.treesitter.start, ev.buf)
        if not ok then
          return
        end
        vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end,
    })
  end,
}
