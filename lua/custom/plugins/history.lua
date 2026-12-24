-- Built-in Neovim undotree (nvim.undotree).
local M = {}
local initialized = false

function M.setup()
  if initialized then return end
  pcall(vim.api.nvim_del_user_command, 'Undotree')
  vim.cmd.packadd 'nvim.undotree'
  initialized = true
end

function M.toggle()
  M.setup()
  require('undotree').open()
end

vim.keymap.set('n', '<leader>tu', M.toggle, { desc = '[T]oggle [U]ndo tree' })
vim.api.nvim_create_user_command('Undotree', M.toggle, { desc = 'Toggle undo tree (lazy)' })
vim.api.nvim_create_user_command('UndotreeToggle', M.toggle, { desc = 'Toggle undo tree (lazy)' })

return M
