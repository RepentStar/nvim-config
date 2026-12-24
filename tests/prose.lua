-- nvim --headless -u NONE -i NONE -n -l tests/prose.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/pangu.vim')
vim.cmd 'runtime plugin/pangu.vim'
require 'custom.autocmds'
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
vim.bo.filetype = 'markdown'
local function format(lines)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
  return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end
vim.bo.filetype = 'text'
assert(format({ '你好world' })[1] == '你好world', 'Pangu must skip plain text on save')
vim.bo.filetype = 'markdown'
local cases = {
  { '    print("你好world")' },
  { '> ```python', '> print("你好world")', '> ```' },
  { '- ```python', '  print("你好world")', '  ```' },
  { '> - ~~~python', '>   print("你好world")', '>   ~~~' },
  { '[ref]: https://example.com/中文path', '  "中文title"' },
  { '内联 `跨行', '[中文]code` 保留' },
  { '[中文label][中文ref]', '', '[中文ref]: 目录/中文path.md' },
  { '[中文label][]', '', '[中文label]: 目录/中文path.md' },
  { '[中文ref]', '', '[中文ref]: 目录/中文path.md' },
  { '[链接](目录/中文path.md "中文title") 与 ![图片](目录/中文image.png)' },
  { '<https://example.com/中文path>' },
  { [=[公式 $\text{中文ABC}^*$（$W^* = 4$）]=] },
}
for _, protected in ipairs(cases) do
  local lines = { '开始test', '' }
  vim.list_extend(lines, protected)
  vim.list_extend(lines, { '', '结束test' })
  local result = format(lines)
  assert(result[1] == '开始 test' and result[#result] == '结束 test', 'Prose spacing must still work around protected syntax')
  for row = 3, #lines - 2 do
    assert(result[row] == lines[row], 'Protected Markdown changed: ' .. lines[row] .. ' -> ' .. result[row])
  end
end
assert(format({ '正文test $中文ABC$ 结束test' })[1] == '正文 test $中文ABC$ 结束 test', 'Pangu must only space prose around inline math')
-- Missing parsers and placeholder collisions must leave content untouched.
local get_parser = vim.treesitter.get_string_parser
vim.treesitter.get_string_parser = function() error 'missing Markdown parser' end
local lines = { '你好world', '', '    print("你好world")' }
assert(vim.deep_equal(format(lines), lines))
vim.treesitter.get_string_parser = get_parser
local add_language = vim.treesitter.language.add
vim.treesitter.language.add = function(language)
  if language == 'markdown_inline' then error 'missing Markdown inline parser' end
  return add_language(language)
end
assert(vim.deep_equal(format(lines), lines))
vim.treesitter.language.add = add_language
lines = { '你好world \1existing\2' }
assert(vim.deep_equal(format(lines), lines))
print 'prose code/link preservation tests passed'
