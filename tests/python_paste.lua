-- Run with: nvim --headless -u NONE -i NONE -n -l tests/python_paste.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/conform.nvim')
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/mason.nvim')
require('mason').setup()

local source = [[def calc_sum( a , b ):
    total=a+b
    res = total * 2

    if res>10:
        print( "结果大于 10" )
    else:
            print('结果小于等于 10')
    return res


data = [1,2,  3,4,5 ]
for item in data:
    val = item **2
    print( item , val )


class Demo:
    def __init__(self,name):
        self.name=name
    def show(self):
        msg=f"name:{self.name}, value={100+200*3-5/2}"
        print(msg)


obj=Demo("test")
obj.show()

x= 10
y =20
z  = x+y
print(z)]]

require('conform').setup(require 'custom.formatting')
local conform = require 'conform'
local original_format = conform.format
local format_error
conform.format = function(opts)
  return original_format(opts, function(err) format_error = err or false end)
end
require 'custom.plugins.formatting'

local function test_paste(name, paste)
  format_error = nil
  vim.cmd.enew { bang = true }
  vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.py')
  vim.bo.filetype = 'python'
  paste()
  local finished = vim.wait(20000, function() return format_error ~= nil end)
  local result = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
  assert(finished, name .. ': paste formatting did not finish\n' .. result)
  assert(not format_error, name .. ': ' .. vim.inspect(format_error) .. '\n' .. result)
  for _, expected in ipairs {
    'def calc_sum(a, b):',
    '    total = a + b',
    '    res = total * 2',
    '    if res > 10:',
    'class Demo:',
    'print(z)',
  } do
    assert(result:find(expected, 1, true), name .. ': formatted paste lost: ' .. expected .. '\n' .. result)
  end
end

test_paste('bracketed paste', function() assert(vim.api.nvim_paste(source, false, -1)) end)
test_paste('normal p', function()
  vim.fn.setreg('a', source, 'v')
  local keys = vim.api.nvim_replace_termcodes('"ap', true, false, true)
  vim.api.nvim_feedkeys(keys, 'xt', false)
end)
test_paste('linewise normal p', function()
  vim.fn.setreg('a', source, 'V')
  local keys = vim.api.nvim_replace_termcodes('"ap', true, false, true)
  vim.api.nvim_feedkeys(keys, 'xt', false)
end)
print 'python paste integration test passed'
