vim.pack.add { 'https://github.com/akinsho/git-conflict.nvim' }
require('git-conflict').setup { default_mappings = false }

vim.keymap.set('n', '<leader>co', '<Plug> (git-conflict-ours)')
vim.keymap.set('n', '<leader>ct', '<Plug> (git-conflict-theirs)')
vim.keymap.set('n', '<leader>cb', '<Plug> (git-conflict-both)')
vim.keymap.set('n', '<leader>c0', '<Plug> (git-conflict-none)')
vim.keymap.set('n', '[x', '<Plug> (git-conflict-prev-conflict)')
vim.keymap.set('n', ']x', '<Plug> (git-conflict-next-conflict)')

-- 冲突检测/解决时的提示
vim.api.nvim_create_autocmd('User', {
  pattern = 'GitConflictDetected',
  callback = function() vim.notify('Git conflict detected in ' .. vim.fn.expand '<afile>', vim.log.levels.WARN) end,
})

vim.api.nvim_create_autocmd('User', {
  pattern = 'GitConflictResolved',
  callback = function() vim.notify('Git conflict resolved', vim.log.levels.INFO) end,
})
