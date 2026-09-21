-- 顶部缓冲标签栏 (mini.tabline) 与关闭 buffer (mini.bufremove)
-- mini.nvim is installed by kickstart's core plugin section.

require('mini.tabline').setup()
require('mini.bufremove').setup()

vim.keymap.set('n', '<leader>bd', function() require('mini.bufremove').delete(0, false) end, { desc = 'Close buffer' })
vim.keymap.set('n', '<leader>bc', function() require('mini.bufremove').delete(0, false) end, { desc = 'Close buffer' })

vim.keymap.set('n', '<leader>bD', function() require('mini.bufremove').delete(0, true) end, { desc = 'Force close buffer' })
vim.keymap.set('n', '<leader>bC', function() require('mini.bufremove').delete(0, true) end, { desc = 'Force close buffer' })
