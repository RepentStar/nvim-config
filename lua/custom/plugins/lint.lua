-- markdownlint's Mason package needs Node/npm on the host.

if not require('custom.toolchains').enabled 'npm' then return end

vim.pack.add { require('custom.util').gh 'mfussenegger/nvim-lint' }

local lint = require 'lint'
lint.linters_by_ft = { markdown = { 'markdownlint' } }

table.insert(lint.linters.markdownlint.args, '--disable')
vim.list_extend(lint.linters.markdownlint.args, { 'MD007', 'MD012', 'MD041', 'MD013' })

local lint_augroup = vim.api.nvim_create_augroup('lint', { clear = true })
vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost', 'InsertLeave' }, {
  group = lint_augroup,
  callback = function()
    if vim.bo.modifiable then lint.try_lint() end
  end,
})
