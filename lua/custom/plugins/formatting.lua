-- Format actual puts and terminal/GUI pastes, never completion-menu changes.
-- :put and insert-mode register insertion retain their native behavior.
local M = {}
local pending_put
local paste_start

local augroup = vim.api.nvim_create_augroup('format-paste-type', { clear = true })

local function snapshot()
  local buf = vim.api.nvim_get_current_buf()
  return {
    buf = buf,
    tick = vim.api.nvim_buf_get_changedtick(buf),
    lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false),
  }
end

local function changed_range(before, after)
  local prefix = 0
  local common = math.min(#before, #after)
  while prefix < common and before[prefix + 1] == after[prefix + 1] do
    prefix = prefix + 1
  end

  local suffix = 0
  while suffix < common - prefix and before[#before - suffix] == after[#after - suffix] do
    suffix = suffix + 1
  end

  local last = #after - suffix
  if last < prefix + 1 then return nil end
  return {
    start = { prefix + 1, 0 },
    ['end'] = { last, #after[last] },
  }
end

local function format_paste(before)
  if not before or not vim.api.nvim_buf_is_valid(before.buf) then return end
  local buf = before.buf
  if vim.bo[buf].buftype ~= '' or vim.bo[buf].binary or not vim.bo[buf].modifiable then return end
  if vim.api.nvim_buf_get_name(buf):match '%.ipynb$' then return end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  if tick == before.tick then return end
  local range = changed_range(before.lines, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
  if not range then return end
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= tick then return end
    local opts = {
      bufnr = buf,
      async = true,
      undojoin = true,
    }
    -- Black has no native range support in Conform. Passing a range makes
    -- Conform crop the whole-file diff, which can delete lines around a
    -- linewise paste. Apply Black's result to the whole Python buffer.
    if vim.bo[buf].filetype ~= 'python' then opts.range = range end
    require('conform').format(opts)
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
