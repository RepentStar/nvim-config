-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

-- :q closes a window; <leader>bd explicitly deletes a buffer.

-- Apply Pangu spacing only to prose files.
vim.api.nvim_create_autocmd('BufWritePre', {
  group = group,
  desc = 'Normalize CJK and Latin spacing in prose files',
  pattern = { '*.md', '*.markdown', '*.txt', '*.text', '*.wiki' },
  callback = function()
    if vim.fn.exists '*PanGuSpacing' == 1 then vim.fn.PanGuSpacing 'ALL' end
  end,
})
