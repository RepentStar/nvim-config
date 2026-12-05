-- nvim --headless -u NONE -i NONE -n -l tests/markdown_formatting.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
vim.pack.add { 'https://github.com/stevearc/conform.nvim' }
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
  vim.api.nvim_exec_autocmds('BufWritePre', { buffer = 0 })
  assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), formatted), 'Repeated saves must preserve HTML indentation')
end

-- Optionally verify a real document in memory, without writing it to disk.
if arg[1] then
  vim.api.nvim_buf_set_name(0, arg[1])
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.fn.readfile(arg[1]))
  local document = format()
  for _ = 1, 3 do
    vim.api.nvim_exec_autocmds('BufWritePre', { buffer = 0 })
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), document), 'Document must remain stable after repeated saves')
  end
end

assert(config.formatters.prettier == nil, 'Prettier must use project configuration')
assert(config.formatters.stylua == nil, 'StyLua must use project configuration')
print 'Markdown HTML formatting tests passed'
