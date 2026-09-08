-- nvim --headless -u NONE -i NONE -n -l tests/python_environment.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local util = require 'custom.util'
local win = vim.fn.has 'win32' == 1
local root = win and 'C:/test' or '/test'
local bin = win and 'Scripts' or 'bin'
local python = win and 'python.exe' or 'python3'
local project_python = root .. '/project/.venv/' .. bin .. '/' .. (win and 'python.exe' or 'python')
local global_python = root .. '/global/' .. python
vim.env.VIRTUAL_ENV = root .. '/active'
vim.env.CONDA_PREFIX = root .. '/conda'
vim.env.PATH = table.concat({ root .. '/active/' .. bin, root .. '/conda', root .. '/global' }, win and ';' or ':')
vim.fn.executable = function(path)
  return (path == global_python or path == project_python or path == root .. '/conda/' .. (win and 'python.exe' or 'bin/python')) and 1 or 0
end
assert(util.get_global_python() == global_python, 'Global Python must ignore activated environments')
assert(util.get_python_path(root) == root .. '/conda/' .. (win and 'python.exe' or 'bin/python'))
vim.env.VIRTUAL_ENV, vim.env.CONDA_PREFIX = nil, nil
vim.env.PATH = root .. '/global'
vim.fs.find = function(name, opts)
  assert(opts.path == root .. '/project/src')
  return name == '.venv' and { root .. '/project/.venv' } or {}
end
vim.api.nvim_buf_set_name(0, root .. '/project/src/main.py')
assert(util.get_python_path(util.buffer_dir()) == project_python)
vim.pack.add = function() end
local runner_opts
package.loaded.code_runner = { setup = function(opts) runner_opts = opts end }
package.loaded['which-key'] = { add = function() end }
require 'custom.plugins.runner'
assert(runner_opts.filetype.python():find(project_python, 1, true), 'Runner must use the current file environment')
local runtime = require 'custom.notebook'
vim.env.NVIM_JUPYTER_KERNEL_PYTHON = nil
assert(runtime.python() == global_python)
vim.env.NVIM_JUPYTER_KERNEL_PYTHON = project_python
assert(vim.fs.normalize(runtime.python()) == project_python)
assert(runtime.kernel_name(global_python) ~= runtime.kernel_name(project_python))
print 'Python environment tests passed'
