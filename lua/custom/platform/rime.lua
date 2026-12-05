-- Keep Rime/Weasel in ASCII mode outside Insert mode without changing the
-- user's chosen input mode when entering Insert mode again.
local M = {}

local defaults = {
  enabled = true,
  weasel_server_path = nil,
}

local state = {
  enabled = false,
  weasel_server_path = nil,
  reason = 'not configured',
}

local notified_missing = false

local function version_from_path(path)
  local version = path:match '[Ww]easel%-([^/\\]+)/[Ww]easel[Ss]erver%.exe$' or path:match '[Ww]easel%-([^/\\]+)\\[Ww]easel[Ss]erver%.exe$'
  local parts = {}
  for number in (version or ''):gmatch '%d+' do
    parts[#parts + 1] = tonumber(number)
  end
  return parts
end

local function version_is_newer(left, right)
  local left_version = version_from_path(left)
  local right_version = version_from_path(right)
  local length = math.max(#left_version, #right_version)

  for index = 1, length do
    local left_part = left_version[index] or 0
    local right_part = right_version[index] or 0
    if left_part ~= right_part then return left_part > right_part end
  end

  return left > right
end

local function find_weasel_server(override)
  if override and override ~= '' then
    local path = vim.fs.normalize(vim.fn.expand(override))
    return (vim.uv.fs_stat(path) and path) or nil
  end

  local matches = vim.fn.glob('C:/Program Files/Rime/weasel-*/WeaselServer.exe', false, true)
  table.sort(matches, version_is_newer)
  return matches[1]
end

local function switch_mode(argument)
  if not state.enabled or not state.weasel_server_path then return end

  vim.system({ state.weasel_server_path, argument }, { detach = true })
end

function M.status() return vim.deepcopy(state) end

function M.setup(opts)
  opts = vim.tbl_deep_extend('force', defaults, opts or {})

  local group = vim.api.nvim_create_augroup('RimeImeAutoSwitch', { clear = true })
  state.enabled = false
  state.weasel_server_path = nil

  if not opts.enabled then
    state.reason = 'disabled by configuration'
    return
  end

  if vim.fn.has 'win32' ~= 1 then
    state.reason = 'not running on Windows'
    return
  end

  local path = find_weasel_server(opts.weasel_server_path)
  if not path then
    state.reason = opts.weasel_server_path and 'configured executable was not found' or 'WeaselServer.exe was not found'
    if not notified_missing then
      notified_missing = true
      vim.schedule(function() vim.notify('Rime IME auto-switch: ' .. state.reason, vim.log.levels.WARN) end)
    end
    return
  end

  state.enabled = true
  state.weasel_server_path = path
  state.reason = 'ready'

  vim.api.nvim_create_autocmd('InsertLeave', {
    group = group,
    desc = 'Switch Weasel to ASCII mode',
    callback = function() switch_mode '/ascii' end,
  })

  vim.api.nvim_create_autocmd({ 'VimEnter', 'FocusGained' }, {
    group = group,
    desc = 'Keep Weasel in ASCII mode when returning to Normal mode',
    callback = function()
      if vim.api.nvim_get_mode().mode == 'n' then switch_mode '/ascii' end
    end,
  })
end

M.setup()

return M
