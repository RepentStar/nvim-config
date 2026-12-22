-- Run with: nvim --headless -u NONE -i NONE -n -l tests/options.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local old_preference = vim.env.JUPYTER_PREFER_ENV_PATH
local path = vim.env.PATH
local host = vim.fn.expand(vim.fn.tempname() .. '/python')
vim.env.NVIM_JUPYTER_PYTHON = host
local executable = vim.fn.executable
vim.fn.executable = function(name) return name == host and 1 or executable(name) end

vim.env.JUPYTER_PREFER_ENV_PATH = nil
package.loaded['custom.options'] = nil
require 'custom.options'
assert(vim.g.have_nerd_font and not vim.o.relativenumber and vim.o.scrolloff == 0)
assert(vim.env.JUPYTER_PREFER_ENV_PATH == '0', 'user kernels should take precedence by default')
assert(vim.g.loaded_perl_provider == 0 and vim.g.loaded_ruby_provider == 0)

vim.env.JUPYTER_PREFER_ENV_PATH = '1'
package.loaded['custom.options'] = nil
require 'custom.options'
assert(vim.env.JUPYTER_PREFER_ENV_PATH == '1', 'an explicit Jupyter path preference must be preserved')
assert(vim.g.python3_host_prog == host, 'The remote plugin host must use the configured Python')
assert(vim.env.PATH == path, 'The notebook host must not change Python selection for other tools')

vim.env.JUPYTER_PREFER_ENV_PATH = old_preference
print 'option tests passed'
