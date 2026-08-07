-- lua/custom/buffers.lua
-- 顶部缓冲标签栏 (mini.tabline) 与关闭 buffer (mini.bufremove)
-- 依赖已在 SECTION 4 中安装的 mini.nvim，这里只是额外启用两个模块

require('mini.tabline').setup()
require('mini.bufremove').setup()
require('mini.bufremove').setup()

vim.keymap.set('n', '<leader>bd', function() require('mini.bufremove').delete(0, false) end, { desc = 'Close buffer' })

-- 未保存时强制关
vim.keymap.set('n', '<leader>bD', function() require('mini.bufremove').delete(0, true) end, { desc = 'Force close buffer' })

pcall(function() require('which-key').add { { '<leader>b', group = '[B]uffer' } } end)

vim.api.nvim_create_autocmd('QuitPre', {
  desc = '退出窗口时删除当前 buffer，同步刷新 mini.tabline',
  callback = function(args)
    -- 只处理普通文件 buffer，跳过 quickfix/terminal 等特殊 buffer
    if vim.bo[args.buf].buftype == '' then
      pcall(require('mini.bufremove').delete, args.buf, false)
    end
  end,
})
