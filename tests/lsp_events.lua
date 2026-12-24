-- Run with: nvim --headless -i NONE -n -c "luafile tests/lsp_events.lua" -c "qa!"
-- Uses the real startup configuration, then simulates multiple LSP clients.
local first = vim.api.nvim_create_buf(true, false)
local second = vim.api.nvim_create_buf(true, false)
local clients = {}
local original_get = vim.lsp.get_client_by_id
local original_list = vim.lsp.get_clients
local original_clear = vim.lsp.buf.clear_references
local original_enable = vim.lsp.inlay_hint.enable
local original_enabled = vim.lsp.inlay_hint.is_enabled
local cleared, toggled
local illuminate = package.loaded.illuminate

local function client(id, buf, highlight)
  clients[id] = {
    id = id,
    buf = buf,
    supports_method = function(_, method) return method == 'textDocument/inlayHint' or (highlight and method == 'textDocument/documentHighlight') end,
  }
end

local function event(name, buf, id) vim.api.nvim_exec_autocmds(name, { buf = buf, data = { client_id = id }, group = 'kickstart-lsp-attach' }) end

local function detach(buf, id)
  vim.api.nvim_exec_autocmds('LspDetach', { buf = buf, data = { client_id = id }, group = 'kickstart-lsp-highlight' })
  clients[id] = nil
end

local function handlers(buf)
  local ok, result = pcall(vim.api.nvim_get_autocmds, { group = 'kickstart-lsp-highlight', event = 'CursorHold', buf = buf })
  return ok and #result or 0
end

local ok, err = xpcall(function()
  vim.lsp.get_client_by_id = function(id) return clients[id] end
  vim.lsp.get_clients = function(opts)
    return vim.tbl_filter(function(c) return c.buf == opts.bufnr end, vim.tbl_values(clients))
  end
  vim.lsp.buf.clear_references = function() cleared = vim.api.nvim_get_current_buf() end
  vim.lsp.inlay_hint.is_enabled = function(opts)
    assert(opts.bufnr == first)
    return true
  end
  vim.lsp.inlay_hint.enable = function(enabled, opts)
    assert(enabled == false)
    toggled = opts and opts.bufnr
  end

  require('custom.plugins.illuminate').setup()
  client(101, first, true)
  client(102, first, true)
  client(103, first, false)
  client(104, second, true)
  event('LspAttach', first, 101)
  assert(handlers(first) == 0, 'Illuminate must own reference highlighting when loaded')
  -- Also exercise the upstream fallback when Illuminate is absent.
  package.loaded.illuminate = nil
  for id = 101, 104 do
    event('LspAttach', clients[id].buf, id)
  end
  assert(handlers(first) == 1 and handlers(second) == 1, 'Highlight handlers must not accumulate')
  vim.api.nvim_buf_call(first, function() vim.fn.maparg('<leader>tH', 'n', false, true).callback() end)
  assert(toggled == first, 'Inlay hint toggle must only affect its buffer')

  detach(first, 103)
  assert(handlers(first) == 1, 'A diagnostic-only client must not disable highlights')
  detach(first, 101)
  assert(handlers(first) == 1, 'Another highlight client is still attached')
  vim.api.nvim_set_current_buf(second)
  detach(first, 102)
  assert(cleared == first, 'Detach must clear the affected buffer, not the current buffer')
  assert(handlers(first) == 0 and handlers(second) == 1, 'Other buffers must retain highlights')
end, debug.traceback)

vim.lsp.get_client_by_id = original_get
package.loaded.illuminate = illuminate
vim.lsp.get_clients = original_list
vim.lsp.buf.clear_references = original_clear
vim.lsp.inlay_hint.enable = original_enable
vim.lsp.inlay_hint.is_enabled = original_enabled
vim.api.nvim_buf_delete(first, { force = true })
vim.api.nvim_buf_delete(second, { force = true })
if not ok then error(err) end
print 'LSP event regression tests passed'
