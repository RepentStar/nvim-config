local initialized = false
local function toggle_undotree()
  if not initialized then
    pcall(vim.api.nvim_del_user_command, 'UndotreeToggle')
    vim.pack.add { require('custom.util').gh 'mbbill/undotree' }
    initialized = true
  end
  vim.cmd.UndotreeToggle()
end

vim.keymap.set('n', '<leader>tu', toggle_undotree, { desc = '[T]oggle [U]ndo tree' })
vim.api.nvim_create_user_command('UndotreeToggle', toggle_undotree, { desc = 'Toggle undo tree (lazy)' })
