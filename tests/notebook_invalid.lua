-- Run with: nvim --headless -u NONE -i NONE -n -l tests/notebook_invalid.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local fake_bin = vim.fn.tempname()
vim.fn.mkdir(fake_bin, 'p')
local fake_jupytext = vim.fs.joinpath(fake_bin, vim.fn.has 'win32' == 1 and 'jupytext.exe' or 'jupytext')
vim.fn.writefile({}, fake_jupytext)
if vim.fn.has 'win32' ~= 1 then vim.fn.setfperm(fake_jupytext, 'rwx------') end
vim.g.python3_host_prog = vim.fs.joinpath(fake_bin, vim.fn.has 'win32' == 1 and 'python.exe' or 'python')

local empty_notebook = vim.fn.tempname() .. '.ipynb'
vim.fn.writefile({ '{invalid json' }, empty_notebook)
local converted = false
local notifications = {}
vim.pack.add = function() end
package.loaded.jupytext = {
  setup = function()
    vim.api.nvim_create_augroup('JupytextPlugin', { clear = true })
    vim.api.nvim_create_autocmd('BufReadCmd', {
      group = 'JupytextPlugin',
      pattern = '*.ipynb',
      callback = function() converted = true end,
    })
  end,
}
package.loaded.quarto = { setup = function() end, activate = function() end }
package.loaded['quarto.runner'] = { run_cell = function() end, run_range = function() end, run_all = function() end }
package.loaded['which-key'] = { add = function() end }
package.loaded['custom.plugins.markdown'] = { setup = function() end }
vim.notify = function(message, level) table.insert(notifications, { message = message, level = level }) end

require 'custom.plugins.notebook'
vim.cmd('edit ' .. vim.fn.fnameescape(empty_notebook))

assert(not converted, 'Invalid notebook must not be sent to Jupytext')
assert(vim.bo.filetype == 'json')
assert(vim.wait(1000, function() return #notifications > 0 end), 'Invalid notebook warning was not shown')
assert(notifications[1].message:match '不是有效的 Notebook JSON')

vim.fn.delete(empty_notebook)
vim.fn.delete(fake_bin, 'rf')
print 'invalid notebook fallback tests passed'
