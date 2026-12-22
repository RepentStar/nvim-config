-- 顶部缓冲标签栏 (mini.tabline) 与关闭 buffer (mini.bufremove)
-- mini.nvim is installed by kickstart's core plugin section.

require('mini.tabline').setup()
require('mini.bufremove').setup()

vim.keymap.set('n', '<leader>bd', function() require('mini.bufremove').delete(0, false) end, { desc = 'Close buffer' })
vim.keymap.set('n', '<leader>bD', function() require('mini.bufremove').delete(0, true) end, { desc = 'Force close buffer' })

local function running_terminal(buf)
  local options = vim.bo[buf]
  return options.buftype == 'terminal' and vim.fn.jobwait({ options.channel }, 0)[1] == -1
end

vim.keymap.set('n', '<leader>bo', function()
  local current = vim.api.nvim_get_current_buf()
  local bufremove = require 'mini.bufremove'
  for _, info in ipairs(vim.fn.getbufinfo { buflisted = 1 }) do
    if info.bufnr ~= current and not running_terminal(info.bufnr) and bufremove.delete(info.bufnr, false) == false then return end
  end
end, { desc = 'Close other buffers' })
