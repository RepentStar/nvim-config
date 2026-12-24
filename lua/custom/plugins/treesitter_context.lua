-- Keep the current syntax context visible while navigating long buffers.
local util = require 'custom.util'
local M = {}
local initialized = false

function M.setup()
  if initialized then return end
  initialized = true
  pcall(vim.api.nvim_del_user_command, 'TSContext')
  vim.pack.add { util.gh 'nvim-treesitter/nvim-treesitter-context' }
  require('treesitter-context').setup { max_lines = 3 }
end

vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = vim.api.nvim_create_augroup('custom-treesitter-context-lazy', { clear = true }),
  once = true,
  callback = M.setup,
})

vim.api.nvim_create_user_command('TSContext', function(opts)
  M.setup()
  util.forward_command(opts)
end, { nargs = '*', desc = 'Treesitter context (lazy)' })

vim.keymap.set('n', '<leader>tC', function()
  M.setup()
  vim.cmd 'TSContext toggle'
end, { desc = '[T]oggle [C]ode context' })

return M
