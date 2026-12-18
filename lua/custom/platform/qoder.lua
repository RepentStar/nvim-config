local M = {}

local function launched_by_qoder()
  -- The embedded editor runs under the TUI, which Qoder starts via cmd.exe.
  -- Pin this workaround to the affected build: a fixed parent would leave
  -- the synthetic Enter for the editor to consume.
  local pid = vim.uv.os_getppid()
  for _, name in ipairs { 'nvim.exe', 'cmd.exe', 'qodercli-1.2.0.exe' } do
    local proc = vim.api.nvim_get_proc(pid)
    if not proc or proc.name:lower() ~= name then return false end
    pid = proc.ppid
  end
  return true
end

local function complete_line_read()
  -- Qoder 1.2.0 turns off raw mode before spawnSync, leaving a line read
  -- waiting on the shared console. Complete it once, as libuv does in
  -- uv__cancel_read_console. The embedded editor's own stdin is an RPC pipe.
  local ok, ffi = pcall(require, 'ffi')
  if not ok then return false end
  ffi.cdef [[
    void *CreateFileA(const char *, unsigned long, unsigned long, void *, unsigned long, unsigned long, void *);
    int WriteConsoleInputW(void *, const void *, unsigned long, unsigned long *);
    int CloseHandle(void *);
  ]]
  local kernel = ffi.load 'kernel32'
  -- INPUT_RECORD with a KEY_EVENT_RECORD in its union.
  local enter = ffi.new [[
    struct {
      unsigned short event_type;
      int key_down;
      unsigned short repeat_count, virtual_key, scan_code, unicode_char;
      unsigned long control_state;
    }[1]
  ]]
  enter[0].event_type = 1 -- KEY_EVENT
  enter[0].key_down = 1
  enter[0].repeat_count = 1
  enter[0].virtual_key = 0x0D -- VK_RETURN
  enter[0].scan_code = 0x1C
  enter[0].unicode_char = 13
  local written = ffi.new 'unsigned long[1]'
  -- GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, OPEN_EXISTING
  local input = kernel.CreateFileA('CONIN$', 0x40000000, 3, nil, 3, 0, nil)
  if input == ffi.cast('void *', -1) then return false end
  local success = kernel.WriteConsoleInputW(input, enter, 1, written)
  kernel.CloseHandle(input)
  return success ~= 0 and written[0] == 1
end

function M.release_input()
  -- A reply to Nvim's startup terminal query means input already reaches
  -- the TUI. In that case an extra Enter could move the cursor.
  if vim.v.termresponse ~= '' then return end
  local ui = vim.api.nvim_list_uis()[1]
  if not ui or not ui.stdin_tty or not ui.stdout_tty or not launched_by_qoder() then return end
  if not complete_line_read() then vim.notify('Press Enter once to release Qoder console input', vim.log.levels.WARN) end
end

return M
