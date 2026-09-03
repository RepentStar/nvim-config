-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

-- Close ordinary buffers cleanly when their last window is closed.
vim.api.nvim_create_autocmd('QuitPre', {
  group = group,
  desc = 'Remove an ordinary buffer when its last window closes',
  callback = function(event)
    if vim.bo[event.buf].buftype == '' then pcall(require('mini.bufremove').delete, event.buf, false) end
  end,
})

-- Apply Pangu spacing only to prose files.
vim.api.nvim_create_autocmd('BufWritePre', {
  group = group,
  desc = 'Normalize CJK and Latin spacing in prose files',
  pattern = { '*.md', '*.markdown', '*.txt', '*.text', '*.wiki' },
  callback = function()
    if vim.fn.exists '*PanGuSpacing' == 1 then vim.fn.PanGuSpacing 'ALL' end
  end,
})
