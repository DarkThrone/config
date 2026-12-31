return {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
        {
            "saghen/blink.cmp",
            dependencies = {
                "nvim-highlight-colors",
            },
        },
        {
            "williamboman/mason.nvim",
            dependencies = {
                "williamboman/mason-lspconfig.nvim",
                "WhoIsSethDaniel/mason-tool-installer.nvim",
            },
            opts = {
                ui = {
                    icons = {
                        package_installed = "✓",
                        package_pending = "➜",
                        package_uninstalled = "✗",
                    },
                },
            },
        },
        {
            "folke/lazydev.nvim",
            ft = "lua",
            opts = {
                library = {
                    { path = "snacks.nvim", words = { "Snacks" } },
                    { path = "lazy.nvim", words = { "lazy" } },
                    {
                        path = "${3rd}/plenary.nvim/lua",
                        words = { "plenary" },
                    },
                },
            },
        },
        "j-hui/fidget.nvim",
    },

    config = function()
        require("fidget").setup({})
        local blink = require("blink.cmp")
        local capabilities = blink.get_lsp_capabilities()

        vim.lsp.config("lua_ls", {
            capabilities = capabilities,
            settings = {
                Lua = {
                    diagnostics = {
                        globals = { "vim", "Snacks" },
                    },
                    completion = {
                        callSnippet = "Replace",
                    },
                    workspace = {
                        library = {
                            [vim.fn.expand("$VIMRUNTIME/lua")] = true,
                            [vim.fn.stdpath("config") .. "/lua"] = true,
                        },
                    },
                },
            },
        })

        vim.lsp.config("denols", {
            capabilities = capabilities,
            root_dir = function(bufnr, on_dir)
                local root = vim.fs.root(bufnr, { "deno.json", "deno.jsonc" })
                if root then
                    on_dir(root)
                end
            end,
        })

        -- TypeScript 7 native server (`tsc --lsp`). lspconfig renamed its
        -- "tsgo" config to "tsc"; the old name now warns. Its root_dir defers
        -- to denols, roots monorepos at the lockfile, and picks the first
        -- tsc/tsgo >= 7 from node_modules/.bin, then $PATH (mason's tsgo).
        vim.lsp.config("tsc", {
            capabilities = capabilities,
        })

        vim.lsp.config("gopls", {
            capabilities = capabilities,
            settings = {
                gopls = {
                    analyses = {
                        unusedparams = true,
                    },
                    staticcheck = true,
                    gofumpt = true,
                },
            },
        })

        vim.lsp.config("rust_analyzer", {
            capabilities = capabilities,
        })

        vim.lsp.config("ols", {
            capabilities = capabilities,
        })

        vim.lsp.config("autotools_ls", {
            capabilities = capabilities,
        })

        vim.lsp.config("emmet_ls", {
            capabilities = capabilities,
            filetypes = {
                "html",
                "javascript",
                "javascriptreact",
                "typescriptreact",
                "css",
                "less",
                "sass",
                "scss",
            },
            init_options = {
                html = {
                    options = {
                        ["bem.enabled"] = true,
                    },
                },
            },
        })

        vim.lsp.config("bashls", {
            capabilities = capabilities,
        })

        vim.lsp.config("clangd", {
            capabilities = capabilities,
            cmd = { "clangd", "--background-index", "--clang-tidy" },
            root_markers = { "compile_commands.json", ".clangd", ".git" },
            filetypes = { "c", "cpp", "objc", "objcpp" },
        })

        require("mason-lspconfig").setup({
            automatic_enable = false,
            ensure_installed = {
                "lua_ls",
                "rust_analyzer",
                -- Mason package for the "tsc" server below.
                "tsgo",
                "emmet_ls",
                "clangd",
                "denols",
                "gopls",
                "bashls",
                "autotools_ls",
                "ols",
                -- Install only. Started by nvim-jdtls (lsp/java.lua); never add
                -- "jdtls" to vim.lsp.enable below.
                "jdtls",
            },
        })
        require("mason-tool-installer").setup({
            ensure_installed = {
                "prettier",
                "stylua",
                "delve",
                "js-debug-adapter",
                "java-debug-adapter",
                "java-test",
            },
        })

        vim.api.nvim_create_autocmd("LspAttach", {
            group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
            callback = function(ev)
                local opts = { buffer = ev.buf, silent = true }

                opts.desc = "Show line diagnostics"
                vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, opts)

                opts.desc = "Show documentation for what is under cursor"
                vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)

                opts.desc = "Restart LSP"
                vim.keymap.set("n", "<leader>rs", function()
                    -- Neovim 0.12 ships :lsp and nvim-lspconfig stops defining :LspRestart there.
                    if vim.fn.exists(":lsp") == 2 then
                        vim.cmd("lsp restart")
                    else
                        vim.cmd("LspRestart")
                    end
                end, opts)

                opts.desc = "Run code action"
                vim.keymap.set("n", "<leader>ca", function()
                    vim.lsp.buf.code_action()
                end, opts)

                opts.desc = "Switch clangd source/header"
                vim.keymap.set("n", "<leader>gh", function()
                    local clients = vim.lsp.get_clients({ bufnr = ev.buf, name = "clangd" })
                    if #clients > 0 then
                        vim.cmd("LspClangdSwitchSourceHeader")
                    else
                        vim.notify("clangd is not attached to this buffer", vim.log.levels.WARN)
                    end
                end, opts)

                -- emmet_ls items are hidden from blink (blink.lua), so expand
                -- abbreviations on demand through its code actions instead.
                local client = vim.lsp.get_client_by_id(ev.data.client_id)
                if client and client.name == "emmet_ls" then
                    opts.desc = "Expand Emmet abbreviation"
                    vim.keymap.set({ "i", "n" }, "<C-y>,", function()
                        vim.lsp.buf.code_action({
                            filter = function(action)
                                return action.title:match("Emmet") ~= nil
                            end,
                            apply = true,
                        })
                    end, opts)
                end
            end,
        })

        vim.lsp.enable({
            "lua_ls",
            "tsc",
            "emmet_ls",
            "rust_analyzer",
            "denols",
            "gopls",
            "clangd",
            "bashls",
            "ols",
            "autotools_ls",
        })

        local signs = {
            [vim.diagnostic.severity.ERROR] = " ",
            [vim.diagnostic.severity.WARN] = " ",
            [vim.diagnostic.severity.HINT] = "󰠠 ",
            [vim.diagnostic.severity.INFO] = " ",
        }

        vim.diagnostic.config({
            signs = {
                text = signs,
            },
            virtual_text = true,
            underline = true,
            update_in_insert = false,
        })
    end,
}
