-- Personal keymaps which do not belong to a specific plugin.

local map = vim.keymap.set

-- Route :q and :q! through :Q, while leaving longer commands like :qall alone.
vim.cmd [[cnoreabbrev <expr> q getcmdtype() ==# ':' && getcmdline() ==# 'q' ? 'Q' : 'q']]

vim.api.nvim_create_user_command('Q', function(opts)
  local current = vim.api.nvim_get_current_buf()
  local has_other_buffer = vim.iter(vim.api.nvim_list_bufs()):any(function(buf) return buf ~= current and vim.bo[buf].buflisted end)

  if not has_other_buffer then
    vim.cmd.quit { bang = opts.bang }
    return
  end

  if vim.bo[current].modified and not opts.bang then
    vim.api.nvim_err_writeln 'E37: No write since last change (add ! to override)'
    return
  end

  require('mini.bufremove').delete(current, opts.bang)
end, {
  bang = true,
  desc = 'Close the current buffer, or quit when it is the last one',
})

-- Keep delete/change operations out of the default register.
map({ 'n', 'x' }, 'd', '"_d', { desc = 'Delete (no clipboard)' })
map('n', 'D', '"_D', { desc = 'Delete to end of line (no clipboard)' })
map({ 'n', 'x' }, 'c', '"_c', { desc = 'Change (no clipboard)' })
map('n', 'C', '"_C', { desc = 'Change to end of line (no clipboard)' })
map('n', 'cc', '"_cc', { desc = 'Change line (no clipboard)' })
map('n', 'S', '"_S', { desc = 'Substitute line (no clipboard)' })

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
vim.fn.setreg(
  'l',
  table.concat({
    [[:%s/\v\[.{-}\]\(.{-}\)//g]],
    [[:%s/\v\\\[/$$/ge]],
    [[:%s/\v\\\]/$$/ge]],
    [[:%s/\v\\\(/$/ge]],
    [[:%s/\v\\\)/$/ge]],
  }, '\r')
)
vim.fn.setreg('m', [[:%s/\r$//g]] .. '\r')
vim.fn.setreg('d', [[:%s/。$//g]] .. '\r')
vim.fn.setreg('s', [[:%s/^#/##]] .. '\r')
