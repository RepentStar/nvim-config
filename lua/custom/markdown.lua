-- GFM table parsing happens before inline parsing: code-span pipes need escapes.
local M = {}

local function escaped(text, pos)
  local slashes = 0
  while pos > 1 and text:sub(pos - 1, pos - 1) == '\\' do
    slashes, pos = slashes + 1, pos - 1
  end
  return slashes % 2 == 1
end

local function code_spans(line)
  local spans, cursor = {}, 1
  while cursor <= #line do
    local first, last = line:find('`+', cursor)
    if not first then break end
    local search, closing = last + 1, nil
    if not escaped(line, first) then
      while search <= #line do
        local a, b = line:find('`+', search)
        if not a then break end
        if b - a == last - first then
          closing = b
          break
        end
        search = b + 1
      end
    end
    if closing then spans[#spans + 1] = { first, closing } end
    cursor = (closing or last) + 1
  end
  return spans
end

local function escape_code_pipes(line)
  local insertions = {}
  for _, span in ipairs(code_spans(line)) do
    for pos = span[1], span[2] do
      if line:sub(pos, pos) == '|' and not escaped(line, pos) then insertions[#insertions + 1] = pos end
    end
  end
  for i = #insertions, 1, -1 do
    local pos = insertions[i]
    line = line:sub(1, pos - 1) .. '\\' .. line:sub(pos)
  end
  return line, insertions
end

local function table_rows(lines)
  -- Use the block parser to exclude examples, including nested/list fences.
  local excluded = {}
  local ok, parser = pcall(vim.treesitter.get_string_parser, table.concat(lines, '\n'), 'markdown')
  if not ok then return {}, excluded end
  local parsed, trees = pcall(parser.parse, parser)
  if not parsed or not trees or not trees[1] then return {}, excluded end
  local function visit(node)
    if node:type() == 'fenced_code_block' or node:type() == 'indented_code_block' then
      local first, _, last, col = node:range()
      for row = first + 1, last + (col > 0 and 1 or 0) do
        excluded[row] = true
      end
    else
      for child in node:iter_children() do
        visit(child)
      end
    end
  end
  visit(trees[1]:root())

  local function content(row)
    if not lines[row] or excluded[row] then return '' end
    local line = lines[row]
    while line:match '^%s*>' do
      line = line:gsub('^%s*>%s?', '')
    end
    return (line:gsub('^%s+', ''):gsub('%s+$', ''))
  end
  local function delimiter(line)
    if not line:find('|', 1, true) then return false end
    line = line:gsub('^|', ''):gsub('|$', '')
    for _, cell in ipairs(vim.split(line, '|', { plain = true })) do
      if not cell:match '^%s*:?-+:?%s*$' then return false end
    end
    return line ~= ''
  end
  local rows = {}
  local row = 2
  while row <= #lines do
    if delimiter(content(row)) and content(row - 1):find('|', 1, true) then
      rows[row - 1] = true
      local next_row = row + 1
      while content(next_row):find('|', 1, true) do
        rows[next_row] = true
        next_row = next_row + 1
      end
      row = next_row
    else
      row = row + 1
    end
  end
  return rows, excluded
end

function M.normalize(lines, range)
  local result = vim.list_slice(lines)
  local rows, excluded = table_rows(lines)
  for row in pairs(rows) do
    if not range or (row >= range.start[1] and row <= range['end'][1]) then result[row] = escape_code_pipes(lines[row]) end
  end
  return result, excluded
end

function M.normalize_buffer()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].filetype ~= 'markdown' or not vim.bo[buf].modifiable then return end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local normalized, excluded = M.normalize(lines)
  local cursor = vim.api.nvim_win_get_cursor(0)
  if excluded[cursor[1]] then return false end
  local original_col = cursor[2]
  for row, line in ipairs(normalized) do
    if line ~= lines[row] then
      if row == cursor[1] then
        local _, positions = escape_code_pipes(lines[row])
        for _, pos in ipairs(positions) do
          if pos <= original_col + 1 then cursor[2] = cursor[2] + 1 end
        end
      end
      pcall(vim.cmd, 'undojoin')
      vim.api.nvim_buf_set_lines(buf, row - 1, row, false, { line })
    end
  end
  vim.api.nvim_win_set_cursor(0, cursor)
end

function M.realign()
  if M.normalize_buffer() == false then return end
  vim.fn['tablemode#table#Realign'] '.'
end

function M.tableize()
  if M.normalize_buffer() == false then return end
  vim.fn['tablemode#TableizeInsertMode']()
end

function M.insert_pipe()
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local prefix = line:sub(1, col)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local rows, excluded = table_rows(vim.api.nvim_buf_get_lines(0, 0, -1, false))
  if excluded[row] then return '|' end
  if escaped(prefix .. '|', #prefix + 1) then return '|' end
  local ticks, cursor = nil, 1
  while cursor <= #prefix do
    local first, last = prefix:find('`+', cursor)
    if not first then break end
    local length = last - first + 1
    if ticks == length then
      ticks = nil
    elseif not ticks and not escaped(prefix, first) then
      ticks = length
    end
    cursor = last + 1
  end
  if ticks then
    if line:match '^%s*|' or rows[row] then return '\\|' end
    return '|'
  end
  return '<Plug>(custom-markdown-tableize)'
end

return M
