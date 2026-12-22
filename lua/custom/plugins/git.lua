local util = require 'custom.util'
local gh = util.gh

vim.pack.add { gh 'akinsho/git-conflict.nvim', gh 'nvim-lua/plenary.nvim' }
require('git-conflict').setup { default_mappings = false }

require('which-key').add { { '<leader>g', group = '[G]it review' } }
require('which-key').add { { '<leader>c', group = 'Git [C]onflict' } }
vim.keymap.set('n', '<leader>co', '<Plug>(git-conflict-ours)', { desc = 'Conflict: choose ours' })
vim.keymap.set('n', '<leader>ct', '<Plug>(git-conflict-theirs)', { desc = 'Conflict: choose theirs' })
vim.keymap.set('n', '<leader>cb', '<Plug>(git-conflict-both)', { desc = 'Conflict: choose both' })
vim.keymap.set('n', '<leader>c0', '<Plug>(git-conflict-none)', { desc = 'Conflict: choose none' })
vim.keymap.set('n', '[x', '<Plug>(git-conflict-prev-conflict)', { desc = 'Previous conflict' })
vim.keymap.set('n', ']x', '<Plug>(git-conflict-next-conflict)', { desc = 'Next conflict' })

vim.api.nvim_create_autocmd('User', {
  pattern = 'GitConflictDetected',
  callback = function() vim.notify('Git conflict detected in ' .. vim.fn.expand '<afile>', vim.log.levels.WARN) end,
})
vim.api.nvim_create_autocmd('User', {
  pattern = 'GitConflictResolved',
  callback = function() vim.notify('Git conflict resolved', vim.log.levels.INFO) end,
})

vim.keymap.set('n', '<leader>gd', '<Cmd>DiffviewOpen<CR>', { desc = 'Git: Open diff view' })
vim.keymap.set('n', '<leader>gh', '<Cmd>DiffviewFileHistory %<CR>', { desc = 'Git: File history' })
vim.keymap.set('n', '<leader>gH', '<Cmd>DiffviewFileHistory<CR>', { desc = 'Git: Repository history' })
vim.keymap.set('n', '<leader>gq', '<Cmd>DiffviewClose<CR>', { desc = 'Git: Close diff view' })

-- Diffview replaces all three commands when its plugin script loads.
for name, spec in pairs {
  DiffviewOpen = { nargs = '*' },
  DiffviewFileHistory = { nargs = '*', range = true },
  DiffviewClose = { bang = true },
} do
  vim.api.nvim_create_user_command(name, function(opts)
    vim.pack.add { gh 'sindrets/diffview.nvim' }
    require('diffview').setup {}
    util.forward_command(opts)
  end, spec)
end
