local util = require 'custom.util'
local gh = util.gh
local M = {}

local conflict_initialized = false
function M.setup_conflict(buf)
  if conflict_initialized then return end
  conflict_initialized = true
  vim.pack.add { gh 'akinsho/git-conflict.nvim' }
  local git_conflict = require 'git-conflict'
  git_conflict.setup { default_mappings = false }
  if buf and vim.api.nvim_buf_is_valid(buf) and git_conflict.refresh then pcall(git_conflict.refresh, buf) end
end

vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = vim.api.nvim_create_augroup('custom-git-conflict-lazy', { clear = true }),
  once = true,
  callback = function(event) M.setup_conflict(event.buf) end,
})

require('which-key').add {
  { '<leader>g', group = '[G]it review' },
  { '<leader>c', group = 'Git [C]onflict' },
}

local function conflict_map(lhs, plug, desc)
  vim.keymap.set('n', lhs, function()
    M.setup_conflict(vim.api.nvim_get_current_buf())
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(plug, true, false, true), 'm', false)
  end, { desc = desc })
end

conflict_map('<leader>co', '<Plug>(git-conflict-ours)', 'Conflict: choose ours')
conflict_map('<leader>ct', '<Plug>(git-conflict-theirs)', 'Conflict: choose theirs')
conflict_map('<leader>cb', '<Plug>(git-conflict-both)', 'Conflict: choose both')
conflict_map('<leader>c0', '<Plug>(git-conflict-none)', 'Conflict: choose none')
conflict_map('[x', '<Plug>(git-conflict-prev-conflict)', 'Previous conflict')
conflict_map(']x', '<Plug>(git-conflict-next-conflict)', 'Next conflict')

local notify_group = vim.api.nvim_create_augroup('custom-git-conflict-notify', { clear = true })
vim.api.nvim_create_autocmd('User', {
  group = notify_group,
  pattern = 'GitConflictDetected',
  callback = function() vim.notify('Git conflict detected in ' .. vim.fn.expand '<afile>', vim.log.levels.WARN) end,
})
vim.api.nvim_create_autocmd('User', {
  group = notify_group,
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
    vim.pack.add { gh 'nvim-lua/plenary.nvim', gh 'sindrets/diffview.nvim' }
    require('diffview').setup {}
    util.forward_command(opts)
  end, spec)
end

return M
