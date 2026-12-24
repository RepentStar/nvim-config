-- nvim --headless -u NONE -i NONE -n -l tests/markdown_pipes.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local markdown = require 'custom.markdown'
local source = {
  '| key | value |',
  '| --- | --- |',
  '| `hour|region` | ok |',
  '| ``a`|b`` and `c|d` | ok |',
  '| `already\\|escaped` | ok |',
  '| `two\\\\|slashes` | ok |',
  '| literal \\`a|b\\` | ok |',
  '| unmatched `a|b | ok |',
  '',
  'Prose `hour|region` stays unchanged.',
  '',
  '~~~markdown',
  '| key | value |',
  '| --- | --- |',
  '| `hour|region` | ok |',
  '~~~',
  '',
  '    | key | value |',
  '    | --- | --- |',
  '    | `hour|region` | ok |',
  '',
  '`hour|region` | value',
  '--- | ---',
  '`a|b` | ok',
  '',
  '> | key | value |',
  '> | --- | --- |',
  '> | `hour|region` | ok |',
}
local result = markdown.normalize(source)
assert(result[3] == '| `hour\\|region` | ok |')
assert(result[4] == '| ``a`\\|b`` and `c\\|d` | ok |')
assert(result[6] == '| `two\\\\\\|slashes` | ok |')
assert(result[22] == '`hour\\|region` | value', 'Headers without outer pipes must normalize')
assert(result[24] == '`a\\|b` | ok')
assert(result[28] == '> | `hour\\|region` | ok |')
for _, row in ipairs { 5, 7, 8, 10, 15, 20 } do
  assert(result[row] == source[row], 'Must preserve escaped pipes, literal backticks, prose and code blocks: ' .. row)
end
assert(vim.deep_equal(markdown.normalize(result), result), 'Repeated formatting must not add escapes')
assert(source[3] == '| `hour|region` | ok |', 'Normalization must not mutate its input')
local ranged = markdown.normalize(source, { start = { 3, 0 }, ['end'] = { 3, #source[3] } })
assert(ranged[3] == result[3] and ranged[4] == source[4], 'Range formatting must preserve other rows')

-- Missing Markdown parser must degrade gracefully instead of failing saves.
local get_parser = vim.treesitter.get_string_parser
vim.treesitter.get_string_parser = function() error 'missing Markdown parser' end
local fallback_ok, fallback_result = pcall(markdown.normalize, source)
vim.treesitter.get_string_parser = get_parser
assert(fallback_ok and vim.deep_equal(fallback_result, source), 'Missing parser must leave Markdown lines unchanged')

-- Real Conform pipeline: escaping must run before Prettier, including ranges.
vim.pack.add { 'https://github.com/stevearc/conform.nvim' }
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/mason.nvim')
require('mason').setup()
vim.g.custom_toolchains = { npm = true }
require('conform').setup(require 'custom.formatting')
vim.api.nvim_buf_set_name(0, vim.fn.tempname() .. '.md')
vim.bo.filetype = 'markdown'
local table_source = { '| key | value |', '| --- | --- |', '| `hour|region` | ok |', '', '1) Plain' }
local function format(range, on_save)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, table_source)
  local err
  if on_save then
    vim.api.nvim_exec_autocmds('BufWritePre', { buf = 0 })
  else
    require('conform').format({ timeout_ms = 5000, range = range }, function(failure) err = failure end)
  end
  assert(not err, tostring(err))
  local formatted = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  assert(formatted[3]:find('`hour\\|region`', 1, true), 'Prettier must preserve the complete code span')
  assert(not formatted[3]:find('hour ', 1, true), 'Prettier must not split the cell')
  if range then
    assert(formatted[5] == table_source[5], 'Range formatting must leave outside prose unchanged')
  else
    assert(formatted[5] == '1. Plain', 'Full formatting and saves must run real Prettier')
  end
  local parser = vim.treesitter.get_parser(0, 'markdown')
  local rows = 0
  local function visit(node)
    if node:type() == 'pipe_table_header' or node:type() == 'pipe_table_row' then
      local cells = 0
      for child in node:iter_children() do
        if child:type() == 'pipe_table_cell' then cells = cells + 1 end
      end
      assert(cells == 2, 'Renderer parser must see exactly two columns')
      rows = rows + 1
    end
    for child in node:iter_children() do
      visit(child)
    end
  end
  visit(parser:parse()[1]:root())
  assert(rows == 2, 'Both header and body must remain a parsed table')
end
format()
format { start = { 3, 0 }, ['end'] = { 3, #table_source[3] } }
format(nil, true)
print 'Markdown table pipe tests passed'
