-- Format actual puts and terminal/GUI pastes, never completion-menu changes.
-- :put and insert-mode register insertion retain their native behavior.
local M = {}
local pending_put
local paste_start
local captures = {}
local attached = {}
local max_lines, max_bytes = 5000, 1024 * 1024

local augroup = vim.api.nvim_create_augroup('format-paste-type', { clear = true })

local function snapshot()
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].buftype ~= '' or vim.bo[buf].binary or not vim.bo[buf].modifiable then return end
  if vim.api.nvim_buf_get_name(buf):lower():match '%.ipynb$' then return end
  local count = vim.api.nvim_buf_line_count(buf)
  if count > max_lines or vim.api.nvim_buf_get_offset(buf, count) > max_bytes then return end
  local empty = count == 1 and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ''
  -- Black has no safe native range formatter; existing Python files format on save.
  if vim.bo[buf].filetype == 'python' and not empty then return end
  if not attached[buf] then
    attached[buf] = vim.api.nvim_buf_attach(buf, false, {
      on_lines = function(_, changed_buf, _, first, last, new_last)
        local capture = captures[changed_buf]
        if not capture then return end
        capture.first = math.min(capture.first or first, first)
        capture.last = math.max((capture.last or last) + new_last - last, new_last)
      end,
      on_detach = function(_, detached_buf)
        captures[detached_buf], attached[detached_buf] = nil, nil
      end,
    })
  end
  local capture = {
    buf = buf,
    tick = vim.api.nvim_buf_get_changedtick(buf),
  }
  captures[buf] = capture
  return capture
end

local function format_paste(before)
  if not before or not vim.api.nvim_buf_is_valid(before.buf) then return end
  local buf = before.buf
  captures[buf] = nil
  if vim.bo[buf].buftype ~= '' or vim.bo[buf].binary or not vim.bo[buf].modifiable then return end
  if vim.api.nvim_buf_get_name(buf):lower():match '%.ipynb$' then return end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  if tick == before.tick then return end
  local count = vim.api.nvim_buf_line_count(buf)
  if count > max_lines or vim.api.nvim_buf_get_offset(buf, count) > max_bytes then return end
  if not before.first or before.last <= before.first then return end
  local last = math.min(before.last, count)
  local range = { start = { before.first + 1, 0 }, ['end'] = { last, #vim.api.nvim_buf_get_lines(buf, last - 1, last, false)[1] } }
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= tick then return end
    local opts = {
      bufnr = buf,
      async = true,
      undojoin = true,
    }
    -- Whole-buffer Black is limited to pastes into an empty Python buffer.
    if vim.bo[buf].filetype ~= 'python' then opts.range = range end
    -- LSP formatting params use the current buffer, even with opts.bufnr.
    -- A scheduled paste may run after the user switches to another buffer.
    vim.api.nvim_buf_call(buf, function() require('conform').format(opts) end)
  end)
end

function M.after_put()
  local before = pending_put
  pending_put = nil
  format_paste(before)
end

for _, key in ipairs { 'p', 'P', 'gp', 'gP' } do
  vim.keymap.set({ 'n', 'x' }, key, function()
    pending_put = snapshot()
    return key .. '<Cmd>lua require("custom.plugins.formatting").after_put()<CR>'
  end, { expr = true, desc = 'Paste and format' })
end

local native_paste = vim.paste
vim.paste = function(lines, phase)
  if phase == -1 or phase == 1 then paste_start = vim.fn.getcmdtype() == '' and snapshot() or nil end
  local result = native_paste(lines, phase)
  if phase == -1 or phase == 3 or not result then
    if result then format_paste(paste_start) end
    if paste_start then captures[paste_start.buf] = nil end
    paste_start = nil
  end
  return result
end

-- onType：输入触发字符时格式化当前行 (LSP 原生)
vim.api.nvim_create_autocmd('LspAttach', {
  group = augroup,
  callback = function(event)
    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client:supports_method('textDocument/onTypeFormatting', event.buf) then vim.lsp.on_type_formatting.enable(true, { client_id = client.id }) end
  end,
})

return M
