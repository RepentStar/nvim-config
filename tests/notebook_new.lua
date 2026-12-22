-- Run with: nvim --headless -u NONE -i NONE -n -l tests/notebook_new.lua
-- Set NVIM_TEST_REAL_JUPYTEXT=1 to also exercise the installed converter and saving.
vim.opt.rtp:prepend(vim.fn.getcwd())

local paths = {}
local function notebook_file(lines)
  local path = vim.fn.tempname() .. '.ipynb'
  paths[#paths + 1] = path
  if lines then vim.fn.writefile(lines, path) end
  return path
end
local function open(path) vim.cmd('edit! ' .. vim.fn.fnameescape(path)) end
local function read(path) return table.concat(vim.fn.readfile(path), '\n') end

local notifications = {}
local prompts = 0
local answer = 2
vim.fn.confirm = function(_, _, default)
  assert(default == 2, 'Initialization must default to declining')
  prompts = prompts + 1
  return answer
end
vim.notify = function(message) notifications[#notifications + 1] = message end
vim.pack.add = function() end
package.loaded.quarto = { setup = function() end, activate = function() end }
package.loaded['quarto.runner'] = { run_cell = function() end, run_range = function() end, run_all = function() end }
package.loaded['which-key'] = { add = function() end }
package.loaded['custom.plugins.markdown'] = { setup = function() end }

local real_conversion = vim.env.NVIM_TEST_REAL_JUPYTEXT == '1'
local jupyter_data
if real_conversion then
  jupyter_data = vim.fn.tempname()
  vim.fn.mkdir(jupyter_data, 'p')
  vim.env.JUPYTER_DATA_DIR = jupyter_data
  vim.opt.rtp:prepend(vim.fs.joinpath(vim.fn.stdpath 'data', 'site', 'pack', 'core', 'opt', 'jupytext.nvim'))
  local windows = vim.fn.has 'win32' == 1
  vim.g.python3_host_prog = vim.fs.joinpath(vim.fn.stdpath 'data', 'jupyter', windows and 'Scripts' or 'bin', windows and 'python.exe' or 'python')
else
  -- Initialization must also work before the Python dependencies are installed.
  vim.g.python3_host_prog = nil
  local exepath = vim.fn.exepath
  vim.fn.exepath = function(command) return command == 'jupytext' and '' or exepath(command) end
end

-- Simulate the first command-line file being loaded before the module.
local startup = notebook_file {}
open(startup)
require 'custom.plugins.notebook'
assert(vim.wait(1000, function() return prompts == 1 end), 'Startup empty notebook was not offered initialization')
assert(read(startup) == '', 'Declining must preserve the empty file')
vim.api.nvim_exec_autocmds('BufReadPost', { buffer = 0 })
vim.wait(20, function() return false end)
assert(prompts == 1, 'Recovery must not prompt twice for the same buffer')

-- Explicit initialization after declining writes a valid notebook.
vim.cmd.JupyterNew()
local decoded = vim.json.decode(read(startup))
assert(decoded.nbformat == 4 and decoded.nbformat_minor == 5)
assert(vim.islist(decoded.cells) and #decoded.cells == 0)
assert(decoded.metadata.kernelspec.name == 'python3')
assert(vim.bo.filetype == (real_conversion and 'markdown' or 'json'))
assert(not vim.bo.modified, 'Initialization should leave buffer and disk in sync')
if real_conversion then
  vim.api.nvim_buf_set_lines(0, -1, -1, false, { '', '```python', 'print(42)', '```' })
  vim.cmd.write()
  decoded = vim.json.decode(read(startup))
  assert(#decoded.cells == 1 and decoded.cells[1].cell_type == 'code', 'Initialized notebook must support saving code cells: ' .. vim.inspect(notifications))
end

-- Accepting also handles files containing only whitespace.
answer = 1
local whitespace = notebook_file { '  ', '\t' }
open(whitespace)
assert(vim.wait(10000, function() return prompts == 2 end), 'Whitespace-only notebook was not offered initialization: ' .. prompts)
assert(vim.json.decode(read(whitespace)).nbformat == 4)

-- Never replace existing JSON, malformed content, or unsaved edits.
local original = read(whitespace)
vim.cmd.JupyterNew()
assert(read(whitespace) == original, 'Existing notebook must not be replaced')
local malformed = notebook_file { '{invalid json' }
open(malformed)
vim.cmd.JupyterNew()
assert(read(malformed) == '{invalid json', 'Malformed nonempty content must not be replaced')
local edited = notebook_file {}
open(edited)
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved work' })
vim.cmd.JupyterNew()
vim.wait(20, function() return false end)
assert(prompts == 2, 'Pending prompt must be cancelled if the buffer changes')
assert(read(edited) == '' and vim.api.nvim_get_current_line() == 'unsaved work')

-- Recheck the file on disk before initialization as well.
open(edited)
vim.fn.writefile({ 'external change' }, edited)
vim.cmd.JupyterNew()
assert(read(edited) == 'external change', 'External changes must not be replaced')

-- A named new buffer can be initialized without an existing file.
if not real_conversion then
  local new_path = notebook_file()
  open(new_path)
  vim.cmd.JupyterNew()
  assert(vim.json.decode(read(new_path)).nbformat == 4)
end

for _, path in ipairs(paths) do
  vim.fn.delete(path)
end
if jupyter_data then vim.fn.delete(jupyter_data, 'rf') end
print 'empty notebook initialization tests passed'
