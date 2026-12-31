return {
    "nvim-neotest/neotest",
    dependencies = {
        "nvim-neotest/nvim-nio",
        "nvim-lua/plenary.nvim",
        "nvim-treesitter/nvim-treesitter",
        "nvim-neotest/neotest-go",
        "nvim-neotest/neotest-jest",
        "marilari88/neotest-vitest",
        "rouge8/neotest-rust",
        "thenbe/neotest-playwright",
        "markemmons/neotest-deno",
        "markandrus/neotest-node-test-runner",
    },
    config = function()
        local neotest_ns = vim.api.nvim_create_namespace("neotest")
        vim.diagnostic.config({
            virtual_text = {
                format = function(diagnostic)
                    local message = diagnostic.message:gsub("\n", " "):gsub("\t", " "):gsub("%s+", " "):gsub("^%s+", "")
                    return message
                end,
            },
        }, neotest_ns)
        require("neotest").setup({
            adapters = {
                require("neotest-go"),
                require("neotest-rust"),
                require("neotest-vitest"),
                require("neotest-jest"),
                require("neotest-playwright"),
                require("neotest-deno"),
                require("neotest-node-test-runner"),
            },
        })
    end,
}
