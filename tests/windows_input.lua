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
local parents = { 'nvim.exe', 'cmd.exe', 'qodercli-1.2.0.exe' }
local first = vim.uv.os_getppid()
api.nvim_get_proc = function(pid) return { name = parents[pid - first + 1], ppid = pid + 1 } end
local ui = { stdin_tty = true, stdout_tty = true }
local original_v = vim.v
vim.v = { vim_did_enter = 0, termresponse = '' }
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
parents[3] = 'pwsh.exe'
setup(draft)
parents[3] = 'qodercli-1.2.1.exe'
setup(draft)
assert(writes == 0, 'only the affected Qoder build should receive a synthetic Enter')
parents[3] = 'qodercli-1.2.0.exe'
ui.stdin_tty = false
setup(draft)
assert(writes == 0, 'a matching file alone must never trigger console input')
ui.stdin_tty = true
vim.v.termresponse = '\027[0n'
setup(draft)
assert(writes == 0, 'a responsive terminal must not receive an extra Enter')
vim.v.termresponse = ''
setup(draft)
assert(writes == 1 and closes == 1, 'complete the pending Qoder read and close the console handle')
vim.v = original_v
setup(draft)

local sent = {}
api.nvim_ui_send = function(data) table.insert(sent, data) end
for _, event in ipairs { 'UIEnter', 'VimLeavePre' } do
  api.nvim_exec_autocmds(event, { group = 'custom-config' })
end
assert(vim.deep_equal(sent, { '\027[?9001l', '\027[?9001l' }))
assert(writes == 1 and closes == 1, 'only the original Qoder startup should complete a line read')
print 'Windows terminal input tests passed'
