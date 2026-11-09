-- Run with: nvim --headless -u NONE -i NONE -n -l tests/java_packages.lua
-- Requires installed jdtls, nvim-jdtls, blink.cmp, Mason and JDK 25+.
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
for _, plugin in ipairs { 'mason.nvim', 'nvim-jdtls', 'blink.cmp' } do
  vim.opt.rtp:append(base .. plugin)
end
require('mason').setup()
vim.pack.add = function() end
local java = require 'custom.plugins.java'
vim.cmd 'filetype on'
local root = vim.fn.tempname() .. '-java-packages/Calc'
vim.fn.mkdir(root .. '/calc', 'p')
local source = root .. '/calc/Main.java'
vim.fn.writefile({ 'package calc;', 'public class Helper {}' }, root .. '/calc/Helper.java')
vim.fn.writefile({ 'package calc;', 'public class Main {', '  Helper helper;', '  MissingType broken;', '}' }, source)

local ok, err = xpcall(function()
  vim.cmd.edit(vim.fn.fnameescape(source))
  local buf = vim.api.nvim_get_current_buf()
  assert(vim.wait(60000, function() return #vim.lsp.get_clients { bufnr = buf, name = 'jdtls' } > 0 end, 100), 'jdtls did not attach')
  local client = vim.lsp.get_clients({ bufnr = buf, name = 'jdtls' })[1]
  assert(client.config.root_dir == vim.fs.normalize(root), client.config.root_dir)

  -- A deliberate error proves diagnostics have actually run; an initially
  -- empty diagnostic list alone would not verify package resolution.
  assert(
    vim.wait(60000, function()
      return vim.iter(vim.diagnostic.get(buf)):any(function(d) return d.message:find('MissingType', 1, true) ~= nil end)
    end, 100),
    'Expected deliberate MissingType diagnostic: ' .. vim.inspect(vim.diagnostic.get(buf))
  )
  assert(
    vim.wait(30000, function()
      local diagnostics = vim.diagnostic.get(buf)
      return #diagnostics > 0 and vim.iter(diagnostics):all(function(d) return d.message:find('MissingType', 1, true) ~= nil end)
    end, 100),
    'Unexpected diagnostics: ' .. vim.inspect(vim.diagnostic.get(buf))
  )

  vim.api.nvim_buf_set_lines(buf, 3, 4, false, {})
  assert(vim.wait(30000, function() return #vim.diagnostic.get(buf) == 0 end, 100), vim.inspect(vim.diagnostic.get(buf)))
  print 'Java package integration test passed (root Calc, package calc, sibling Helper resolved, no diagnostics)'
end, debug.traceback)

for _, client in ipairs(vim.lsp.get_clients()) do
  client:stop(true)
end
vim.wait(5000, function() return #vim.lsp.get_clients() == 0 end, 50)
vim.fn.delete(vim.fs.dirname(root), 'rf')
vim.fn.delete(java.workspace_dir(vim.fs.normalize(root)), 'rf')
if not ok then error(err) end
