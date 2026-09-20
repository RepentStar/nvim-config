-- Run with: nvim --headless -u NONE -i NONE -n -l tests/history.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local viewdir = vim.fn.tempname()
vim.fn.mkdir(viewdir, 'p')
vim.opt.viewdir = viewdir

require 'custom.autocmds'

local path = vim.fn.tempname() .. '.txt'
local lines = {}
for index = 1, 100 do
  lines[index] = 'line ' .. index
end
vim.fn.writefile(lines, path)

vim.cmd.edit(vim.fn.fnameescape(path))
vim.api.nvim_buf_set_mark(0, '"', 40, 0, {})
vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_exec_autocmds('BufReadPost', { buffer = 0 })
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

vim.fn.delete(path)
vim.fn.delete(viewdir, 'rf')
print 'history tests passed'
