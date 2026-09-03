-- Personal conform.nvim options consumed by init.lua.

return {
  notify_on_error = false,
  format_on_save = function(bufnr)
    local enabled = { lua = true, python = true, markdown = true, rust = true }
    if enabled[vim.bo[bufnr].filetype] then return { timeout_ms = 500 } end
  end,
  default_format_opts = { lsp_format = 'fallback' },
  formatters_by_ft = {
    rust = { 'rustfmt' },
    python = { 'black' },
    c = { 'clang_format' },
    cpp = { 'clang_format' },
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
