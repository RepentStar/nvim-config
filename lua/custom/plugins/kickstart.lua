local util = require 'custom.util'
local M = {}

local read_initialized = false
function M.setup_read()
  if read_initialized then return end
  read_initialized = true
  require 'kickstart.plugins.indent_line'
end

local insert_initialized = false
function M.setup_insert()
  if insert_initialized then return end
  insert_initialized = true
  require 'kickstart.plugins.autopairs'
  vim.pack.add { util.gh 'rafamadriz/friendly-snippets' }
  require('luasnip.loaders.from_vscode').lazy_load()
end

local neotree_initialized = false
function M.setup_neotree()
  if neotree_initialized then return end
  neotree_initialized = true
  pcall(vim.api.nvim_del_user_command, 'Neotree')
  require 'kickstart.plugins.neo-tree'
end

local group = vim.api.nvim_create_augroup('custom-kickstart-lazy', { clear = true })
vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile' }, {
  group = group,
  once = true,
  callback = M.setup_read,
})
vim.api.nvim_create_autocmd('InsertEnter', {
  group = group,
  once = true,
  callback = M.setup_insert,
})

vim.keymap.set('n', '\\', function()
  M.setup_neotree()
  vim.cmd 'Neotree reveal'
end, { desc = 'NeoTree reveal', silent = true })

vim.api.nvim_create_user_command('Neotree', function(opts)
  M.setup_neotree()
  util.forward_command(opts)
end, { nargs = '*', desc = 'Neo-tree (lazy)' })

return M
