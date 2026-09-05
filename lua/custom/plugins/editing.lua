-- 文本编辑增强：pangu.vim（中英文自动加空格）
-- Surround operations use mini.surround from init.lua (sa/sd/sr).

local gh = require('custom.util').gh

-- pangu
vim.pack.add { gh 'hotoo/pangu.vim' }
vim.g.pangu_rule_date = 1 -- 日期旁是否加空格：1=按规则加，0=日期不加
