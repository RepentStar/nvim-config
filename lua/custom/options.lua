-- lua/custom/options.lua
-- 在 kickstart 默认 SECTION 1 之上追加的个人编辑器选项

vim.opt.tabstop = 4 -- Tab 宽度为 4
vim.opt.shiftwidth = 4 -- 自动缩进宽度为 4
vim.opt.softtabstop = 4 -- 编辑时 Tab 视作 4 个空格
vim.opt.expandtab = true -- 用空格代替 Tab 键
vim.opt.nrformats = { 'bin', 'hex', 'alpha' }

vim.opt.fileencodings = 'utf-8,gb18030,gbk,ucs-bom,big5,latin1'

-- Keep Neovim's Python remote-plugin host stable instead of tying Molten to a
-- project's short-lived virtual environment. The environment override keeps
-- this portable for users who manage their Neovim Python host elsewhere.
local is_win = vim.fn.has 'win32' == 1
local notebook_python = vim.env.NVIM_JUPYTER_PYTHON and vim.fn.expand(vim.env.NVIM_JUPYTER_PYTHON)
  or vim.fs.joinpath(vim.fn.stdpath 'data', 'jupyter', is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
if vim.fn.executable(notebook_python) == 1 then vim.g.python3_host_prog = notebook_python end

if vim.fn.has 'win32' == 1 and not vim.env.CC and vim.fn.executable 'gcc' == 1 then vim.env.CC = 'gcc' end

-- 未使用 Node 相关插件时关闭内置 node provider，减少启动检测开销
vim.g.loaded_node_provider = 0
