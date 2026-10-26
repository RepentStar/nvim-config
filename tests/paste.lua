-- Run with: nvim --headless -u NONE -i NONE -n -l tests/paste.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local calls = {}
package.loaded.conform = {
  format = function(opts)
    opts.current_buf = vim.api.nvim_get_current_buf()
    calls[#calls + 1] = opts
  end,
}
require 'custom.plugins.formatting'
local function keys(input)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(input, true, false, true), 'xt', false)
  vim.wait(20, function() return false end)
end
local function reset()
  vim.cmd.enew { bang = true }
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'abc' })
  vim.fn.setreg('a', 'XYZ', 'v')
  calls = {}
end

local python = [[def calc_sum( a , b ):
    total=a+b
    res = total * 2

    if res>10:
        print( "result > 10" )
    else:
            print('result <= 10')
    return res


data = [1,2,  3,4,5 ]
for item in data:
    val = item **2
    print( item , val )]]
for _, key in ipairs { 'p', 'P', 'gp', 'gP' } do
  reset()
  keys('"a2' .. key)
  assert(#calls == 1, key)
  assert(calls[1].bufnr == vim.api.nvim_get_current_buf())
  assert(calls[1].undojoin)
  assert(vim.api.nvim_get_current_line():find('XYZXYZ', 1, true), key)
  keys 'u'
  assert(vim.api.nvim_get_current_line() == 'abc', key .. ' undo')
end
reset()
keys 'vll"ap'
assert(vim.api.nvim_get_current_line() == 'XYZ')
assert(#calls == 1)
reset()
assert(vim.api.nvim_paste('ONE\nTWO', false, -1))
vim.wait(20, function() return #calls == 1 end)
assert(#calls == 1)
reset()
vim.api.nvim_paste('ONE\n', false, 1)
vim.api.nvim_paste('TWO\n', false, 2)
assert(#calls == 0)
vim.api.nvim_paste('THREE', false, 3)
vim.wait(20, function() return #calls == 1 end)
assert(#calls == 1)
assert(calls[1].range.start[1] == 1 and calls[1].range['end'][1] == 3)
vim.cmd.enew { bang = true }
vim.api.nvim_buf_set_lines(0, 0, -1, false, { '' })
vim.bo.filetype = 'python'
calls = {}
assert(vim.api.nvim_paste(python, false, -1))
vim.wait(20, function() return #calls == 1 end)
assert(calls[1].range == nil, 'Python paste must use whole-buffer Black formatting')
calls = {}
assert(vim.api.nvim_paste('\nvalue=1', false, -1))
vim.wait(20, function() return false end)
assert(#calls == 0, 'Pasting into existing Python code must not format unrelated lines')
reset()
local pasted_buf = vim.api.nvim_get_current_buf()
vim.api.nvim_paste('PASTED', false, -1)
local other_buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(other_buf)
assert(vim.wait(500, function() return #calls == 1 end))
assert(calls[1].bufnr == pasted_buf and calls[1].current_buf == pasted_buf, 'Scheduled LSP formatting must use the pasted buffer context')
assert(vim.api.nvim_get_current_buf() == other_buf, 'Formatting must restore the active buffer')
reset()
vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn['repeat']({ 'large buffer' }, 5001))
keys '"ap'
assert(#calls == 0, 'Large buffers must skip paste formatting')
reset()
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.ipynb')
keys '"ap'
assert(#calls == 0, 'Notebook paste must skip formatting')
reset()
vim.api.nvim_exec_autocmds('TextChangedP', {})
assert(#calls == 0)
vim.bo.binary = true
keys '"ap'
assert(#calls == 0)
print 'paste tests passed'
