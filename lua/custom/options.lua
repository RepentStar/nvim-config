-- lua/custom/options.lua
-- 在 kickstart 默认 SECTION 1 之上追加的个人编辑器选项

vim.opt.tabstop = 4 -- Tab 宽度为 4
vim.opt.shiftwidth = 4 -- 自动缩进宽度为 4
vim.opt.softtabstop = 4 -- 编辑时 Tab 视作 4 个空格
vim.opt.expandtab = true -- 用空格代替 Tab 键
vim.opt.nrformats = { 'bin', 'hex', 'alpha' }

vim.opt.fileencodings = 'utf-8,gb18030,gbk,bucs-bom,big5,latin1'

if vim.fn.has 'win32' == 1 then vim.env.CC = 'gcc' end

-- 未使用 Node 相关插件时关闭内置 node provider，减少启动检测开销
vim.g.loaded_node_provider = 0

-- 折叠
vim.wo.foldmethod = 'expr'
vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.wo.foldlevel = 99          -- 默认全展开
vim.wo.foldenable = true
