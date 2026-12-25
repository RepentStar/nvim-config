-- Run with: nvim --headless -u NONE -i NONE -n -l tests/history.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local viewdir = vim.fn.tempname()
vim.fn.mkdir(viewdir, 'p')
vim.opt.viewdir = viewdir

require 'custom.autocmds'

-- Ephemeral temp files, git commit buffers and Codex editor drafts must not persist views.
local ephemeral = vim.fn.tempname() .. '.txt'
vim.fn.writefile({ 'one', 'two', 'three' }, ephemeral)
vim.cmd.edit(vim.fn.fnameescape(ephemeral))
vim.api.nvim_win_set_cursor(0, { 3, 0 })
vim.cmd.enew()
assert(#vim.fn.glob(viewdir .. '/*', false, true) == 0, 'temp files must not persist views by default')
vim.fn.delete(ephemeral)

vim.g.custom_view_allow_temp = true

local gitcommit = vim.fn.tempname() .. '.txt'
vim.fn.writefile({ 'feat: message', '', 'body' }, gitcommit)
vim.cmd.edit(vim.fn.fnameescape(gitcommit))
vim.bo.filetype = 'gitcommit'
vim.api.nvim_win_set_cursor(0, { 3, 0 })
vim.cmd.enew()
assert(#vim.fn.glob(viewdir .. '/*', false, true) == 0, 'gitcommit buffers must not persist views')
vim.fn.delete(gitcommit)

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
vim.cmd.edit(vim.fn.fnameescape(dir))
vim.cmd.enew()
assert(#vim.fn.glob(viewdir .. '/*', false, true) == 0, 'directory buffers must not persist views')
vim.fn.delete(dir, 'rf')

local path = vim.fn.tempname() .. '.txt'
local lines = {}
for index = 1, 100 do
  lines[index] = 'line ' .. index
end
vim.fn.writefile(lines, path)

vim.cmd.edit(vim.fn.fnameescape(path))
vim.api.nvim_buf_set_mark(0, '"', 40, 0, {})
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_exec_autocmds('BufWinEnter', { buf = 0 })
assert(vim.api.nvim_win_get_cursor(0)[1] == 40, 'ShaDa mark must restore the cursor on first visit')

vim.wo.foldmethod = 'manual'
vim.cmd '20,30fold'
vim.api.nvim_win_set_cursor(0, { 60, 0 })
vim.fn.winrestview { topline = 50 }

vim.cmd.enew()
vim.cmd.edit(vim.fn.fnameescape(path))

local view = vim.fn.winsaveview()
assert(vim.api.nvim_win_get_cursor(0)[1] == 60, 'file view must restore the cursor line')
assert(view.topline == 50, 'file view must restore the scroll position')
assert(vim.fn.foldclosed(20) == 20, 'file view must restore manual folds')

-- The VimEnter fallback must skip a buffer whose view was already restored,
-- even when the restored position happens to be the top of the file.
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_exec_autocmds('VimEnter', {})
assert(vim.api.nvim_win_get_cursor(0)[1] == 1, 'startup must not reload an already restored view')

-- Startup can display the command-line file without delivering BufWinEnter
-- to the configuration. VimEnter must still recover its persisted view.
-- The once=true autocmd was consumed above; reload the module to re-register.
package.loaded['custom.autocmds'] = nil
require 'custom.autocmds'
vim.b[0].custom_view_restored = nil
vim.api.nvim_exec_autocmds('VimEnter', {})
assert(vim.api.nvim_win_get_cursor(0)[1] == 60, 'startup must restore an already displayed file')

-- A partially sourced view can move the cursor before failing. Fall back to
-- the mark after the failure, rather than leaving the cursor at the top.
local views = vim.fn.glob(viewdir .. '/*', false, true)
assert(#views == 1, 'the file must have a persisted view')
vim.fn.writefile({ 'normal! gg', "throw 'broken view'" }, views[1])
vim.api.nvim_buf_set_mark(0, '"', 70, 3, {})
vim.api.nvim_exec_autocmds('BufWinEnter', { buf = 0 })
assert(vim.deep_equal(vim.api.nvim_win_get_cursor(0), { 70, 3 }), 'a broken view must fall back to the ShaDa mark')

vim.cmd.enew()
vim.fn.delete(path)
vim.fn.delete(viewdir, 'rf')
print 'history tests passed'
