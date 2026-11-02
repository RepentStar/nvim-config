-- nvim --headless -u NONE -i NONE -n -l tests/clipboard.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local sent = {}
package.loaded['vim.ui.clipboard.osc52'] = {
  copy = function(reg)
    assert(reg == '+')
    return function(lines) sent[#sent + 1] = vim.deepcopy(lines) end
  end,
}
local clipboard = require 'custom.clipboard'
vim.env.SSH_TTY = nil
clipboard.setup()
assert(vim.g.clipboard == nil, 'Local clipboard provider must remain untouched')
vim.env.SSH_TTY = '/dev/pts/1'
clipboard.setup()
local provider = vim.g.clipboard
assert(provider.name == 'SSH OSC 52')
local lines = { 'hello', '世界' }
provider.copy['+'](lines, 'V')
lines[1] = 'changed'
assert(vim.deep_equal(sent[1], { 'hello', '世界' }))
assert(vim.deep_equal(provider.paste['*'](), { { 'hello', '世界' }, 'V' }))
provider.copy['*']({ 'other' }, 'v')
assert(vim.deep_equal(provider.paste['+'](), { { 'other' }, 'v' }))
vim.g.clipboard = { name = 'existing' }
clipboard.setup()
assert(vim.g.clipboard.name == 'existing', 'Existing provider must not be overridden')
print 'SSH clipboard tests passed'
