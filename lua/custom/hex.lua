-- 可切换的十六进制编辑模式。使用 xxd 转换显示内容，并在保存时临时还原为二进制。

local M = {}
local states = {}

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

-- 不使用 :%!：它会经由用户配置的 shell 启动 PowerShell，可能加载 profile、
-- 输出终端控制码，甚至等待交互输入。直接执行 xxd 可避免这些副作用。
local function run_filter(args)
  local buf = vim.api.nvim_get_current_buf()
  local command = vim.list_extend({ 'xxd' }, args)
  local result = vim.system(command, { stdin = buffer_contents(buf), text = false }):wait()

  if result.code ~= 0 then
    local message = result.stderr ~= '' and result.stderr or ('退出码 %d'):format(result.code)
    error(('命令执行失败（%s）：%s'):format(table.concat(command, ' '), vim.trim(message)))
  end

  replace_buffer(buf, result.stdout)
end

local function restore_options(state)
  local buf = state.buf
  if not vim.api.nvim_buf_is_valid(buf) then return end
  vim.bo[buf].binary = state.binary
  vim.bo[buf].filetype = state.filetype
  vim.bo[buf].endofline = state.endofline
  vim.bo[buf].fixendofline = state.fixeol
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
    binary = vim.bo[buf].binary,
    filetype = vim.bo[buf].filetype,
    endofline = vim.bo[buf].endofline,
    fixeol = vim.bo[buf].fixendofline,
    modified = vim.bo[buf].modified,
  }

  vim.bo[buf].binary = true
  local ok, err = pcall(run_filter, { '-g', '1' })
  if not ok then
    restore_options(state)
    vim.notify('进入十六进制模式失败：' .. tostring(err), vim.log.levels.ERROR)
    return
  end

  states[buf] = state
  vim.bo[buf].filetype = 'xxd'
  vim.bo[buf].modified = state.modified

  state.write_autocmd = vim.api.nvim_create_autocmd('BufWriteCmd', {
    buffer = buf,
    desc = 'Write the binary contents represented by the xxd buffer',
    callback = function(event) M.write(event.match) end,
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
  local ok, err = pcall(run_filter, { '-r' })
  if not ok then
    vim.notify('退出十六进制模式失败，请检查十六进制内容：' .. tostring(err), vim.log.levels.ERROR)
    return
  end

  if state.write_autocmd then pcall(vim.api.nvim_del_autocmd, state.write_autocmd) end
  states[buf] = nil
  restore_options(state)
  vim.bo[buf].modified = was_modified
  if not opts.quiet then vim.notify('已退出十六进制模式', vim.log.levels.INFO) end
end

function M.write(target)
  local buf = vim.api.nvim_get_current_buf()
  local state = states[buf]
  if not state then return end

  local view = vim.fn.winsaveview()
  local force = vim.v.cmdbang == 1
  local ok, err = pcall(function()
    run_filter { '-r' }
    vim.cmd.write { args = target and { target } or {}, bang = force, mods = { noautocmd = true } }
  end)

  local encoded, encode_err = pcall(run_filter, { '-g', '1' })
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
