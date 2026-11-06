-- nvim --headless -u NONE -i NONE -n -l tests/shell_windows.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
if vim.fn.has 'win32' ~= 1 then return end
assert(vim.fn.executable 'fd' == 1, 'fd is required for the shell integration test')
require('custom.platform.shell').setup()

local cwd = vim.fn.getcwd()
local fixture = vim.fn.tempname() .. ' shell test'
vim.fn.mkdir(fixture .. '/.hidden', 'p')
vim.fn.writefile({ '# Markdown' }, fixture .. '/中文 文件.md')
vim.fn.writefile({ '# Hidden' }, fixture .. '/.hidden/note.md')
vim.fn.writefile({ 'text' }, fixture .. '/other.txt')
vim.api.nvim_set_current_dir(fixture)

local ok, err = pcall(function()
  vim.cmd 'args `fd -t f -H -e md`'
  assert(vim.v.shell_error == 0, 'backtick expansion failed')
  local args = vim.fn.argv()
  assert(#args == 2, 'expected two Markdown files: ' .. vim.inspect(args))
  assert(vim.tbl_contains(args, '中文 文件.md'), 'preserve Unicode and spaces')
  vim.cmd.enew { bang = true }
  vim.cmd 'read !fd -t f -H -e md'
  assert(vim.v.shell_error == 0, 'read redirection failed')
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  assert(vim.tbl_contains(lines, '中文 文件.md'), 'read output missing')
end)
vim.api.nvim_set_current_dir(cwd)
vim.fn.delete(fixture, 'rf')
assert(ok, err)
print 'Windows shell integration tests passed'
