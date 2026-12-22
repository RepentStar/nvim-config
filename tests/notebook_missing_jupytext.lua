-- Run with: nvim --headless -u NONE -i NONE -n -l tests/notebook_missing_jupytext.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local notebook_path = vim.fn.tempname() .. '.ipynb'
vim.fn.writefile({ '{"metadata":{},"cells":[],"nbformat":4,"nbformat_minor":5}' }, notebook_path)
local buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(buf)
vim.api.nvim_buf_set_name(buf, notebook_path)
vim.api.nvim_buf_set_lines(buf, 0, -1, false, { '{"metadata":{},"cells":[],"nbformat":4,"nbformat_minor":5}' })
vim.bo[buf].filetype = 'json'
vim.bo[buf].modified = false

local setup_called = false
local notifications = {}
vim.pack.add = function() end
package.loaded.jupytext = { setup = function() setup_called = true end }
package.loaded.quarto = { setup = function() end, activate = function() end }
package.loaded['quarto.runner'] = { run_cell = function() end, run_range = function() end, run_all = function() end }
package.loaded['which-key'] = { add = function() end }
package.loaded['custom.plugins.markdown'] = { setup = function() end }
vim.notify = function(message, level) table.insert(notifications, { message = message, level = level }) end

local original_exepath = vim.fn.exepath
vim.fn.exepath = function(command)
  if command == 'jupytext' then return '' end
  return original_exepath(command)
end

require 'custom.plugins.notebook'
vim.api.nvim_exec_autocmds('BufReadPost', { buffer = buf, modeline = false })

assert(not setup_called, 'jupytext.nvim must not register BufReadCmd when its executable is missing')
assert(vim.bo[buf].filetype == 'json', 'Notebook should remain readable as JSON')
assert(vim.wait(1000, function() return #notifications > 0 end), 'Missing dependency reminder was not shown')
assert(notifications[1].message:match ':JupyterSetup')

vim.fn.delete(notebook_path)
print 'missing jupytext fallback tests passed'
