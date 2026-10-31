-- 可切换的十六进制编辑模式。使用 xxd 转换显示内容，并在保存时临时还原为二进制。

local M = {}
local states = {}
local text_options = { 'binary', 'fileencoding', 'fileformat', 'bomb', 'endofline', 'fixendofline' }

local function current_state() return states[vim.api.nvim_get_current_buf()] end

local function buffer_contents(buf)
  local contents = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
  if vim.bo[buf].endofline then contents = contents .. '\n' end
  return contents
end

local function replace_buffer(buf, contents)
  local has_eol = contents:sub(-1) == '\n'
  if has_eol then contents = contents:sub(1, -2) end

  local lines = vim.split(contents, '\n', { plain = true })
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].endofline = has_eol
end

-- Text and hex are different representations: undo must not cross that boundary.
local function replace_without_undo(buf, contents)
  local levels = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1
  local ok, err = pcall(replace_buffer, buf, contents)
  vim.bo[buf].undolevels = levels
  if not ok then error(err) end
end

-- xxd -r silently skips malformed input. Validate the displayed -g 1 layout
-- before decoding so an ordinary text/invalid buffer cannot truncate a file.
local function decode_buffer(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if #lines == 1 and lines[1] == '' then return '' end
  local bytes = {}
  for row, line in ipairs(lines) do
    local offset, body = line:match '^(%x+): (.*)$'
    local function invalid() error(('第 %d 行不是有效、连续的 xxd -g 1 内容，已取消写入'):format(row)) end
    if not offset or #offset < 8 or tonumber(offset, 16) ~= #bytes then invalid() end
    if #body > 47 and body:sub(48, 49) ~= '  ' then invalid() end
    local field, count = body:sub(1, 47), 0
    for byte in field:gmatch '%S+' do
      if not byte:match '^%x%x$' then invalid() end
      bytes[#bytes + 1], count = string.char(tonumber(byte, 16)), count + 1
    end
    if count == 0 or count > 16 or row < #lines and count ~= 16 then invalid() end
  end
  return table.concat(bytes)
end

-- 不使用 :%!：它会经由用户配置的 shell 启动 PowerShell，可能加载 profile、
-- 输出终端控制码，甚至等待交互输入。直接执行 xxd 可避免这些副作用。
local function filter(contents, args)
  local command = vim.list_extend({ 'xxd' }, args)
  local result = vim.system(command, { stdin = contents, text = false }):wait()

  if result.code ~= 0 then
    local message = result.stderr ~= '' and result.stderr or ('退出码 %d'):format(result.code)
    error(('命令执行失败（%s）：%s'):format(table.concat(command, ' '), vim.trim(message)))
  end

  return result.stdout
end

-- Let Neovim handle encoding/BOM/newline conversion in an isolated buffer.
-- Never serialize the hex view with the original file's text encoding.
local function with_scratch_file(callback)
  local path = vim.fn.tempname()
  local scratch = vim.api.nvim_create_buf(false, true)
  local ok, result = xpcall(function()
    return vim.api.nvim_buf_call(scratch, function()
      vim.bo.buftype = ''
      vim.bo.swapfile = false
      vim.bo.undofile = false
      return callback(path)
    end)
  end, debug.traceback)
  if vim.api.nvim_buf_is_valid(scratch) then vim.api.nvim_buf_delete(scratch, { force = true }) end
  vim.fn.delete(path)
  if not ok then error(result) end
  return result
end

local function read_bytes(path)
  local file = assert(io.open(path, 'rb'))
  local contents = file:read '*a'
  file:close()
  return assert(contents)
end

local function original_bytes(buf, state)
  local path = vim.api.nvim_buf_get_name(buf)
  if not state.modified and vim.fn.filereadable(path) == 1 then return read_bytes(path) end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  return with_scratch_file(function(temp)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    for _, option in ipairs(text_options) do
      vim.bo[option] = state[option]
    end
    vim.cmd.write { args = { temp }, mods = { noautocmd = true, silent = true, keepalt = true } }
    return read_bytes(temp)
  end)
end

local function restore_options(state)
  local buf = state.buf
  if not vim.api.nvim_buf_is_valid(buf) then return end
  for _, option in ipairs(text_options) do
    vim.bo[buf][option] = state[option]
  end
  vim.bo[buf].filetype = state.filetype
end

function M.enable()
  local buf = vim.api.nvim_get_current_buf()
  if states[buf] then
    vim.notify('当前缓冲区已经处于十六进制模式', vim.log.levels.INFO)
    return
  end
  if vim.fn.executable 'xxd' ~= 1 then
    vim.notify('无法进入十六进制模式：未找到 xxd 可执行文件', vim.log.levels.ERROR)
    return
  end
  if vim.bo[buf].buftype ~= '' or not vim.bo[buf].modifiable then
    vim.notify('十六进制模式只支持可编辑的普通文件缓冲区', vim.log.levels.WARN)
    return
  end

  local state = {
    buf = buf,
    filetype = vim.bo[buf].filetype,
    modified = vim.bo[buf].modified,
    undofile = vim.bo[buf].undofile,
  }
  for _, option in ipairs(text_options) do
    state[option] = vim.bo[buf][option]
  end

  local ok, err = pcall(function() replace_without_undo(buf, filter(original_bytes(buf, state), { '-g', '1' })) end)
  if not ok then
    restore_options(state)
    vim.notify('进入十六进制模式失败：' .. tostring(err), vim.log.levels.ERROR)
    return
  end

  states[buf] = state
  vim.bo[buf].undofile = false
  vim.bo[buf].binary = true
  vim.bo[buf].fileencoding = ''
  vim.bo[buf].fileformat = 'unix'
  vim.bo[buf].bomb = false
  vim.bo[buf].fixendofline = false
  vim.bo[buf].filetype = 'xxd'
  vim.bo[buf].modified = state.modified

  state.write_autocmd = vim.api.nvim_create_autocmd('BufWriteCmd', {
    buffer = buf,
    desc = 'Write the binary contents represented by the xxd buffer',
    callback = function(event) M.write(event.match) end,
  })
  state.cleanup_autocmd = vim.api.nvim_create_autocmd('BufWipeout', {
    buffer = buf,
    once = true,
    callback = function() states[buf] = nil end,
  })

  vim.notify('已进入十六进制模式；再次执行 :HexToggle 可退出', vim.log.levels.INFO)
end

function M.disable(opts)
  opts = opts or {}
  local buf = vim.api.nvim_get_current_buf()
  local state = states[buf]
  if not state then
    if not opts.quiet then vim.notify('当前缓冲区不在十六进制模式', vim.log.levels.INFO) end
    return
  end

  local was_modified = vim.bo[buf].modified
  local ok, err = pcall(function()
    local raw = decode_buffer(buf)
    local decoded = with_scratch_file(function(temp)
      local file = assert(io.open(temp, 'wb'))
      assert(file:write(raw))
      file:close()
      for _, option in ipairs(text_options) do
        vim.bo[option] = state[option]
      end
      local encoding = state.fileencoding ~= '' and state.fileencoding or vim.o.encoding
      vim.cmd('silent noautocmd keepalt edit ++enc=' .. encoding .. ' ' .. vim.fn.fnameescape(temp))
      local result = { lines = vim.api.nvim_buf_get_lines(0, 0, -1, false) }
      for _, option in ipairs(text_options) do
        result[option] = vim.bo[option]
      end
      return result
    end)
    replace_without_undo(buf, table.concat(decoded.lines, '\n') .. (decoded.endofline and '\n' or ''))
    for _, option in ipairs(text_options) do
      state[option] = decoded[option]
    end
  end)
  if not ok then
    vim.notify('退出十六进制模式失败，请检查十六进制内容：' .. tostring(err), vim.log.levels.ERROR)
    return
  end

  if state.write_autocmd then pcall(vim.api.nvim_del_autocmd, state.write_autocmd) end
  if state.cleanup_autocmd then pcall(vim.api.nvim_del_autocmd, state.cleanup_autocmd) end
  states[buf] = nil
  restore_options(state)
  vim.bo[buf].undofile = state.undofile
  vim.bo[buf].modified = was_modified
  if not opts.quiet then vim.notify('已退出十六进制模式', vim.log.levels.INFO) end
end

function M.write(target)
  local buf = vim.api.nvim_get_current_buf()
  local state = states[buf]
  if not state then return end

  local view = vim.fn.winsaveview()
  local force = vim.v.cmdbang == 1
  local hex_contents = buffer_contents(buf)
  local raw = decode_buffer(buf)
  -- Preserve hex edits across the temporary binary representation used by :write.
  local undo = vim.fn.tempname()
  if #vim.fn.undotree().entries > 0 then vim.cmd.wundo { args = { undo }, mods = { silent = true } } end
  local ok, err = pcall(function()
    replace_without_undo(buf, raw)
    vim.cmd.write { args = target and { target } or {}, bang = force, mods = { noautocmd = true } }
  end)

  local encoded, encode_err = pcall(replace_without_undo, buf, hex_contents)
  local undo_ok, undo_err = true, nil
  if encoded and vim.fn.filereadable(undo) == 1 then
    undo_ok, undo_err = pcall(vim.cmd.rundo, { args = { undo }, mods = { silent = true } })
  end
  vim.fn.delete(undo)
  vim.bo[buf].filetype = 'xxd'
  vim.fn.winrestview(view)

  if not encoded then
    vim.notify('文件可能已保存，但恢复十六进制视图失败：' .. tostring(encode_err), vim.log.levels.ERROR)
    return
  end
  if not ok then
    vim.bo[buf].modified = true
    error('保存十六进制文件失败：' .. tostring(err))
  end

  vim.bo[buf].modified = false
  if not undo_ok then vim.notify('文件已保存，但恢复十六进制撤销历史失败：' .. tostring(undo_err), vim.log.levels.ERROR) end
end

function M.toggle()
  if current_state() then
    M.disable()
  else
    M.enable()
  end
end

vim.api.nvim_create_user_command('HexToggle', M.toggle, { desc = '切换当前缓冲区的十六进制编辑模式' })
vim.api.nvim_create_user_command('HexOn', M.enable, { desc = '进入十六进制编辑模式' })
vim.api.nvim_create_user_command('HexOff', M.disable, { desc = '退出十六进制编辑模式' })

vim.keymap.set('n', '<leader>tx', M.toggle, { desc = '[T]oggle He[x] mode' })

return M
