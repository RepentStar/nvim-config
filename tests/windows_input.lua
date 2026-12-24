-- nvim --headless -u NONE -i NONE -n -l tests/windows_input.lua
if vim.fn.has 'win32' ~= 1 then return end
vim.opt.rtp:prepend(vim.fn.getcwd())

-- Exercise the real INPUT_RECORD layout without writing to the test console.
local ffi = require 'ffi'
local writes, closes = 0, 0
ffi.load = function(name)
  assert(name == 'kernel32')
  return {
    CreateFileA = function(path)
      assert(path == 'CONIN$')
      return 42
    end,
    WriteConsoleInputW = function(handle, records, count, written)
      assert(handle == 42 and count == 1 and ffi.sizeof(records) == 20)
      local key = records[0]
      assert(key.event_type == 1 and key.key_down == 1 and key.repeat_count == 1)
      assert(key.virtual_key == 13 and key.unicode_char == 13)
      writes = writes + 1
      written[0] = 1
      return 1
    end,
    CloseHandle = function(handle)
      assert(handle == 42)
      closes = closes + 1
    end,
  }
end

local api = vim.api
local parents = { 'nvim.exe', 'cmd.exe', 'qodercli-1.2.3.exe' }
local first = vim.uv.os_getppid()
api.nvim_get_proc = function(pid)
  local name = parents[pid - first + 1]
  if name then return { name = name, ppid = pid + 1 } end
end
local ui = { stdin_tty = true, stdout_tty = true }
local original_v = vim.v
local startup_v = { vim_did_enter = 0, termresponse = '' }
vim.v = startup_v
vim.env.WT_SESSION = 'test'
api.nvim_ui_send = nil
local function setup(file)
  vim.fn.argc = function() return 1 end
  vim.fn.argv = function() return file end
  package.loaded['custom.autocmds'] = nil
  require 'custom.autocmds'
end

local draft = [[C:\Temp\qoder-cli-edit-abc123\buffer.md]]
setup [[C:\Temp\buffer.md]]
assert(not package.loaded['custom.platform.qoder'], 'ordinary files should skip the workaround')
setup(draft)
assert(writes == 0, 'headless Nvim must leave the console alone')
api.nvim_list_uis = function() return { ui } end
for _, name in ipairs { 'pwsh.exe', 'qodercli.exe', 'qodercli-1.2.6.exe', 'qodercli-1.2.30.exe', 'other-qodercli-1.2.3.exe' } do
  parents[3] = name
  setup(draft)
  assert(writes == 0, 'unexpected console input for ' .. name)
end
parents[3] = nil
setup(draft)
assert(writes == 0, 'a missing parent process should skip the workaround')
parents[3] = 'qodercli-1.2.3.exe'
parents[2] = 'pwsh.exe'
setup(draft)
assert(writes == 0, 'a different launch chain should skip the workaround')
parents[2] = 'cmd.exe'
ui.stdin_tty = false
setup(draft)
assert(writes == 0, 'a matching file alone must never trigger console input')
ui.stdin_tty = true
vim.v.termresponse = '\027[0n'
setup(draft)
assert(writes == 0, 'a responsive terminal must not receive an extra Enter')
vim.v.termresponse = ''
-- Exercise the first typed keys against a multi-line draft, including the
-- case where Qoder lets the injected Enter through to the editor.
api.nvim_buf_set_lines(0, 0, -1, false, { 'first', 'second', 'third' })
local function launch(patch)
  local before = writes
  vim.v = startup_v
  parents[3] = ('qodercli-1.2.%d.exe'):format(patch)
  setup(draft)
  vim.v = original_v
  assert(writes == before + 1 and closes == writes, 'expected one Enter and one handle close for ' .. parents[3])
  api.nvim_win_set_cursor(0, { 1, 0 })
  api.nvim_exec_autocmds('VimEnter', {})
end

launch(0)
api.nvim_feedkeys('\r\r', 'xt', false)
assert(vim.fn.line '.' == 2, 'only the queued startup Enter should be ignored')
launch(1)
api.nvim_feedkeys('j\r', 'xt', false)
assert(vim.fn.line '.' == 3, 'ordinary typing and subsequent Enter must pass through')
launch(2)
vim.wait(100)
api.nvim_feedkeys('\r', 'xt', false)
assert(vim.fn.line '.' == 2, 'a later first Enter must pass through')
launch(3)
vim.cmd 'normal! zv'
api.nvim_feedkeys('\r', 'xt', false)
assert(vim.fn.line '.' == 1, 'internal startup commands should not consume the guard')
launch(4)
api.nvim_feedkeys('j', 'xt', false)
assert(vim.fn.line '.' == 2, 'Qoder 1.2.4 should accept ordinary typing after the console handoff')
launch(5)
api.nvim_feedkeys('j', 'xt', false)
assert(vim.fn.line '.' == 2, 'Qoder 1.2.5 should accept ordinary typing after the console handoff')

local startup_writes = writes
setup(draft)

local sent = {}
api.nvim_ui_send = function(data) table.insert(sent, data) end
for _, event in ipairs { 'UIEnter', 'VimLeavePre' } do
  api.nvim_exec_autocmds(event, { group = 'custom-config' })
end
assert(vim.deep_equal(sent, { '\027[?9001l', '\027[?9001l' }))
assert(writes == startup_writes and closes == writes, 'only the original Qoder startup should complete a line read')
print 'Windows terminal input tests passed'
