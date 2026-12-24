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

-- A currency sign such as "$5 and $10" cannot close a formula after whitespace.
-- Restart at the second dollar so a price before a real formula cannot hide it.
local function inline_math(line, excluded)
  local spans, opening = {}, nil
  local function protected(col)
    for _, span in ipairs(excluded) do
      if col >= span[1] and col <= span[2] then return true end
    end
  end
  for col, dollars in line:gmatch '()(%$+)' do
    if escaped(line, col) then
      col, dollars = col + 1, dollars:sub(2)
    end
    if #dollars > 0 then
      local before, after = line:sub(col - 1, col - 1), line:sub(col + #dollars, col + #dollars)
      if protected(col) or #dollars > 2 then
        opening = nil
      elseif opening and not before:match '%s' then
        spans[#spans + 1] = { opening, col }
        -- The middle pair in $a$$b$ closes one span and opens the next.
        opening = #dollars == 2 and after:match '%S' and col + 1 or nil
      else
        opening = #dollars == 1 and after:match '%S' and col or nil
      end
    end
  end
  return spans
end

-- Parse Markdown structure instead of guessing where nested code and links end.
-- Only inject the inline grammar: prose formatting does not need code parsers.
function M.protected_spans(lines, math_only)
  assert(vim.treesitter.language.add 'markdown_inline', 'Markdown inline parser unavailable')
  local source = table.concat(lines, '\n')
  local parser = vim.treesitter.get_string_parser(source, 'markdown', {
    injections = {
      markdown = '([(inline) (pipe_table_cell)] @injection.content (#set! injection.language "markdown_inline"))',
      markdown_inline = '',
    },
  })
  local blocks = {
    fenced_code_block = true,
    indented_code_block = true,
    link_reference_definition = true,
    html_block = true,
    minus_metadata = true,
    plus_metadata = true,
  }
  local inlines = {
    code_span = true,
    uri_autolink = true,
    email_autolink = true,
  }
  if math_only then
    inlines.link_destination = true
    inlines.link_title = true
  else
    inlines.inline_link = true
    inlines.image = true
    inlines.full_reference_link = true
    inlines.collapsed_reference_link = true
  end
  local spans, references = {}, {}
  local function label(node)
    local text = vim.treesitter.get_node_text(node, source):sub(2, -2)
    return vim.fn.tolower(vim.trim(text:gsub('%s+', ' ')))
  end
  local function protect(node, whole_lines)
    local first, col, last, end_col = node:range()
    for row = first, last do
      local line = lines[row + 1]
      if line and (row < last or end_col > 0) then
        local a = whole_lines and 1 or (row == first and col + 1 or 1)
        local b = whole_lines and #line or (row == last and end_col or #line)
        if b >= a then
          spans[row + 1] = spans[row + 1] or {}
          table.insert(spans[row + 1], { a, b })
        end
      end
    end
  end
  local function visit(node, block)
    if block and node:type() == 'link_reference_definition' then
      for child in node:iter_children() do
        if child:type() == 'link_label' then references[label(child)] = true end
      end
    end
    if
      block and blocks[node:type()]
      or not block and (inlines[node:type()] or not math_only and node:type() == 'shortcut_link' and references[label(node)])
    then
      protect(node, block)
    else
      for child in node:iter_children() do
        visit(child, block)
      end
    end
  end
  local trees = parser:parse(true)
  visit(trees[1]:root(), true)
  parser:for_each_tree(function(tree, language)
    if language:lang() == 'markdown_inline' then visit(tree:root(), false) end
  end)
  local result = math_only and {} or spans
  for row, line in ipairs(lines) do
    if line:find('$', 1, true) then
      local ranges = inline_math(line, spans[row] or {})
      if #ranges > 0 then result[row] = vim.list_extend(result[row] or {}, ranges) end
    end
  end
  return result
end

-- Prettier can pair stars in separate formulas as Markdown emphasis. Keep
-- tokens close to the source width for table padding and prose wrapping.
function M.mask_math(lines)
  local ok, ranges = pcall(M.protected_spans, lines, true)
  if not ok then return nil, ranges end
  if not next(ranges) then return lines end
  local source = table.concat(lines, '\n')
  local base = 0xe000
  while source:find(vim.fn.nr2char(base), 1, true) do
    base = base + 1
  end
  local marker = vim.fn.nr2char(base)
  local hidden, masked = {}, vim.list_slice(lines)
  for row, line in ipairs(lines) do
    if ranges[row] then
      local parts, cursor = {}, 1
      for _, span in ipairs(ranges[row]) do
        local formula = line:sub(span[1], span[2])
        -- A single private-use character keeps even the tenth $x$ three
        -- columns wide. Fall back to decimal IDs beyond the private-use area.
        local index = #hidden + 1
        local id = base + index <= 0xf8ff and vim.fn.nr2char(base + index) or tostring(index)
        local token = marker .. id .. string.rep('x', vim.fn.strdisplaywidth(formula) - vim.fn.strdisplaywidth(id) - 2) .. marker
        hidden[#hidden + 1] = { token = token, formula = formula }
        parts[#parts + 1] = line:sub(cursor, span[1] - 1)
        parts[#parts + 1] = token
        cursor = span[2] + 1
      end
      parts[#parts + 1] = line:sub(cursor)
      masked[row] = table.concat(parts)
    end
  end

  -- Validate every token before returning any edits to Conform.
  local function restore(output)
    local index = 0
    local restored = output:gsub(marker .. '.-' .. marker, function(token)
      index = index + 1
      local entry = hidden[index]
      if entry and entry.token == token then return entry.formula end
    end)
    if index == #hidden and not restored:find(marker, 1, true) then return restored end
  end
  return masked, restore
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
