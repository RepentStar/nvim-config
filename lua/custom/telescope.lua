-- Telescope helpers shared by grep pickers.

local M = {}

local function normalize(path)
  if not path or path == '' then return end

  local normalized = vim.fs.normalize(vim.fn.fnamemodify(path, ':p'))
  if vim.fn.has 'win32' == 1 then normalized = normalized:lower() end
  return normalized
end

---Keep a grep selection visible after file-view autocommands have run.
---@return function
function M.grep_attach_mappings()
  return function(prompt_bufnr, map)
    local actions = require 'telescope.actions'
    local action_state = require 'telescope.actions.state'

    local function select_result()
      local entry = action_state.get_selected_entry()
      local filename = entry and (entry.path or entry.filename)
      local row = entry and (entry.row or entry.lnum)
      local col = entry and entry.col

      actions.select_default(prompt_bufnr)

      -- Telescope moves the cursor synchronously.  Re-apply the grep location on
      -- the next event-loop turn so view-restoring autocommands cannot win, and
      -- reveal matches that are inside a restored fold.
      if not filename or not row then return end
      vim.schedule(function()
        if normalize(vim.api.nvim_buf_get_name(0)) ~= normalize(filename) then return end

        local line_count = vim.api.nvim_buf_line_count(0)
        if row < 1 or row > line_count then return end

        local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ''
        local byte_col = math.min(math.max((col or 1) - 1, 0), #line)
        vim.api.nvim_win_set_cursor(0, { row, byte_col })
        vim.cmd 'normal! zvzz'
      end)
    end

    map('i', '<CR>', select_result)
    map('n', '<CR>', select_result)
    return true
  end
end

return M
