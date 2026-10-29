-- Personal autocommands which do not belong to a specific plugin.

local group = vim.api.nvim_create_augroup('custom-config', { clear = true })

-- Remember where regular files were being read without involving a session
-- plugin.  ShaDa supplies the last cursor mark, while views also preserve the
-- window's scroll position and manual folds on subsequent visits.
vim.opt.viewoptions = { 'folds', 'cursor' }

local function is_regular_file(buf) return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == '' and vim.api.nvim_buf_get_name(buf) ~= '' end

local function save_view(win)
  local buf = vim.api.nvim_win_get_buf(win)
  if not is_regular_file(buf) then return end
  vim.api.nvim_win_call(win, function() pcall(vim.cmd.mkview, { mods = { silent = true } }) end)
end

vim.api.nvim_create_autocmd('BufWinLeave', {
  group = group,
  desc = 'Save file cursor, scroll and fold view',
  callback = function(args)
    -- BufWinLeave can refer to a buffer other than the current one, notably
    -- during shutdown. Never write the current file's view for that event.
    local win = vim.api.nvim_get_current_win()
    if vim.api.nvim_win_get_buf(win) ~= args.buf then win = vim.fn.win_findbuf(args.buf)[1] end
    if win then save_view(win) end
  end,
})

local function restore_view(buf)
  if not is_regular_file(buf) or vim.api.nvim_get_current_buf() ~= buf then return end

  -- Load after modelines and filetype setup. A missing or broken view must
  -- not discard ShaDa's position, even if sourcing it already moved us.
  local mark = vim.api.nvim_buf_get_mark(buf, '"')
  local ok = pcall(vim.cmd.loadview, { mods = { silent = true } })
  if not ok and mark[1] > 0 then
    local row = math.min(mark[1], vim.api.nvim_buf_line_count(buf))
    pcall(vim.api.nvim_win_set_cursor, 0, { row, mark[2] })
    vim.cmd 'silent! normal! zv'
  end
end

vim.api.nvim_create_autocmd('BufWinEnter', {
  group = group,
  desc = 'Restore file cursor, scroll and fold view',
  callback = function(args) restore_view(args.buf) end,
})

vim.api.nvim_create_autocmd('VimEnter', {
  group = group,
  once = true,
  desc = 'Restore command-line files loaded before file autocommands',
  callback = function()
    -- Explicit startup commands and sessions own their requested position.
    for _, arg in ipairs(vim.v.argv) do
      if arg:sub(1, 1) == '+' or arg == '-c' or arg == '-S' or arg:match '^%-c.' or arg:match '^%-S.' then return end
    end
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      local cursor = vim.api.nvim_win_get_cursor(win)
      if cursor[1] == 1 and cursor[2] == 0 then
        vim.api.nvim_win_call(win, function() restore_view(vim.api.nvim_win_get_buf(win)) end)
      end
    end
  end,
})

vim.api.nvim_create_autocmd('VimLeavePre', {
  group = group,
  desc = 'Save every visible file view before shutdown',
  callback = function()
    local current = vim.api.nvim_get_current_win()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if win ~= current then save_view(win) end
    end
    -- If a file has several windows, remember the one being used at exit.
    save_view(current)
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
-- Pangu's link repair is incomplete, so protect whole inline links too,
-- including empty destinations, Chinese paths/anchors and nested parentheses.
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

local function hide_protected_spans(line, hidden)
  local spans = inline_code_spans(line)

  local parts, cursor = {}, 1
  for _, span in ipairs(spans) do
    hidden[#hidden + 1] = line:sub(span[1], span[2])
    parts[#parts + 1] = line:sub(cursor, span[1] - 1)
    parts[#parts + 1] = placeholder_begin .. #hidden .. placeholder_end
    cursor = span[2] + 1
  end
  parts[#parts + 1] = line:sub(cursor)
  -- Balanced brackets also cover labels containing nested brackets. Mask code
  -- first so link-like text inside a code span is left alone.
  local replaced, links = table.concat(parts):gsub('%b[]%b()', function(link)
    hidden[#hidden + 1] = link
    return placeholder_begin .. #hidden .. placeholder_end
  end)
  -- Pangu's full-width punctuation rule turns backslashes after CJK into 、.
  local backslashes
  replaced, backslashes = replaced:gsub('\\', function()
    hidden[#hidden + 1] = '\\'
    return placeholder_begin .. #hidden .. placeholder_end
  end)
  return replaced, #spans > 0 or links > 0 or backslashes > 0
end

local function show_protected_spans(line, hidden)
  local function restore(index)
    local span = hidden[tonumber(index)]
    assert(span, 'Pangu lost a hidden Markdown span')
    -- Link labels can contain code spans masked earlier in the same pass.
    return (span:gsub(placeholder_begin .. '(%d+)' .. placeholder_end, restore))
  end
  return (line:gsub(placeholder_begin .. '(%d+)' .. placeholder_end, restore))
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
  -- Avoid false placeholder matches in files containing these characters.
  local can_hide = placeholders_available(lines)
  -- If placeholders cannot safely be used, avoid rewriting backslashes.
  if not can_hide then
    for _, line in ipairs(lines) do
      if line:find('\\', 1, true) then return end
    end
  end

  local function format_range(first, last)
    if first > last then return end

    local hidden = {}
    if can_hide then
      local range = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
      local changed = false
      for index, line in ipairs(range) do
        local replaced, hit = hide_protected_spans(line, hidden)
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
        if line:find(placeholder_begin, 1, true) then range[index] = show_protected_spans(line, hidden) end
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
      -- Never leave hidden Markdown placeholders in a user's file when
      -- Pangu fails midway through formatting.
      vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
      vim.fn.winrestview(view)
      error(err)
    end
  end,
})
