-- Run with: nvim --headless -u NONE -i NONE -n -l tests/options.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local old_preference = vim.env.JUPYTER_PREFER_ENV_PATH

vim.env.JUPYTER_PREFER_ENV_PATH = nil
package.loaded['custom.options'] = nil
require 'custom.options'
assert(vim.env.JUPYTER_PREFER_ENV_PATH == '0', 'user kernels should take precedence by default')

vim.env.JUPYTER_PREFER_ENV_PATH = '1'
package.loaded['custom.options'] = nil
require 'custom.options'
assert(vim.env.JUPYTER_PREFER_ENV_PATH == '1', 'an explicit Jupyter path preference must be preserved')

vim.env.JUPYTER_PREFER_ENV_PATH = old_preference
print 'option tests passed'
