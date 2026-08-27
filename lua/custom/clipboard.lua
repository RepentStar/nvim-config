-- d / D / c / C 不写入剪贴板

vim.keymap.set({ 'n', 'x' }, 'd', '"_d', { desc = 'Delete (no clipboard)' })
vim.keymap.set('n', 'D', '"_D', { desc = 'Delete to EOL (no clipboard)' })
vim.keymap.set({ 'n', 'x' }, 'c', '"_c', { desc = 'Change (no clipboard)' })
vim.keymap.set('n', 'C', '"_C', { desc = 'Change to EOL (no clipboard)' })
vim.keymap.set('n', 'cc', '"_cc', { desc = 'Change line (no clipboard)' })
vim.keymap.set('n', 'S', '"_S', { desc = 'Substitute line (no clipboard)' })
