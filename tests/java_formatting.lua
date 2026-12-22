-- nvim --headless -u NONE -i NONE -n -l tests/java_formatting.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)
local formatting = require 'custom.java_formatting'
local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_name(buf, vim.fn.tempname() .. '.java')
vim.bo.filetype = 'java'
local source = {
  'class Main {',
  '  String text = "中文🙂 a b";',
  '  /** Some documentation with several words. */',
  '  int count=1;',
  '}',
}
local function reset() vim.api.nvim_buf_set_lines(buf, 0, -1, false, source) end
local function replacement(lines)
  return { { range = { start = { line = 0, character = 0 }, ['end'] = { line = #source, character = 0 } }, newText = table.concat(lines, '\n') .. '\n' } }
end
local formatted = {
  'class Main {',
  '    String text = "中文🙂 a b";',
  '    /** Some documentation',
  '     * with several words. */',
  '    int count = 1;',
  '}',
}
assert(formatting.valid_edits(source, replacement(formatted), 'utf-16'), 'Layout and comment wrapping must remain supported')
local malformed = vim.deepcopy(source)
malformed[2] = '  String te = "中文🙂 a b";'
assert(not formatting.valid_edits(source, replacement(malformed), 'utf-16'), 'Identifier truncation must be rejected')
malformed = vim.deepcopy(source)
malformed[2] = '  String text = "中文🙂 ab";'
assert(not formatting.valid_edits(source, replacement(malformed), 'utf-16'), 'Whitespace inside string literals is content')
local block = { 'class Main {', 'String text = """', '    a b', '    """;', '}' }
local indented_block = { 'class Main {', '    String text = """', '        a b', '        """;', '}' }
assert(formatting.valid_edits(block, replacement(indented_block), 'utf-16'), 'Incidental text-block indentation may change')
indented_block[3] = '        ab'
assert(not formatting.valid_edits(block, replacement(indented_block), 'utf-16'), 'Meaningful spaces in a text block must survive')
assert(not formatting.valid_edits({ '// comment', 'int count = 1;' }, {
  { range = { start = { line = 0, character = 10 }, ['end'] = { line = 1, character = 0 } }, newText = '' },
}, 'utf-16'), 'Removing a line-comment boundary must be rejected')
assert(not formatting.valid_edits({ 'int count;' }, {
  { range = { start = { line = 0, character = 3 }, ['end'] = { line = 0, character = 4 } }, newText = '' },
}, 'utf-16'), 'Merging identifiers must be rejected')
local unicode = { 'class Main { String text = "中文🙂";int count=1; }' }
local offset = vim.str_utfindex(unicode[1], 'utf-16', assert(unicode[1]:find('int count', 1, true)) - 1)
assert(
  formatting.valid_edits(unicode, {
    { range = { start = { line = 0, character = offset }, ['end'] = { line = 0, character = offset } }, newText = ' ' },
  }, 'utf-16'),
  'UTF-16 offsets after CJK/emoji must be handled correctly'
)

local function fake_client(auto_response)
  local requests, cancellations = {}, {}
  local client = {
    name = 'java-test',
    offset_encoding = 'utf-16',
    is_stopped = function() return false end,
    request = function(_, method, params, handler, target)
      requests[#requests + 1] = { method = method, params = params, handler = handler, buf = target }
      local id = #requests
      if auto_response then vim.schedule(function() handler(nil, auto_response(id), { bufnr = target, params = params, client_id = 1 }) end) end
      return true, id
    end,
    cancel_request = function(_, id)
      cancellations[#cancellations + 1] = id
      return true
    end,
  }
  formatting.attach(client)
  formatting.attach(client)
  local function respond(id, edits)
    local request = requests[id]
    request.handler(nil, edits, { bufnr = request.buf, params = request.params, client_id = 1 })
  end
  return client, requests, cancellations, respond
end
local function params() return { textDocument = { uri = vim.uri_from_bufnr(buf) } } end
local good, bad = replacement(formatted), replacement(malformed)
reset()
local client, requests, _, respond = fake_client()
local result
local unchanged_edits = vim.deepcopy(good)
client:request('textDocument/formatting', params(), function(err, edits)
  assert(not err)
  result = edits
end, buf)
respond(1, good)
assert(result == good and vim.deep_equal(good, unchanged_edits), 'Safe formatting must pass through without mutating the response')

for _, method in ipairs { 'textDocument/formatting', 'textDocument/rangeFormatting', 'textDocument/onTypeFormatting' } do
  reset()
  client, requests, _, respond = fake_client()
  result = nil
  client:request(method, params(), function(err, edits)
    assert(not err)
    result = edits
    vim.lsp.util.apply_text_edits(edits, buf, client.offset_encoding)
  end, buf)
  respond(1, bad)
  assert(result == nil and vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), source), 'Unsafe edits must not reach the buffer')
  assert(vim.wait(500, function() return #requests == 2 end))
  respond(2, vim.deepcopy(good))
  assert(result and vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), formatted), 'Retried formatting must still format the source')
end

reset()
client, requests, _, respond = fake_client()
result = nil
client:request('textDocument/formatting', params(), function(err, edits)
  assert(not err)
  result = edits
end, buf)
vim.api.nvim_buf_set_lines(buf, 1, 2, false, { '  String text = "new user edit";' })
respond(1, good)
assert(result and #result == 0, 'Responses for older buffer content must be discarded')

reset()
client, requests, _, respond = fake_client()
local mismatch
client:request('textDocument/formatting', { textDocument = { uri = 'file:///Other.java' } }, function(err) mismatch = err end, buf)
respond(1, good)
assert(mismatch and mismatch.code == -32801, 'Edits requested for another document must never reach this buffer')

reset()
local cancellations
client, requests, cancellations, respond = fake_client()
local called = false
local _, id = client:request('textDocument/formatting', params(), function() called = true end, buf)
respond(1, bad)
assert(vim.wait(500, function() return #requests == 2 end))
client:cancel_request(id)
respond(2, good)
assert(not called and vim.tbl_contains(cancellations, 2), 'Cancellation must also cancel a pending retry')

reset()
client, requests, _, respond = fake_client()
local failure
client:request('textDocument/formatting', params(), function(err, edits)
  failure = err
  assert(edits == nil)
end, buf)
for index = 1, 3 do
  assert(vim.wait(500, function() return #requests >= index end))
  respond(index, bad)
end
assert(failure and failure.code == -32801 and #requests == 3, 'Persistently unsafe results must fail without unbounded retries')
assert(vim.deep_equal(vim.api.nvim_buf_get_lines(buf, 0, -1, false), source))

client, requests, _, respond = fake_client()
result = nil
client:request('textDocument/rename', params(), function(_, edits) result = edits end, buf)
respond(1, bad)
assert(result == bad, 'Intentional code changes such as rename must not be filtered')

-- Exercise actual Conform BufWritePre and runner saves with a delayed LSP
-- response, rather than only testing the response filter in isolation.
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/conform.nvim')
require('conform.log').get_logfile = function() return vim.fn.has 'win32' == 1 and 'NUL' or '/dev/null' end
package.loaded['custom.toolchains'] = { enabled = function(name) return name == 'java' end }
local conform = require 'conform'
conform.setup(require 'custom.formatting')
local actual_get_clients = vim.lsp.get_clients
local file = vim.api.nvim_buf_get_name(buf)
local runner
vim.pack.add = function() end
package.loaded.code_runner = { setup = function(options) runner = options end }
package.loaded.toggleterm = { setup = function() end }
package.loaded['which-key'] = { add = function() end }
require('custom.plugins.runner').setup()
local ok, err = xpcall(function()
  for _, save in ipairs { function() vim.cmd.write() end, runner.before_run_filetype } do
    reset()
    client, requests, _, respond = fake_client(function(id) return vim.deepcopy(id == 1 and bad or good) end)
    client.request_sync = require('vim.lsp.client').request_sync
    vim.lsp.get_clients = function() return { client } end
    save()
    assert(#requests >= 2, 'The corrupt formatting result must be retried during saving')
    assert(vim.deep_equal(vim.fn.readfile(file), formatted), 'Saved source must be safely formatted, including before running')
  end
end, debug.traceback)
vim.lsp.get_clients = actual_get_clients
vim.fn.delete(file)
if not ok then error(err) end
print 'Java formatting safety tests passed'
