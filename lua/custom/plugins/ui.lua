-- 暖色复古风格：实体边框、不透明浮窗，复古终端质感。

vim.o.termguicolors = true
vim.o.winborder = 'single'
vim.o.pumblend = 0
vim.o.winblend = 0

vim.diagnostic.config { float = { border = 'single' } }
