return {
    'DarkThrone/nyan.nvim',
    event = 'VeryLazy',
    opts = {
        -- nvim 0.12 lacks vim.ui.img, so 'auto' always falls back to ASCII.
        -- Ghostty speaks the Kitty graphics protocol, so force it on.
        graphics = true,
        -- lualine owns the statusline; nyan is added as a lualine component.
        manage_statusline = false,
    },
}
