-- lua/custom/encoding.lua
-- 用指定编码重新读取当前文件；文件有未保存修改时，:edit 会要求先处理修改。

local function reread(encoding)
  return function() vim.cmd.edit { args = { '++enc=' .. encoding }, bang = false } end
end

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

for key, value in pairs(encodings) do
  vim.keymap.set('n', '<leader>e' .. key, reread(value[1]), { desc = 'Read as ' .. value[2] })
end

pcall(function() require('which-key').add { { '<leader>e', group = '[E]ncoding' } } end)
