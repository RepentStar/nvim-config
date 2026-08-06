-- lua/custom/format.lua
-- 粘贴后自动格式化粘贴区域 (formatOnPaste) + 输入触发字符时自动格式化当前行 (formatOnType)
-- 补充 kickstart SECTION 6 里的 LspAttach 逻辑，单独放一个 augroup 避免和
-- kickstart-lsp-attach 混在一起

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('format-on-paste-type', { clear = true }),
  callback = function(event)
    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if not client then return end
    local bufnr = event.buf

    -- editor.formatOnPaste: 粘贴后格式化粘贴区域
    if client:supports_method('textDocument/rangeFormatting') then
      vim.keymap.set({ 'n', 'x' }, '<leader>p', function()
        vim.cmd.normal { 'p', bang = true }
        local start = vim.api.nvim_buf_get_mark(bufnr, '[')
        local stop = vim.api.nvim_buf_get_mark(bufnr, ']')
        vim.lsp.buf.format { bufnr = bufnr, range = { start = start, ['end'] = stop } }
      end, { buffer = bufnr })
    end

    -- editor.formatOnType: 输入触发字符时自动格式化当前行
    if client:supports_method('textDocument/onTypeFormatting') then
      vim.lsp.on_type_formatting.enable(true, { client_id = client.id })
    end
  end,
})
