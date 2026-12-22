-- nvim --headless -u NONE -i NONE -n -l tests/workspace.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '
vim.pack.add { 'https://github.com/nvim-mini/mini.nvim' }
package.loaded['which-key'] = { add = function() end }

local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')
local first = root .. '/first.txt'
local second = root .. '/second.txt'
vim.fn.writefile({ 'first' }, first)
vim.fn.writefile({ 'second' }, second)
vim.cmd.edit(first)
local first_buf = vim.api.nvim_get_current_buf()
vim.cmd.edit(second)
local current = vim.api.nvim_get_current_buf()
local unlisted = vim.api.nvim_create_buf(false, true)
require 'custom.plugins.buffers'
vim.cmd.enew()
local terminal = vim.api.nvim_get_current_buf()
local job = vim.fn.jobstart({ vim.v.progpath, '--headless', '-u', 'NONE', '-i', 'NONE', '-n', '-c', 'sleep 30' }, { term = true })
assert(job > 0 and vim.bo[terminal].buflisted)
vim.api.nvim_set_current_buf(current)
vim.cmd.normal '2]b'
assert(vim.api.nvim_get_current_buf() == first_buf, 'Next buffer must honor the count')
vim.cmd.normal '2[b'
assert(vim.api.nvim_get_current_buf() == current, 'Previous buffer must honor the count')
vim.fn.maparg('<leader>bo', 'n', false, true).callback()
assert(vim.bo[terminal].buflisted and vim.fn.jobwait({ job }, 0)[1] == -1, 'Closing other buffers must preserve running terminal jobs')
vim.fn.jobstop(job)
vim.api.nvim_buf_delete(terminal, { force = true })
assert(vim.api.nvim_get_current_buf() == current)
assert(vim.api.nvim_buf_is_valid(first_buf) and not vim.bo[first_buf].buflisted)
assert(vim.api.nvim_buf_is_valid(unlisted))

local sessions = require 'mini.sessions'
local original_setup = sessions.setup
sessions.setup = function(opts)
  opts.directory = root .. '/sessions'
  return original_setup(opts)
end
require 'custom.plugins.sessions'
assert(sessions.config.file == '' and sessions.config.autoread == false)
vim.ui.input = function(_, callback) callback 'review' end
vim.fn.maparg('<leader>ws', 'n', false, true).callback()
assert(vim.fn.filereadable(root .. '/sessions/review.vim') == 1)
local actions = {}
sessions.select = function(action) actions[#actions + 1] = action end
vim.fn.maparg('<leader>wr', 'n', false, true).callback()
vim.fn.maparg('<leader>wd', 'n', false, true).callback()
assert(vim.deep_equal(actions, { 'read', 'delete' }))
sessions.config.autowrite = false
MiniSessions.config.autowrite = false
vim.v.this_session = ''
vim.fn.delete(root, 'rf')
print 'buffer and session tests passed'
