-- Format actual puts and terminal/GUI pastes, never completion-menu changes.
-- :put and insert-mode register insertion retain their native behavior.
local M = {}
local pending_put
local paste_start

local augroup = vim.api.nvim_create_augroup('format-paste-type', { clear = true })

local function snapshot()
  local buf = vim.api.nvim_get_current_buf()
  return { buf = buf, tick = vim.api.nvim_buf_get_changedtick(buf) }
end

local function format_paste(before)
  if not before or not vim.api.nvim_buf_is_valid(before.buf) then return end
  local buf = before.buf
  if vim.bo[buf].buftype ~= '' or vim.bo[buf].binary or not vim.bo[buf].modifiable then return end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  if tick == before.tick then return end
  local start = vim.api.nvim_buf_get_mark(buf, '[')
  local stop = vim.api.nvim_buf_get_mark(buf, ']')
  if start[1] == 0 or stop[1] == 0 then return end
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= tick then return end
    require('conform').format {
      bufnr = buf,
      async = true,
      undojoin = true,
      range = { start = start, ['end'] = stop },
    }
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
