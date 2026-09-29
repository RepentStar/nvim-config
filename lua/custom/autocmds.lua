-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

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

-- Inline code is CommonMark syntax, but Pangu's full-width punctuation rules
-- rewrite the brackets inside it: `[中文]` would become 【中文】.  Hide every
-- inline code span behind control characters Pangu never matches, then put the
-- original bytes back, so code survives the round trip unchanged.
local placeholder_begin, placeholder_end = '\1', '\2'

local function inline_code_spans(line)
  local spans, cursor = {}, 1

  while cursor <= #line do
    local open_first, open_last = line:find('`+', cursor)
    if not open_first then break end

    local ticks, close_last, search = open_last - open_first + 1, nil, open_last + 1
    while not close_last do
      local found_first, found_last = line:find('`+', search)
      if not found_first then break end
      if found_last - found_first + 1 == ticks then close_last = found_last end
      search = found_last + 1
    end

    -- A run of backticks without a matching closing run is literal text.
    if close_last then
      spans[#spans + 1] = { open_first, close_last }
      cursor = close_last + 1
    else
      cursor = open_last + 1
    end
  end

  return spans
end

local function hide_inline_code(line, hidden)
  local spans = inline_code_spans(line)
  if #spans == 0 then return line, false end

  local parts, cursor = {}, 1
  for _, span in ipairs(spans) do
    hidden[#hidden + 1] = line:sub(span[1], span[2])
    parts[#parts + 1] = line:sub(cursor, span[1] - 1)
    parts[#parts + 1] = placeholder_begin .. #hidden .. placeholder_end
    cursor = span[2] + 1
  end
  parts[#parts + 1] = line:sub(cursor)
  return table.concat(parts), true
end

local function show_inline_code(line, hidden)
  return (
    line:gsub(placeholder_begin .. '(%d+)' .. placeholder_end, function(index)
      local span = hidden[tonumber(index)]
      assert(span, 'Pangu lost a hidden inline code span')
      return span
    end)
  )
end

local function placeholders_available(lines)
  for _, line in ipairs(lines) do
    if line:find '[\1\2]' then return false end
  end
  return true
end

local function pangu_prose()
  local view = vim.fn.winsaveview()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local prose_start = 1
  local marker, fence_length
  -- A file already carrying these control characters keeps the previous
  -- behavior rather than risking a false match during restore.
  local can_hide = placeholders_available(lines)

  local function format_range(first, last)
    if first > last then return end

    local hidden = {}
    if can_hide then
      local range = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
      local changed = false
      for index, line in ipairs(range) do
        local replaced, hit = hide_inline_code(line, hidden)
        if hit then
          range[index], changed = replaced, true
        end
      end
      if changed then vim.api.nvim_buf_set_lines(0, first - 1, last, false, range) end
    end

    vim.cmd(('%d,%dcall PanGuSpacingCore("RANGE")'):format(first, last))

    if next(hidden) then
      -- Pangu rewrites text within lines only, so the range keeps its size.
      local range = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
      for index, line in ipairs(range) do
        if line:find(placeholder_begin, 1, true) then range[index] = show_inline_code(line, hidden) end
      end
      vim.api.nvim_buf_set_lines(0, first - 1, last, false, range)
    end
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
    if vim.bo.buftype ~= '' or vim.bo.binary or not vim.bo.modifiable then return end
    if vim.fn.exists '*PanGuSpacingCore' ~= 1 then return end
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local view = vim.fn.winsaveview()
    local ok, err = pcall(pangu_prose)
    if not ok then
      -- Never leave hidden inline-code placeholders in a user's file when
      -- Pangu fails midway through formatting.
      vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
      vim.fn.winrestview(view)
      error(err)
    end
  end,
})
