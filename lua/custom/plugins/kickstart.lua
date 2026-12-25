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

return M
