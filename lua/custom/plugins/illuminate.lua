-- Highlight other references to the word under the cursor.
local gh = require('custom.util').gh
local M = {}
local initialized = false

function M.setup()
  if initialized then return end
  initialized = true
  pcall(vim.api.nvim_del_user_command, 'IlluminateToggle')
  vim.pack.add { gh 'RRethy/vim-illuminate' }
  require('illuminate').configure {
    delay = 250,
    min_count_to_highlight = 2,
    filetypes_denylist = { 'dirbuf', 'dirvish', 'fugitive', 'neo-tree', 'TelescopePrompt', 'qf', 'help', 'DiffviewFiles', 'DiffviewFileHistory' },
  }
end

vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = vim.api.nvim_create_augroup('custom-illuminate-lazy', { clear = true }),
  once = true,
  callback = M.setup,
})

vim.api.nvim_create_user_command('IlluminateToggle', function()
  M.setup()
  vim.cmd.IlluminateToggle()
end, { desc = 'Toggle reference illumination (lazy)' })

vim.keymap.set('n', '<leader>ti', function()
  M.setup()
  vim.cmd.IlluminateToggle()
end, { desc = '[T]oggle reference [I]llumination' })

return M
