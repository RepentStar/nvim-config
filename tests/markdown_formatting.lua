-- nvim --headless -u NONE -i NONE -n -l tests/markdown_formatting.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
vim.pack.add { 'https://github.com/stevearc/conform.nvim' }
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/mason.nvim')
require('mason').setup()
vim.g.custom_toolchains = { npm = true }
local config = require 'custom.formatting'
local conform = require 'conform'
conform.setup(config)
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
vim.bo.filetype = 'markdown'

local source = {
  '1. First step',
  '2. Open the activity',
  '',
  '    <img src="assets/one.jpg" alt="First image" width="320">',
  '',
  '    <img src="assets/two.jpg" alt="Second image" width="320">',
  '',
  '    Description',
  '',
  '3. Next step',
  '',
  '    <img src="assets/three.jpg" alt="Third image" width="320">',
  '',
  '<img src="assets/outside.jpg" alt="Outside list" width="320">',
}
vim.api.nvim_buf_set_lines(0, 0, -1, false, source)
local function format(range)
  local err
  conform.format({ timeout_ms = 5000, range = range }, function(failure) err = failure end)
  assert(not err, tostring(err))
  return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end
local formatted = format()
for _, row in ipairs { 4, 6, 12, 14 } do
  assert(formatted[row] == source[row], 'Image indentation and attributes must be preserved: ' .. row)
