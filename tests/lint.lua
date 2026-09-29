-- nvim --headless -u NONE -i NONE -n -l tests/lint.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.pack.add = function() end
package.loaded['custom.toolchains'] = { enabled = function() return true end }
local calls = 0
package.loaded.lint = {
  linters = { markdownlint = { args = { '--stdin' }, cmd = 'markdownlint' } },
  try_lint = function(name)
    assert(name == 'markdownlint')
    calls = calls + 1
  end,
}
require 'custom.plugins.lint'
local executable = vim.fn.executable
vim.fn.executable = function() return 1 end
vim.bo.filetype = 'markdown'
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
local function run() vim.api.nvim_exec_autocmds('BufWritePost', { buffer = 0, group = 'lint' }) end
run()
assert(calls == 1, 'Markdown must be linted')
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.ipynb')
run()
assert(calls == 1, 'Converted notebooks must not be linted as Markdown')
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
vim.bo.buftype = 'nofile'
run()
assert(calls == 1, 'Scratch buffers must not be linted')
vim.bo.buftype = ''
vim.fn.executable = function() return 0 end
run()
assert(calls == 1, 'Missing linters must not cause errors on every buffer event')
vim.fn.executable = executable
print 'lint regression tests passed'
