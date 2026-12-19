-- markdownlint's Mason package needs Node/npm on the host.

if not require('custom.toolchains').enabled 'npm' then return end

vim.pack.add { require('custom.util').gh 'mfussenegger/nvim-lint' }

local lint = require 'lint'
lint.linters_by_ft = { markdown = { 'markdownlint' } }

table.insert(lint.linters.markdownlint.args, '--disable')
vim.list_extend(lint.linters.markdownlint.args, { 'MD007', 'MD012', 'MD041', 'MD013', 'MD022', 'MD031', 'MD024', 'MD032', 'MD058' })

local lint_augroup = vim.api.nvim_create_augroup('lint', { clear = true })
vim.api.nvim_create_autocmd({ 'BufEnter', 'BufWritePost', 'InsertLeave' }, {
  group = lint_augroup,
  callback = function(args)
    local buf = args.buf
    if vim.bo[buf].buftype ~= '' or not vim.bo[buf].modifiable or vim.api.nvim_buf_get_name(buf):lower():match '%.ipynb$' then return end
    vim.api.nvim_buf_call(buf, function()
      local names = lint.linters_by_ft[vim.bo[buf].filetype]
      if not names then return end
      for _, name in ipairs(names) do
        local linter = lint.linters[name]
        if vim.fn.executable(linter.cmd) == 1 then lint.try_lint(name) end
      end
    end)
  end,
})
