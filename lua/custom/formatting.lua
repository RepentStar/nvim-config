-- Personal conform.nvim options consumed by init.lua.

return {
  notify_on_error = true,
  format_on_save = function(bufnr)
    if vim.api.nvim_buf_get_name(bufnr):match '%.ipynb$' then return end
    local enabled = { java = true, lua = true, python = true, markdown = true, rust = true }
    if enabled[vim.bo[bufnr].filetype] then return { timeout_ms = 500 } end
  end,
  default_format_opts = { lsp_format = 'fallback' },
  formatters_by_ft = {
    lua = { 'stylua' },
    rust = { 'rustfmt' },
    python = { 'black', lsp_format = 'never' },
    c = { 'clang_format' },
    cpp = { 'clang_format' },
    java = { lsp_format = 'fallback' },
    sh = { 'shfmt' },
    markdown = { 'prettierd', 'prettier', stop_after_first = true },
    javascript = { 'prettierd', 'prettier', stop_after_first = true },
  },
  formatters = {
    stylua = { prepend_args = { '--indent-type', 'Spaces', '--indent-width', '2' } },
    clang_format = { prepend_args = { '--style=file' } },
    prettier = { prepend_args = { '--tab-width', '4', '--single-quote' } },
  },
}
