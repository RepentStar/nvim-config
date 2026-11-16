-- Personal keymaps which do not belong to a specific plugin.

local map = vim.keymap.set

-- Restrict search match starts to the last visual selection.
map('x', '<leader>/', '<Esc>/\\%V', { desc = 'Search forward in selection' })
map('x', '<leader>?', '<Esc>?\\%V', { desc = 'Search backward in selection' })

-- Route :q and :q! through :Q, while leaving longer commands like :qall alone.
vim.cmd [[cnoreabbrev <expr> q getcmdtype() ==# ':' && getcmdline() ==# 'q' ? 'Q' : 'q']]

vim.api.nvim_create_user_command('Q', function(opts)
  local current = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local normal_windows = vim.tbl_filter(function(id) return vim.api.nvim_win_get_config(id).relative == '' end, vim.api.nvim_list_wins())

  -- Closing the last editing window exits Neovim. Let :quit check for
  -- unsaved buffers before deleting anything, including hidden buffers.
  if #normal_windows == 1 and normal_windows[1] == win then
    vim.cmd.quit { bang = opts.bang }
    return
  end

  if vim.bo[current].modified and not opts.bang then
    vim.api.nvim_err_writeln 'E37: No write since last change (add ! to override)'
    return
  end

  if require('mini.bufremove').delete(current, opts.bang) and vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
end, {
  bang = true,
  desc = 'Delete the current buffer and close its window, or quit at the last window',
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

-- Persistent text-cleanup macros.
vim.fn.setreg('l', table.concat({
  [[:%s/\v\[.{-}\]\(.{-}\)//ge]],
  [[:%s/\v\\\[/$$/ge]],
  [[:%s/\v\\\]/$$/ge]],
  [[:%s/\v\\\(/$/ge]],
  [[:%s/\v\\\)/$/ge]],
}, '\r') .. '\r')
vim.fn.setreg('d', table.concat({
  [[:%s/ $//ge]],
  [[:%s/。$//ge]],
}, '\r') .. '\r')
vim.fn.setreg('m', [[:%s/\r$//g]] .. '\r')
vim.fn.setreg('s', [[:%s/^#/##]] .. '\r')
