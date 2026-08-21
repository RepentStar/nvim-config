-- lua/custom/editing.lua
-- 文本编辑增强：nvim-surround、pangu.vim（中英文自动加空格）

local gh = require('custom.util').gh

-- surround
vim.pack.add { 'https://github.com/kylechui/nvim-surround' }
require('nvim-surround').setup {}

-- pangu
vim.pack.add { gh 'hotoo/pangu.vim' }
vim.g.pangu_rule_date = 1 -- 日期旁是否加空格：1=按规则加，0=日期不加

-- 上下移动当前行/选中行（用 :m 而非 dd+p，避免清空寄存器、不闪屏，且对可视多行同样生效）
vim.keymap.set('n', '<A-j>', ':m .+1<CR>==', { desc = 'Move line down' })
vim.keymap.set('n', '<A-k>', ':m .-2<CR>==', { desc = 'Move line up' })
vim.keymap.set('v', '<A-j>', ":m '>+1<CR>gv=gv", { desc = 'Move selection down' })
vim.keymap.set('v', '<A-k>', ":m '<-2<CR>gv=gv", { desc = 'Move selection up' })

-- 保存 md/txt 时自动规范化（仅纯文本 / Markdown 推荐）
vim.api.nvim_create_autocmd('BufWritePre', {
  pattern = { '*.md', '*.markdown', '*.txt', '*.text', '*.wiki' },
  callback = function()
    -- 插件提供的 Vimscript 函数
    if vim.fn.exists('*PanGuSpacing') == 1 then vim.fn.PanGuSpacing('ALL') end
  end,
})
