-- Run with: nvim --headless -u NONE -i NONE -n -l tests/windows.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
require 'custom.autocmds'
local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'unsaved work' })
vim.cmd.vsplit()
vim.cmd.quit()
assert(vim.api.nvim_get_current_buf() == buf)
assert(vim.api.nvim_buf_is_loaded(buf))
assert(vim.bo.modified)
assert(vim.api.nvim_get_current_line() == 'unsaved work')
vim.cmd.tabnew()
vim.api.nvim_win_set_buf(0, buf)
vim.cmd.quit()
assert(vim.api.nvim_get_current_buf() == buf)
assert(vim.bo.modified)
print 'window close tests passed'
