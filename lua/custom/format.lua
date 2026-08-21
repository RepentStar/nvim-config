-- lua/custom/format.lua
-- 任意粘贴后自动格式化粘贴区域 (formatOnPaste) + 输入触发字符时格式化当前行 (formatOnType)
-- 格式化统一走 conform (见 init.lua SECTION 7)，与 on-save / <leader>f 共用同一套 formatter 配置
-- onPaste 用 TextChangedP 事件覆盖 normal 模式粘贴 (p/P/gp/gP)，无需重映射 p 键；
--   注意：Ex 命令粘贴（如 :put）不触发 TextChangedP，若需覆盖需另行处理
-- onType 属 LSP 原生能力 (conform 不管理)，故保留 LSP 实现

local augroup = vim.api.nvim_create_augroup('format-paste-type', { clear = true })

-- onPaste：粘贴后格式化 `[` ~ `]` 之间的粘贴区域
vim.api.nvim_create_autocmd('TextChangedP', {
  group = augroup,
  callback = function()
    local bufnr = vim.api.nvim_get_current_buf()
    local start = vim.api.nvim_buf_get_mark(bufnr, '[')
    local stop = vim.api.nvim_buf_get_mark(bufnr, ']')
    -- mark 未设置时跳过；nvim_buf_get_mark 返回 (1-based 行, 0-based 列)，
    -- 与 conform range 索引一致，直接传递
    if (start[1] == 0 and start[2] == 0) or (stop[1] == 0 and stop[2] == 0) then return end
    pcall(require('conform').format, {
      async = true,
      range = {
        start = { start[1], start[2] },
        ['end'] = { stop[1], stop[2] },
      },
    })
  end,
})

-- onType：输入触发字符时格式化当前行 (LSP 原生)
vim.api.nvim_create_autocmd('LspAttach', {
  group = augroup,
  callback = function(event)
    local client = vim.lsp.get_client_by_id(event.data.client_id)
    if client and client:supports_method 'textDocument/onTypeFormatting' then vim.lsp.on_type_formatting.enable(true, { client_id = client.id }) end
  end,
})