end
assert(vim.deep_equal(format(), formatted), 'Repeated formatting must preserve HTML indentation')
assert(vim.deep_equal(format { start = { 4, 0 }, ['end'] = { 6, #formatted[6] } }, formatted), 'Range formatting must remain stable')
for _ = 1, 3 do
  vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
  assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), formatted), 'Repeated saves must preserve HTML indentation')
end

vim.api.nvim_buf_set_lines(0, 0, -1, false, { '1) Plain' })
assert(format()[1] == '1. Plain', 'Prettier must still format Markdown without inline math')

local range_source = { '| key | value |', '| --- | --- |', '| `hour|region` | ok |', '', '1) Outside' }
vim.api.nvim_buf_set_lines(0, 0, -1, false, range_source)
local range_formatted = format { start = { 3, 0 }, ['end'] = { 3, #range_source[3] } }
assert(range_formatted[3]:find('`hour\\|region`', 1, true), 'Range formatting must normalize the selected table row')
assert(range_formatted[5] == range_source[5], 'Range formatting must leave unformatted text outside the range unchanged')

local markdown = require 'custom.markdown'
local detection_cases = {
  { lines = { 'Plain text' }, expected = false },
  { lines = { '$w^*$ and $W^*$' }, expected = true },
  { lines = { '`$w^*$ and $W^*$`' }, expected = false },
  { lines = { '```tex', '$w^*$ and $W^*$', '```' }, expected = false },
  { lines = { '价格 $5 和 $10 不变' }, expected = false },
  { lines = { [[\$w^*$]] }, expected = false },
  { lines = { [[\\$w^*$]] }, expected = true },
  { lines = { '$$', 'w^*', '$$' }, expected = false },
  { lines = { '$x^*$2 and $W^*$3' }, expected = true },
  { lines = { '[公式 $w^*$](target)' }, expected = true },
  { lines = { '[target](https://example.com/$w^*$)' }, expected = false },
  { lines = { '价格 $5，公式 $w^*$ 与 $W^*$' }, expected = true },
  { lines = { [=[价格 $5，公式 $a = \$$ 与 $w^*$$W^*$]=] }, expected = true },
}
for _, case in ipairs(detection_cases) do
  local masked, restore = markdown.mask_math(case.lines)
  assert((restore ~= nil) == case.expected, 'Inline math detection: ' .. vim.inspect(case.lines))
  if restore then assert(restore(table.concat(masked, '\n')) == table.concat(case.lines, '\n')) end
end
local masked, restore = markdown.mask_math { '$a^*$', '$b^*$', vim.fn.nr2char(0xe000) }
assert(not restore(masked[1]), 'Missing math must reject the whole result')
assert(not restore(masked[1] .. masked[1]), 'Duplicate math must reject the whole result')
assert(not restore(masked[2] .. masked[1]), 'Reordered math must reject the whole result')
assert(restore(table.concat(masked)) == '$a^*$$b^*$' .. vim.fn.nr2char(0xe000), 'Existing private-use characters must round trip')
local short = string.rep('$x$ ', 12)
assert(vim.fn.strdisplaywidth(markdown.mask_math({ short })[1]) == #short, 'Short formulas must keep their display width in longer documents')
local protected_spans = markdown.protected_spans
markdown.protected_spans = function() error 'missing parser' end
local failure
config.formatters.markdown_prettier.format(nil, { buf = 0 }, { '$w^*$' }, function(err, output)
  failure = err
  assert(output == nil, 'Parser failure must never return masked or unprotected output')
end)
markdown.protected_spans = protected_spans
assert(failure and failure:find('missing parser', 1, true), 'Missing parser must prevent unsafe formatting')

local math_source = {
  [[标准化观测值 $z' = (+1, +1, -1, -1)$。局部 Moran 指数以行标准化权重 $w_{ij}^*$（$W^* = 4$）为例，局部 $G_i$ 以不含自身的二值邻接权重为例：]],
  '',
  '1) First $w_{ij}^*$ 和 $W^* = 4$ *emphasis*',
  '',
  '`$w^*$ 与 $W^*$`',
  '',
  '```tex',
  '$w^*$ 与 $W^*$',
  '```',
  '',
  '价格 $5 和 $10 不变',
  '',
  '$$',
  'W^* = 4',
  '$$',
  '',
  '$x^*$2 and $W^*$3',
  '',
  [=[价格 $5，公式 $w^*$ 与 $W^*$，百分比 $a = 50\%$]=],
  '',
  '[公式 $w^*$ 和 $W^*$](target)',
  '',
  [=[相邻公式 $w^*$$W^*$ 和 $a = \$$]=],
  '',
  '1) Outside',
}
vim.api.nvim_buf_set_lines(0, 0, -1, false, math_source)
local math_expected = vim.list_slice(math_source)
math_expected[3] = '1. First $w_{ij}^*$ 和 $W^* = 4$ _emphasis_'
math_expected[#math_expected] = '1. Outside'
local math_formatted = format()
assert(vim.deep_equal(math_formatted, math_expected), 'Format prose around intact math: ' .. vim.inspect(math_formatted))
assert(vim.deep_equal(format(), math_formatted), 'Repeated formatting must preserve inline math')
assert(vim.deep_equal(format { start = { 1, 0 }, ['end'] = { 3, #math_formatted[3] } }, math_formatted), 'Range formatting must preserve inline math')
vim.api.nvim_buf_set_lines(0, 0, -1, false, math_source)
local partial = format { start = { 3, 0 }, ['end'] = { 3, #math_source[3] } }
assert(partial[1] == math_source[1] and partial[#partial] == '1) Outside', 'Range formatting must respect unselected lines')
local async_done, async_err = false, nil
assert(conform.format({ async = true }, function(failure)
  async_err = failure
  async_done = true
end))
assert(vim.wait(5000, function() return async_done end), 'Async Markdown formatting did not finish')
assert(not async_err, tostring(async_err))
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), math_formatted), 'Async formatting must preserve inline math')
vim.api.nvim_buf_set_lines(0, 0, -1, false, math_source)
for _ = 1, 3 do
  vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
  assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), math_formatted), 'Repeated saves must preserve inline math')
end

vim.api.nvim_buf_set_lines(0, 0, -1, false, { '|key|weight|', '|---|---|', '|`a|b`|$w_{ij}^*$ 和 $W^* = 4$|' })
local aligned = format()
assert(aligned[3]:find([=[`a\|b`]=], 1, true), 'Normalize table code pipes before protecting formulas')
assert(aligned[3]:find('$w_{ij}^*$ 和 $W^* = 4$', 1, true), 'Table formulas must stay intact')
assert(vim.fn.strdisplaywidth(aligned[1]) == vim.fn.strdisplaywidth(aligned[3]), 'Prettier must pad columns to the restored formula width')
assert(vim.deep_equal(format(), aligned), 'Formatted math tables must remain stable')

-- Optionally verify a real document in memory, without writing it to disk.
if arg[1] then
  vim.api.nvim_buf_set_name(0, arg[1])
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn.readfile(arg[1]))
  local document = format()
  for _ = 1, 3 do
    vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), document), 'Document must remain stable after repeated saves')
  end
end

assert(config.formatters.prettier == nil, 'Prettier must use project configuration')
assert(config.formatters.stylua == nil, 'StyLua must use project configuration')
print 'Markdown formatting tests passed'
