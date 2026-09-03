-- 文本编辑增强：nvim-surround、pangu.vim（中英文自动加空格）

local gh = require('custom.util').gh

-- surround
vim.pack.add { gh 'kylechui/nvim-surround' }
require('nvim-surround').setup {}

-- pangu
vim.pack.add { gh 'hotoo/pangu.vim' }
vim.g.pangu_rule_date = 1 -- 日期旁是否加空格：1=按规则加，0=日期不加
