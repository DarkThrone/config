vim.g.mapleader = " "
vim.g.maplocalleader = " "

vim.keymap.set("n", "<leader>wv", vim.cmd.vsplit, { desc = "Split window vertically" })
vim.keymap.set("n", "<leader>wh", vim.cmd.split, { desc = "Split window horizontally" })

vim.keymap.set("n", "<leader>bk", vim.cmd.bdelete, { desc = "Delete buffer" })
-- Switch windows
vim.keymap.set("n", "<leader>ww", function()
  vim.cmd.winc("w")
end, { desc = "Cycle to next window" })

-- Move text
vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

-- Indent smort
vim.keymap.set("v", ">", ">gv", { desc = "Indent selection (keep selection)" })
vim.keymap.set("v", "<", "<gv", { desc = "Unindent selection (keep selection)" })

-- Move faster through pages
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Half-page down, centered" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "Half-page up, centered" })

-- Make search Nice
vim.keymap.set("n", "n", "nzzzv", { desc = "Next search match, centered" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "Previous search match, centered" })

-- greatest remap ever
vim.keymap.set("x", "p", [["_dP]], { desc = "Paste over selection without overwriting register" })

-- next greatest remap ever : asbjornHaland
vim.keymap.set({ "n", "v" }, "<leader>y", [["+y]], { desc = "Yank to system clipboard" })
vim.keymap.set("n", "<leader>Y", [["+Y]], { desc = "Yank line to system clipboard" })
vim.keymap.set("n", "x", '"_x', { desc = "Delete character without yanking" })
vim.keymap.set("n", "<leader>fs", "<CMD>w<CR>", { desc = "Save file" })

-- Move between vim splits and tmux panes seamlessly (vim-tmux-navigator).
-- Outside tmux the plugin falls back to plain :wincmd, so this is correct everywhere.
-- Ctrl-Shift so the builtin <C-l> (redraw, clear multicursors) stays free;
-- tmux.conf binds the same keys.
vim.keymap.set("n", "<C-S-h>", "<CMD>TmuxNavigateLeft<CR>", { desc = "Move to pane on the left" })
vim.keymap.set("n", "<C-S-j>", "<CMD>TmuxNavigateDown<CR>", { desc = "Move to pane below" })
vim.keymap.set("n", "<C-S-k>", "<CMD>TmuxNavigateUp<CR>", { desc = "Move to pane above" })
vim.keymap.set("n", "<C-S-l>", "<CMD>TmuxNavigateRight<CR>", { desc = "Move to pane on the right" })

-- Inside tmux, also navigate out of terminal buffers (toggleterm, claude-code).
-- vim-tmux-navigator's own terminal maps are disabled (see tmux-navigator.lua)
-- because they use Vim's <C-w>: idiom, which Neovim sends to the shell as text.
if vim.env.TMUX then
  vim.keymap.set("t", "<C-S-h>", [[<C-\><C-n><CMD>TmuxNavigateLeft<CR>]], { desc = "Move to pane on the left" })
  vim.keymap.set("t", "<C-S-j>", [[<C-\><C-n><CMD>TmuxNavigateDown<CR>]], { desc = "Move to pane below" })
  vim.keymap.set("t", "<C-S-k>", [[<C-\><C-n><CMD>TmuxNavigateUp<CR>]], { desc = "Move to pane above" })
  vim.keymap.set("t", "<C-S-l>", [[<C-\><C-n><CMD>TmuxNavigateRight<CR>]], { desc = "Move to pane on the right" })
end

vim.keymap.set({ "n", "v" }, "<leader>cpr", function()
  local path = vim.fn.expand("%:.")
  vim.fn.setreg("+", path)
  vim.notify('Copied "' .. path .. '" to the clipboard!')
end, { desc = "Copy relative file path to clipboard" })

vim.keymap.set({ "n", "v" }, "<leader>cpa", function()
  local path = vim.fn.expand("%:p")
  vim.fn.setreg("+", path)
  vim.notify('Copied "' .. path .. '" to the clipboard!')
end, { desc = "Copy absolute file path to clipboard" })

-- Quick and dirty search replace
vim.keymap.set(
  "n",
  "<leader>sr",
  [[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]],
  { desc = "Search/replace word under cursor" }
)
