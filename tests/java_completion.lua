-- nvim --headless -u NONE -i NONE -n -l tests/java_completion.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local base = vim.fn.stdpath 'data' .. '/site/pack/core/opt/'
for _, plugin in ipairs { 'mason.nvim', 'nvim-jdtls', 'blink.cmp' } do
  vim.opt.rtp:append(base .. plugin)
end
require('mason').setup()
vim.pack.add = function() end
require 'custom.plugins.java'
vim.cmd 'filetype on'
local root = vim.fn.tempname() .. ' java completion'
vim.fn.mkdir(root, 'p')
local source = root .. '/Main.java'
vim.fn.writefile({ 'class Main {', '  void demo() {', '    System.out.println();', '  }', '}' }, source)
local ok, err = xpcall(function()
  vim.cmd.edit(vim.fn.fnameescape(source))
  local buf = vim.api.nvim_get_current_buf()
  assert(
    vim.wait(45000, function() return #vim.lsp.get_clients { bufnr = buf, name = 'jdtls' } > 0 end, 100),
    'jdtls did not attach; see ' .. vim.lsp.log.get_filename()
  )
  local client = vim.lsp.get_clients({ bufnr = buf, name = 'jdtls' })[1]
  assert(client.config.capabilities.textDocument.completion.completionItem.snippetSupport, 'blink completion capabilities were not passed to jdtls')
  local response, failure = client:request_sync('textDocument/completion', {
    textDocument = { uri = vim.uri_from_bufnr(buf) },
    position = { line = 2, character = 18 },
    context = { triggerKind = 1 },
  }, 30000, buf)
  assert(response and not response.err, vim.inspect(response or failure))
  local items = (response.result or {}).items or response.result or {}
  assert(
    vim.iter(items):any(function(item) return item.label:find('println', 1, true) ~= nil end),
    'Expected println completion: ' .. vim.inspect(response.result)
  )
  print('Java completion integration test passed (' .. #items .. ' items)')
end, debug.traceback)
for _, client in ipairs(vim.lsp.get_clients()) do
  client:stop(true)
end
vim.wait(5000, function() return #vim.lsp.get_clients() == 0 end, 50)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
