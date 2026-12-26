-- nvim --headless -u NONE -i NONE -n -l tests/registers.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
package.loaded['which-key'] = { add = function() end }
-- Keep clipboard tests deterministic and independent of the system clipboard.
local clipboard = { ['+'] = { { 'CLIPBOARD' }, 'V' }, ['*'] = { { 'PRIMARY' }, 'V' } }
vim.g.clipboard = {
  name = 'test',
  copy = {
    ['+'] = function(lines, kind) clipboard['+'] = { lines, kind } end,
    ['*'] = function(lines, kind) clipboard['*'] = { lines, kind } end,
  },
  paste = {
    ['+'] = function() return clipboard['+'] end,
    ['*'] = function() return clipboard['*'] end,
  },
}
require 'custom.keymaps'
local function keys(input) vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(input, true, false, true), 'xt', false) end
local function reset()
  vim.cmd 'enew!'
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'delete me', 'keep me', 'last line' })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  vim.fn.setreg('a', 'OLD')
  vim.fn.setreg('+', 'CLIPBOARD')
  vim.fn.setreg('*', 'PRIMARY')
end
for _, setting in ipairs { '', 'unnamedplus', 'unnamed' } do
  vim.o.clipboard = setting
  for _, command in ipairs { 'dd', 'D', 'cc<Esc>', 'C<Esc>', 'S<Esc>', 'Vd', 'viwc<Esc>' } do
    reset()
    keys(command)
    assert(vim.fn.getreg '+' == 'CLIPBOARD', setting .. ': ' .. command .. ' overwrote clipboard')
    assert(vim.fn.getreg '*' == 'PRIMARY', setting .. ': ' .. command .. ' overwrote primary selection')
    assert(vim.fn.getreg 'a' == 'OLD')
  end
  for _, command in ipairs { '"add', '"aD', '"acc<Esc>', '"aC<Esc>', '"aS<Esc>', 'V"ad' } do
    reset()
    keys(command)
    assert(vim.fn.getreg 'a' == 'delete me\n' or vim.fn.getreg 'a' == 'delete me', setting .. ': ' .. command .. ' lost explicit register')
  end
  reset()
  keys '"a2dd'
  assert(vim.fn.getreg 'a' == 'delete me\nkeep me\n', 'Counts must retain the selected register')
  for _, register in ipairs { '+', '*' } do
    reset()
    keys('"' .. register .. 'dd')
    assert(vim.fn.getreg(register) == 'delete me\n', 'Explicit clipboard selection must work')
  end
  reset()
  keys '"a<Esc>dd'
  assert(vim.fn.getreg '+' == 'CLIPBOARD' and vim.fn.getreg '*' == 'PRIMARY', 'Cancelled register prefixes must not leak')
  for _, command in ipairs { '"<Esc>dd', ':"<CR>dd', 'i"<Esc>dd', 'f"2dd', 'f"+dd', 'r"2dd' } do
    reset()
    keys(command)
    assert(vim.fn.getreg '+' == 'CLIPBOARD' and vim.fn.getreg '*' == 'PRIMARY', 'A quote outside a register prefix must not leak: ' .. command)
  end
end

-- Middle mouse clicks must not paste; middle-drag performs blockwise selection.
vim.o.mouse = 'a'
for _, prefix in ipairs { '', '2-', '3-', '4-' } do
  for _, mode in ipairs { 's', 'o', 'i', 'c' } do
    assert(vim.fn.maparg('<' .. prefix .. 'MiddleMouse>', mode) == '<Nop>', mode .. ': <' .. prefix .. 'MiddleMouse> must stay disabled')
  end
  for _, mode in ipairs { 'n', 'x' } do
    for _, event in ipairs { 'MiddleMouse', 'MiddleDrag', 'MiddleRelease' } do
      local key = '<' .. prefix .. event .. '>'
      local info = vim.fn.maparg(key, mode, false, true)
      assert(type(info.callback) == 'function' and info.expr == 1, mode .. ': ' .. key .. ' must be mapped as an expr callback')
    end
  end
end
local drag_cb = vim.fn.maparg('<MiddleDrag>', 'n', false, true).callback
local x_drag_cb = vim.fn.maparg('<MiddleDrag>', 'x', false, true).callback
local release_cb = vim.fn.maparg('<MiddleRelease>', 'n', false, true).callback
assert(drag_cb() == '<C-v><LeftDrag>', 'First middle-drag must start blockwise selection')
reset()
keys '<C-v>'
assert(x_drag_cb() == '<LeftDrag>', 'Subsequent middle-drag in block visual must extend selection directly')
keys '<Esc>'
assert(release_cb() == '<LeftRelease>', 'Middle release must finish drag via <LeftRelease>')
reset()
vim.o.clipboard = ''
vim.fn.setreg('"', 'UNNAMED_BEFORE')
keys '<MiddleMouse><MiddleRelease><2-MiddleMouse><2-MiddleRelease>i<MiddleMouse><Esc>'
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), { 'delete me', 'keep me', 'last line' }), 'Middle mouse must not paste into buffers')
assert(vim.fn.getreg '"' == 'UNNAMED_BEFORE', 'Middle mouse must not paste unnamed register')
local cmdline_text
vim.api.nvim_create_autocmd('CmdlineLeave', {
  once = true,
  callback = function() cmdline_text = vim.fn.getcmdline() end,
})
keys ':<MiddleMouse><2-MiddleMouse><Esc>'
assert(cmdline_text == '', 'Middle mouse must not paste into the command line')
print 'delete/change register tests passed'
