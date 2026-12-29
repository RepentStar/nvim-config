-- 暖色复古风格：实体边框、不透明浮窗，复古终端质感。
-- mini.nvim is installed by kickstart's core plugin section.

vim.o.termguicolors = true
vim.o.winborder = 'single'
vim.o.pumblend = 0
vim.o.winblend = 0

vim.diagnostic.config { float = { border = 'single' } }

local statusline = require 'mini.statusline'
statusline.setup { use_icons = vim.g.have_nerd_font }
---@diagnostic disable-next-line: duplicate-set-field
statusline.section_location = function() return '%2l:%-2v' end
