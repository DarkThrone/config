vim.o.exrc = false

vim.o.nu = true
vim.o.relativenumber = true

vim.o.shiftwidth = 2
vim.o.tabstop = 2
vim.o.softtabstop = 2
vim.o.expandtab = true

vim.o.smartindent = true

vim.o.wrap = true
vim.o.linebreak = true
vim.o.breakindent = true

vim.o.swapfile = false
vim.o.backup = false
local undodir = vim.fn.stdpath("state") .. "/undo"
vim.fn.mkdir(undodir, "p")
vim.o.undodir = undodir
vim.o.undofile = true

vim.o.hlsearch = false
vim.o.incsearch = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.termguicolors = true

vim.o.scrolloff = 8
vim.o.signcolumn = "yes"
vim.opt.isfname:append("@-@")

vim.o.updatetime = 50

vim.o.colorcolumn = "80"

vim.g.markdown_fenced_languages = {
  "ts=typescript",
}

-- Headless Linux (a remote box over SSH) has no X11/Wayland clipboard provider.
-- Use OSC 52 so "+ yanks reach the local clipboard through the terminal
-- (tmux needs `set -g set-clipboard on`, which tmux.conf sets).
if vim.fn.has("mac") == 0 and not vim.env.DISPLAY and not vim.env.WAYLAND_DISPLAY then
  vim.g.clipboard = "osc52"
end
