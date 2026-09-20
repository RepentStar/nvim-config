-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

-- :q closes a window; <leader>bd explicitly deletes a buffer.

-- Remember where regular files were being read without involving a session
-- plugin.  ShaDa supplies the last cursor mark, while views also preserve the
-- window's scroll position and manual folds on subsequent visits.
vim.opt.viewoptions = { 'folds', 'cursor' }

local function is_regular_file(buf) return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == '' and vim.api.nvim_buf_get_name(buf) ~= '' end

vim.api.nvim_create_autocmd('BufReadPost', {
  group = group,
  desc = 'Restore the last cursor position from ShaDa',
  callback = function(args)
    if not is_regular_file(args.buf) or vim.api.nvim_get_current_buf() ~= args.buf then return end

    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local line_count = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= line_count then pcall(vim.api.nvim_win_set_cursor, 0, mark) end
  end,
})

vim.api.nvim_create_autocmd('BufWinLeave', {
  group = group,
  desc = 'Save file cursor, scroll and fold view',
  callback = function(args)
    if is_regular_file(args.buf) then pcall(vim.cmd.mkview, { mods = { silent = true } }) end
  end,
})

vim.api.nvim_create_autocmd('BufWinEnter', {
  group = group,
  desc = 'Restore file cursor, scroll and fold view',
  callback = function(args)
    if is_regular_file(args.buf) then pcall(vim.cmd.loadview, { mods = { silent = true } }) end
  end,
})

local function fence_at(line)
  local indent, fence, rest = line:match '^( *)([`~]+)(.*)$'
  if not indent or #indent > 3 or #fence < 3 then return end

  local marker = fence:sub(1, 1)
  if fence ~= marker:rep(#fence) then return end
  return marker, #fence, rest
end

local function pangu_prose()
  local view = vim.fn.winsaveview()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local prose_start = 1
  local marker, fence_length

  local function format_range(first, last)
    if first <= last then vim.cmd(('%d,%dcall PanGuSpacingCore("RANGE")'):format(first, last)) end
  end

  for row, line in ipairs(lines) do
    local found_marker, found_length, rest = fence_at(line)
    if not marker then
      -- Backtick fences cannot contain a backtick in their info string.
      if found_marker and (found_marker ~= '`' or not rest:find('`', 1, true)) then
        format_range(prose_start, row - 1)
        marker, fence_length = found_marker, found_length
      end
    elseif found_marker == marker and found_length >= fence_length and rest:match '^%s*$' then
      marker, fence_length = nil, nil
      prose_start = row + 1
    end
  end

  if not marker then format_range(prose_start, #lines) end
  vim.fn.winrestview(view)
end

-- Apply Pangu spacing only to prose, leaving fenced code blocks byte-for-byte intact.
vim.api.nvim_create_autocmd('BufWritePre', {
  group = group,
  desc = 'Normalize CJK and Latin spacing in prose files',
  pattern = { '*.md', '*.markdown', '*.txt', '*.text', '*.wiki' },
  callback = function()
    if vim.fn.exists '*PanGuSpacingCore' == 1 then pangu_prose() end
  end,
})
