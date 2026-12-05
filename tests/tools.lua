-- Run with: nvim --headless -u NONE -i NONE -n -l tests/tools.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
for _, plugin in ipairs { 'mason.nvim', 'conform.nvim', 'nvim-lint' } do
  vim.opt.rtp:append(base .. plugin)
end
require('mason').setup()
local registry = require 'mason-registry'
local toolchains = require 'custom.toolchains'
for _, name in ipairs(require 'custom.tools') do
  assert(registry.get_package(name):is_installed(), 'Missing tool: ' .. name)
end
local conform = require 'conform'
conform.setup(require 'custom.formatting')
local examples = {
  { ft = 'lua', ext = 'lua', formatter = 'stylua', text = 'local function hello()\nprint("one")\nprint("two")\nend' },
  { toolchain = 'python', ft = 'python', ext = 'py', formatter = 'black', text = 'x={"a":1}', expected = 'x = {"a": 1}' },
  { toolchain = 'c', ft = 'c', ext = 'c', formatter = 'clang_format', text = 'int main(){return 0;}' },
  { toolchain = 'shell', ft = 'sh', ext = 'sh', formatter = 'shfmt', text = 'if true;then echo hi;fi' },
  { toolchain = 'npm', ft = 'javascript', ext = 'js', formatter = 'prettier', text = 'const x={a:1}' },
}
for _, example in ipairs(examples) do
  if not example.toolchain or toolchains.enabled(example.toolchain) then
    vim.cmd.enew { bang = true }
    local name = example.ft == 'lua' and vim.fn.getcwd() .. '/stylua-test.lua' or vim.fn.tempname() .. '.' .. example.ext
    vim.api.nvim_buf_set_name(0, name)
    vim.bo.filetype = example.ft
    assert(conform.get_formatter_info(example.formatter).available, example.formatter)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(example.text, '\n', { plain = true }))
    local done, failure = false, nil
    conform.format({ async = true }, function(err)
      failure, done = err, true
    end)
    assert(vim.wait(20000, function() return done end), example.formatter .. ' timed out')
    assert(not failure, vim.inspect(failure))
    local result = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    assert(result ~= example.text, example.formatter .. ' did not format')
    if example.expected then assert(result == example.expected, result) end
    if example.ft == 'lua' then assert(result:find('\n  print', 1, true), 'StyLua must read the project two-space configuration') end
  end
end
if toolchains.enabled 'npm' then
  local lint = require 'lint'
  vim.bo.filetype = 'markdown'
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'missing top-level heading' })
  lint.try_lint 'markdownlint'
  local namespace = lint.get_namespace 'markdownlint'
  assert(vim.wait(20000, function() return #vim.diagnostic.get(0, { namespace = namespace }) > 0 end), 'No Markdown diagnostics')
end
print 'formatter and linter integration tests passed'
