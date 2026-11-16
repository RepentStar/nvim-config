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
-- Reproduce creating a file before typing its package declaration.
vim.fn.writefile({ 'public class Main {', '  MissingType broken;', '}' }, source)

local ok, err = xpcall(function()
  vim.cmd.edit(vim.fn.fnameescape(source))
  local buf = vim.api.nvim_get_current_buf()
  assert(vim.wait(60000, function() return #vim.lsp.get_clients { bufnr = buf, name = 'jdtls' } > 0 end, 100), 'jdtls did not attach')
  local client = vim.lsp.get_clients({ bufnr = buf, name = 'jdtls' })[1]
  assert(client.config.root_dir == vim.fs.normalize(root .. '/calc'), client.config.root_dir)
  assert(
    vim.wait(60000, function()
      return vim.iter(vim.diagnostic.get(buf)):any(function(d) return d.message:find('MissingType', 1, true) ~= nil end)
    end, 100),
    'Initial default-package client did not publish diagnostics'
  )

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'package calc;', 'public class Main {', '  Helper helper;', '  MissingType broken;', '}' })
  vim.cmd.write()
  assert(
    vim.wait(60000, function()
      local clients = vim.lsp.get_clients { bufnr = buf, name = 'jdtls' }
      return #clients == 1 and clients[1].config.root_dir == vim.fs.normalize(root)
    end, 100),
    'Saving the package declaration did not switch to the source root'
  )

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
  local client_id = vim.lsp.get_clients({ bufnr = buf, name = 'jdtls' })[1].id
  vim.cmd.write()
  assert(vim.lsp.get_clients({ bufnr = buf, name = 'jdtls' })[1].id == client_id, 'Unchanged root must reuse the client')
  print 'Java package integration test passed (saved package switches root, sibling Helper resolved, unchanged root reuses client)'
end, debug.traceback)

for _, client in ipairs(vim.lsp.get_clients()) do
  client:stop(true)
end
vim.wait(5000, function() return #vim.lsp.get_clients() == 0 end, 50)
vim.fn.delete(vim.fs.dirname(root), 'rf')
vim.fn.delete(java.workspace_dir(vim.fs.normalize(root)), 'rf')
vim.fn.delete(java.workspace_dir(vim.fs.normalize(root .. '/calc')), 'rf')
if not ok then error(err) end
