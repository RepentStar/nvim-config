-- jdtls can return formatting offsets from a different document state. Keep
-- formatting enabled, but never apply a result that discards source content.
local M = {}
local installed = setmetatable({}, { __mode = 'k' })
local methods = {
  ['textDocument/formatting'] = true,
  ['textDocument/rangeFormatting'] = true,
  ['textDocument/onTypeFormatting'] = true,
}

-- Match Java's incidental text-block indentation without discarding meaningful
-- spaces inside its content. An incomplete block is compared byte-for-byte.
local function text_block(text)
  if text:sub(-3) ~= '"""' then return text end
  local body = text:sub(4, -4):gsub('\r\n?', '\n')
  local newline = body:find('\n', 1, true)
  if not newline then return text end
  local lines = vim.split(body:sub(newline + 1), '\n', { plain = true })
  local indent
  for index, line in ipairs(lines) do
    if line:find '[^ \t\f]' or index == #lines then
      local width = #line:match '^[ \t\f]*'
      indent = math.min(indent or width, width)
    end
  end
  for index, line in ipairs(lines) do
    local width = math.min(indent or 0, #line:match '^[ \t\f]*')
    lines[index] = line:sub(width + 1):gsub('[ \t\f]+$', '')
  end
  return '"""\n' .. table.concat(lines, '\n') .. '"""'
end

-- Ignore layout and comment decoration, while keeping string/char content.
local function fingerprint(text)
  local parts, index = {}, 1
  while index <= #text do
    local char, pair = text:sub(index, index), text:sub(index, index + 1)
    if pair == '//' then
      local last = text:find('\n', index, true) or (#text + 1)
      parts[#parts + 1] = '\0comment:' .. text:sub(index, last - 1):gsub('%s', '') .. '\0'
      index = last
    elseif pair == '/*' then
      local last = text:find('*/', index + 2, true)
      local body = text:sub(index + 2, last and last - 1 or #text)
      -- A formatter may add leading stars when wrapping a block comment.
      body = body:gsub('\n[ \t]*%*', '\n'):gsub('%s', '')
      parts[#parts + 1] = '\0comment:/*' .. body .. (last and '*/' or '') .. '\0'
      index = last and last + 2 or #text + 1
    elseif char == '"' or char == "'" then
      local block = text:sub(index, index + 2) == '"""'
      local first, cursor = index, index + (block and 3 or 1)
      while cursor <= #text do
        if text:sub(cursor, cursor) == '\\' then
          cursor = cursor + 2
        elseif block and text:sub(cursor, cursor + 2) == '"""' then
          cursor = cursor + 3
          break
        elseif not block and text:sub(cursor, cursor) == char then
          cursor = cursor + 1
          break
        else
          cursor = cursor + 1
        end
      end
      local literal = text:sub(first, cursor - 1)
      parts[#parts + 1] = '\0literal:' .. (block and text_block(literal) or literal) .. '\0'
      index = cursor
    elseif char:match '[%w_$\128-\255]' then
      local last = text:find('[^%w_$\128-\255]', index) or (#text + 1)
      parts[#parts + 1] = '\0' .. text:sub(index, last - 1) .. '\0'
      index = last
    else
      if not char:match '%s' then parts[#parts + 1] = char end
      index = index + 1
    end
  end
  return table.concat(parts)
end

function M.valid_edits(lines, edits, encoding)
  if #edits == 0 then return true end
  local scratch = vim.api.nvim_create_buf(false, true)
  local ok, result = pcall(function()
    vim.api.nvim_buf_set_lines(scratch, 0, -1, false, lines)
    -- apply_text_edits mutates its input; preserve the response for its caller.
    vim.lsp.util.apply_text_edits(vim.deepcopy(edits), scratch, encoding)
    local formatted = vim.api.nvim_buf_get_lines(scratch, 0, -1, false)
    return fingerprint(table.concat(lines, '\n')) == fingerprint(table.concat(formatted, '\n'))
  end)
  vim.api.nvim_buf_delete(scratch, { force = true })
  return ok and result == true
end

function M.attach(client)
  if installed[client] then return end
  installed[client] = true
  local request, cancel = client.request, client.cancel_request
  local pending = {}

  client.cancel_request = function(self, id)
    local state = pending[id]
    if state then
      state.cancelled = true
      pending[id] = nil
      if state.active_id and state.active_id ~= id then cancel(self, state.active_id) end
    end
    return cancel(self, id)
  end

  client.request = function(self, method, params, handler, bufnr)
    if not methods[method] then return request(self, method, params, handler, bufnr) end
    local buf = bufnr and bufnr ~= 0 and bufnr or vim.api.nvim_get_current_buf()
    params = vim.deepcopy(params)
    handler = handler or self:_resolve_handler(method)
    if not vim.api.nvim_buf_is_loaded(buf) then return false end
    local name = vim.api.nvim_buf_get_name(buf)
    local tick = vim.api.nvim_buf_get_changedtick(buf)
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    local state = { retries = 0 }
    local function unchanged()
      return vim.api.nvim_buf_is_loaded(buf) and vim.api.nvim_buf_get_name(buf) == name and vim.api.nvim_buf_get_changedtick(buf) == tick
    end
    local function finish(err, result, ctx, config)
      state.done = true
      if state.id then pending[state.id] = nil end
      if not state.cancelled then handler(err, result, ctx, config) end
    end
    local guarded
    guarded = function(err, edits, ctx, config)
      if state.cancelled then return end
      if not unchanged() then return finish(nil, {}, ctx, config) end
      if err or not edits then return finish(err, edits, ctx, config) end
      if params.textDocument.uri ~= vim.uri_from_bufnr(buf) then
        return finish({ code = -32801, message = 'Java formatting document does not match the target buffer' }, nil, ctx, config)
      end
      if M.valid_edits(lines, edits, self.offset_encoding) then return finish(nil, edits, ctx, config) end
      if state.retries >= 2 then
        return finish({ code = -32801, message = 'Java formatting would change source content; unsafe edits rejected' }, nil, ctx, config)
      end
      -- Do not block typing. Give jdtls time to finish its document lifecycle
      -- jobs, then retry against the same, unchanged buffer snapshot.
      state.retries = state.retries + 1
      vim.defer_fn(function()
        if state.cancelled then return end
        if not unchanged() or self:is_stopped() then return finish(nil, {}, ctx, config) end
        local sent, id = request(self, method, params, guarded, buf)
        state.active_id = id
        if not sent then finish({ code = -32801, message = 'Java formatting retry failed' }, nil, ctx, config) end
      end, 80)
    end
    local sent, id = request(self, method, params, guarded, buf)
    state.id, state.active_id = id, id
    if sent and id and not state.done then pending[id] = state end
    return sent, id
  end
end

return M
