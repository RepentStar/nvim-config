return function(event)
  local function map(keys, func, desc, mode)
    mode = mode or 'n'
    vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = 'LSP: ' .. desc })
  end

  map('grn', vim.lsp.buf.rename, '[R]e[n]ame')
  map('gra', vim.lsp.buf.code_action, '[G]oto Code [A]ction', { 'n', 'x' })
  map('grD', vim.lsp.buf.declaration, '[G]oto [D]eclaration')

  local client = vim.lsp.get_client_by_id(event.data.client_id)
  if not package.loaded.illuminate and client and client:supports_method('textDocument/documentHighlight', event.buf) then
    local highlight_augroup = vim.api.nvim_create_augroup('kickstart-lsp-highlight', { clear = false })
    -- Multiple servers may attach to one buffer; keep one set of handlers.
    vim.api.nvim_clear_autocmds { group = highlight_augroup, buffer = event.buf }
    vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
      buffer = event.buf,
      group = highlight_augroup,
      callback = vim.lsp.buf.document_highlight,
    })
    vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
      buffer = event.buf,
      group = highlight_augroup,
      callback = vim.lsp.buf.clear_references,
    })
    vim.api.nvim_create_autocmd('LspDetach', {
      group = highlight_augroup,
      buffer = event.buf,
      callback = function(event2)
        -- LspDetach runs before the departing client is removed.
        for _, attached in ipairs(vim.lsp.get_clients { bufnr = event2.buf }) do
          if attached.id ~= event2.data.client_id and attached:supports_method('textDocument/documentHighlight', event2.buf) then return end
        end
        vim.api.nvim_buf_call(event2.buf, vim.lsp.buf.clear_references)
        vim.api.nvim_clear_autocmds { group = highlight_augroup, buffer = event2.buf }
      end,
    })
  end

  if client and client:supports_method('textDocument/inlayHint', event.buf) then
    map(
      '<leader>tH',
      function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = event.buf }, { bufnr = event.buf }) end,
      '[T]oggle Inlay [H]ints'
    )
  end
end
