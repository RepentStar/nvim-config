-- Personal keymaps which do not belong to a specific plugin.

local map = vim.keymap.set

map('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic location list' })

-- Disable middle-click pasting. In normal/visual modes, middle-clicking only
-- positions the cursor (or drags window borders/statuslines), and dragging on
-- buffer text performs a blockwise selection (like Alt+drag).
local middle_block_drag
local function middle_press()
  middle_block_drag = vim.fn.getmousepos().line > 0
  return '<LeftMouse>'
end
local function middle_drag()
  if middle_block_drag == false then return '<LeftDrag>' end
  return (vim.api.nvim_get_mode().mode == '\22' and '' or '<C-v>') .. '<LeftDrag>'
end
local function middle_release()
  middle_block_drag = nil
  return '<LeftRelease>'
end
for _, prefix in ipairs { '', '2-', '3-', '4-' } do
  map({ 's', 'o', 'i', 'c' }, '<' .. prefix .. 'MiddleMouse>', '<Nop>', { desc = 'Disable middle-click paste' })
  map({ 'n', 'x' }, '<' .. prefix .. 'MiddleMouse>', middle_press, { expr = true, desc = 'Move cursor to middle click (no paste)' })
  map({ 'n', 'x' }, '<' .. prefix .. 'MiddleDrag>', middle_drag, { expr = true, desc = 'Blockwise selection (middle-drag)' })
  map({ 'n', 'x' }, '<' .. prefix .. 'MiddleRelease>', middle_release, { expr = true, desc = 'Finish middle-drag selection' })
end

-- Restrict search match starts to the last visual selection.
map('x', '<leader>/', '<Esc>/\\%V', { desc = 'Search forward in selection' })
map('x', '<leader>?', '<Esc>?\\%V', { desc = 'Search backward in selection' })

-- Route :q and :q! through :Q, while leaving longer commands like :qall alone.
vim.cmd [[cnoreabbrev <expr> q getcmdtype() ==# ':' && getcmdline() ==# 'q' ? 'Q' : 'q']]

vim.api.nvim_create_user_command('Q', function(opts) vim.cmd.quit { bang = opts.bang } end, {
  bang = true,
  desc = 'Close the current window, or quit when it is the last window',
})

-- Default deletes/changes leave the clipboard alone; explicit registers win.
-- v:register is also '+'/'*' for implicit clipboard use. Remember a typed
-- register prefix so an explicit "+dd remains distinguishable from plain dd.
local register_input, explicit_register = 0, nil
-- This mapping only runs for a register command, not for the quote in f"/r".
map({ 'n', 'x' }, '"', function()
  register_input, explicit_register = 1, nil
  return '"'
end, { expr = true, desc = 'Select register' })
vim.on_key(function(key)
  local mode = vim.api.nvim_get_mode().mode
  if mode ~= 'n' and mode ~= 'v' and mode ~= 'V' and mode ~= '\22' then
    register_input, explicit_register = 0, nil
    return
  end
  if register_input == 1 then
    register_input = 2
  elseif register_input == 2 then
    explicit_register, register_input = key:match '^[%w"%.:%%#=*+_/%-]$', 0
  elseif not key:match '^%d$' then
    explicit_register = nil
  end
end, vim.api.nvim_create_namespace 'custom-delete-register')

local function delete_map(mode, key, desc)
  map(mode, key, function()
    local register = vim.v.register
    local default = not explicit_register and (register == '"' or register == '+' or register == '*')
    return (default and '"_' or '') .. key
  end, { expr = true, desc = desc })
end
delete_map({ 'n', 'x' }, 'd', 'Delete (no clipboard)')
delete_map('n', 'D', 'Delete to end of line (no clipboard)')
delete_map({ 'n', 'x' }, 'c', 'Change (no clipboard)')
delete_map('n', 'C', 'Change to end of line (no clipboard)')
delete_map('n', 'cc', 'Change line (no clipboard)')
delete_map('n', 'S', 'Substitute line (no clipboard)')

-- Move lines without touching registers.
map('n', '<A-j>', '<cmd>move .+1<CR>==', { desc = 'Move line down' })
map('n', '<A-k>', '<cmd>move .-2<CR>==', { desc = 'Move line up' })
map('x', '<A-j>', ":move '>+1<CR>gv=gv", { desc = 'Move selection down' })
map('x', '<A-k>', ":move '<-2<CR>gv=gv", { desc = 'Move selection up' })

-- Read or save the current file with an explicitly selected encoding.
local encodings = {
  u = { 'utf-8', 'UTF-8' },
  g = { 'gb18030', 'GB18030' },
  k = { 'gbk', 'GBK' },
  b = { 'big5', 'Big5' },
  l = { 'latin1', 'Latin-1' },
  s = { 'shift_jis', 'Shift-JIS' },
  j = { 'euc-jp', 'EUC-JP' },
  r = { 'euc-kr', 'EUC-KR' },
}

for key, encoding in pairs(encodings) do
  map('n', '<leader>e' .. key, function() vim.cmd.edit { args = { '++enc=' .. encoding[1] }, bang = false } end, { desc = 'Read as ' .. encoding[2] })
  map('n', '<leader>e' .. key:upper(), function() vim.cmd.write { args = { '++enc=' .. encoding[1] }, bang = false } end, { desc = 'Save as ' .. encoding[2] })
end

-- Blink's <C-k> is used for completion navigation, so expose signature help
-- through the toggle group instead.
map('n', '<leader>ts', function()
  local blink = require 'blink.cmp'
  if blink.is_signature_visible() then
    blink.hide_signature()
  else
    blink.show_signature()
  end
end, { desc = '[T]oggle [S]ignature help' })

require('which-key').add {
  { '<leader>b', group = '[B]uffer' },
  { '<leader>e', group = '[E]ncoding' },
  { '<leader>r', group = '[R]un' },
}

-- Persistent text-cleanup macros. Register after ShaDa loads and use explicit
-- characterwise mode so trailing <CR> stays a single command execution.
local function set_cleanup_macros()
  vim.fn.setreg('l', table.concat({
    [[:%s/\v\[.{-}\]\(.{-}\)//ge]],
    [[:%s/\v\\\[/$$/ge]],
    [[:%s/\v\\\]/$$/ge]],
    [[:%s/\v\\\(/$/ge]],
    [[:%s/\v\\\)/$/ge]],
  }, '\r') .. '\r', 'c')
  vim.fn.setreg('d', table.concat({
    [[:%s/ $//ge]],
    [[:%s/。$//ge]],
  }, '\r') .. '\r', 'c')
  vim.fn.setreg('m', [[:%s/\r$//g]] .. '\r', 'c')
  vim.fn.setreg('s', [[:%s/^#/##]] .. '\r', 'c')
end

set_cleanup_macros()
if vim.v.vim_did_enter == 0 then
  vim.api.nvim_create_autocmd('VimEnter', {
    group = vim.api.nvim_create_augroup('custom-cleanup-macros', { clear = true }),
    once = true,
    callback = set_cleanup_macros,
  })
end
