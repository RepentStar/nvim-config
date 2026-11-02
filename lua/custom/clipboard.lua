local M = {}

function M.setup()
  if not (vim.env.SSH_TTY and vim.env.SSH_TTY ~= '') or vim.g.clipboard ~= nil then return end

  local copy_osc52 = require('vim.ui.clipboard.osc52').copy '+'
  local cached = { {}, 'v' }
  local function copy(lines, regtype)
    cached = { vim.deepcopy(lines), regtype }
    copy_osc52(lines, regtype)
  end
  local function paste() return vim.deepcopy(cached) end

  -- Windows Terminal can receive OSC 52 copies, but may not answer clipboard
  -- queries. Use the last copied text for p; terminal paste imports new text.
  vim.g.clipboard = {
    name = 'SSH OSC 52',
    copy = { ['+'] = copy, ['*'] = copy },
    paste = { ['+'] = paste, ['*'] = paste },
    cache_enabled = 0,
  }
end

return M
