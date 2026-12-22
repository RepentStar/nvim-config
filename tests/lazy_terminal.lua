-- nvim --headless -u NONE -i NONE -n -l tests/lazy_terminal.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/toggleterm.nvim')
vim.pack.add = function() end
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'one', 'two', 'three' })

-- Keep ToggleTerm's real command registration, replacing only the terminal actions.
local term = require 'toggleterm'
local executed, sent, bang
term.exec_command = function(args, count) executed = { args, count } end
term.send_lines_to_terminal = function(_, _, opts) sent = opts end
term.toggle_all = function(force) bang = force end

require 'custom.plugins.terminal'
local lazy = vim.api.nvim_get_commands {}
vim.cmd [[3TermExec cmd="echo foo\ bar"]]
assert(vim.deep_equal(executed, { [[cmd="echo foo\ bar"]], 3 }))
local loaded = vim.api.nvim_get_commands {}
for _, name in ipairs {
  'ToggleTerm',
  'TermExec',
  'TermNew',
  'TermSelect',
  'ToggleTermToggleAll',
  'ToggleTermSendVisualLines',
  'ToggleTermSendVisualSelection',
  'ToggleTermSendCurrentLine',
  'ToggleTermSetName',
} do
  assert(lazy[name] and loaded[name], name .. ' must be available before and after setup')
  for _, key in ipairs { 'nargs', 'count', 'range', 'bang' } do
    assert(lazy[name][key] == loaded[name][key], name .. ' must preserve ' .. key)
  end
end

package.loaded['custom.plugins.terminal'] = nil
require 'custom.plugins.terminal'
vim.cmd '2,3ToggleTermSendVisualLines 4'
assert(sent.range == 2 and sent.line1 == 2 and sent.line2 == 3 and sent.args == '4')

package.loaded['custom.plugins.terminal'] = nil
require 'custom.plugins.terminal'
vim.cmd 'ToggleTermToggleAll!'
assert(bang, 'First use must forward the bang')
print 'lazy ToggleTerm commands passed'
