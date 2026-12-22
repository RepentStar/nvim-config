-- lua/custom/options.lua
-- 在 Kickstart 基础选项之上追加，先于所有插件加载。

require('custom.platform.shell').setup()

vim.g.have_nerd_font = true
vim.opt.relativenumber = false
vim.opt.scrolloff = 0
vim.opt.tabstop = 4 -- Tab 宽度为 4
vim.opt.shiftwidth = 4 -- 自动缩进宽度为 4
vim.opt.softtabstop = 4 -- 编辑时 Tab 视作 4 个空格
vim.opt.expandtab = true -- 用空格代替 Tab 键
vim.opt.nrformats = { 'bin', 'hex', 'alpha' }
vim.opt.title = true
vim.opt.titlestring = 'Nvim：%t'

-- Legacy encodings are ambiguous; use <leader>e to select Big5/GBK explicitly.
vim.opt.fileencodings = 'ucs-bom,utf-8,gb18030,latin1'

-- Keep Neovim's Python remote-plugin host stable instead of tying Molten to a
-- project's short-lived virtual environment. The environment override keeps
-- this portable for users who manage their Neovim Python host elsewhere.
local is_win = vim.fn.has 'win32' == 1
local notebook_python = vim.env.NVIM_JUPYTER_PYTHON and vim.fn.expand(vim.env.NVIM_JUPYTER_PYTHON)
  or vim.fs.joinpath(vim.fn.stdpath 'data', 'jupyter', is_win and 'Scripts' or 'bin', is_win and 'python.exe' or 'python')
-- Notebook setup resolves Jupytext beside this host without changing PATH.
if vim.fn.executable(notebook_python) == 1 then vim.g.python3_host_prog = notebook_python end

-- Keep Molten's remote-plugin host isolated, but prefer kernels installed for
-- the user.  Otherwise jupyter_client gives its own environment's reserved
-- `python3` kernel priority, so a globally registered Python kernel with the
-- same name silently runs through the dependency-only Neovim environment.
-- Respect an explicit value for users who intentionally prefer environment
-- kernels (or who manage Jupyter's search order themselves).
if vim.env.JUPYTER_PREFER_ENV_PATH == nil then vim.env.JUPYTER_PREFER_ENV_PATH = '0' end

if vim.fn.has 'win32' == 1 and not vim.env.CC and vim.fn.executable 'gcc' == 1 then vim.env.CC = 'gcc' end

-- 未使用 Node 相关插件时关闭内置 node provider，减少启动检测开销
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
