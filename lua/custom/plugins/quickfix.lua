-- Quickfix list preview and filtering.
local gh = require('custom.util').gh
local M = {}
local initialized = false

function M.setup()
  if initialized then return end
  initialized = true
  vim.pack.add { gh 'kevinhwang91/nvim-bqf' }
  require('bqf').setup {}
end

vim.api.nvim_create_autocmd('FileType', {
  group = vim.api.nvim_create_augroup('custom-bqf-lazy', { clear = true }),
  pattern = 'qf',
  once = true,
  callback = function()
    M.setup()
    vim.cmd.runtime 'after/ftplugin/qf/bqf.lua'
  end,
})

return M
