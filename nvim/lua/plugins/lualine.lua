return {
    'nvim-lualine/lualine.nvim',
    dependencies = { 'nvim-tree/nvim-web-devicons' },
    config = function()
        require('lualine').setup({
            sections = {
                lualine_c = {
                    'filename',
                    {
                        function()
                            return require('nyan').statusline()
                        end,
                        cond = function()
                            return package.loaded['nyan'] ~= nil
                        end,
                    },
                },
            },
        })
    end,
}