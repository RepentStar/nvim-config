-- Run with: nvim --headless -u NONE -i NONE -n -l tests/java_root.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.pack.add = function() end
package.loaded['which-key'] = { add = function() end }
local java = require 'custom.plugins.java'
local root = vim.fn.tempname() .. '-java-root'
vim.fn.mkdir(root, 'p')

local function check(path, lines, expected)
  local file = vim.fs.joinpath(root, path)
  vim.fn.mkdir(vim.fs.dirname(file), 'p')
  vim.cmd.enew { bang = true }
  vim.api.nvim_buf_set_name(0, file)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  local actual = java.java_root(0)
  assert(actual == vim.fs.normalize(vim.fs.joinpath(root, expected)), path .. ': ' .. actual)
end

local ok, err = xpcall(function()
  check('Calc/calc/Main.java', { 'package calc;', 'class Main {}' }, 'Calc')
  check('Calc/calc/Other.java', { 'package calc;', 'class Other {}' }, 'Calc')
  check('Nested/com/example/Main.java', {
    '/* License: package wrong; */',
    '// package ignored;',
    'package com .',
    '  example;',
    'class Main {}',
  }, 'Nested')
  check('Sources/src/calc/Main.java', { 'package calc;', 'class Main {}' }, 'Sources/src')
  check('Mismatch/calc/Main.java', { 'package other.calc;', 'class Main {}' }, 'Mismatch/calc')
  check('Default/Main.java', { '// package fake;', 'class Main {}' }, 'Default')
  check('Malformed/calc/Main.java', { 'package bad..calc;', 'class Main {}' }, 'Malformed/calc')

  vim.fn.mkdir(vim.fs.joinpath(root, 'Marked'), 'p')
  vim.fn.writefile({ '<project />' }, vim.fs.joinpath(root, 'Marked', 'pom.xml'))
  check('Marked/src/calc/Main.java', { 'package calc;', 'class Main {}' }, 'Marked')
  vim.cmd.enew { bang = true }
  assert(java.java_root(0) == vim.fs.normalize(vim.fn.getcwd()))
end, debug.traceback)

vim.cmd.enew { bang = true }
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'Java root detection tests passed'
