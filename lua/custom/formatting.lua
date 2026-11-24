-- Personal conform.nvim options consumed by init.lua.

local toolchains = require 'custom.toolchains'

local formatters_by_ft = { lua = { 'stylua' } }
local save_timeout_ms = { lua = 500 }

if toolchains.enabled 'c' then
  formatters_by_ft.c = { 'clang_format' }
  formatters_by_ft.cpp = { 'clang_format' }
  save_timeout_ms.c = 500
  save_timeout_ms.cpp = 500
end
if toolchains.enabled 'java' then
  formatters_by_ft.java = { lsp_format = 'fallback' }
  save_timeout_ms.java = 500
end
if toolchains.enabled 'npm' then
  formatters_by_ft.markdown = function(bufnr)
    local prettier = require('conform').get_formatter_info('prettierd', bufnr).available and 'prettierd' or 'prettier'
    return { 'markdown_table_pipes', prettier }
  end
  formatters_by_ft.javascript = { 'prettierd', 'prettier', stop_after_first = true }
  save_timeout_ms.markdown = 5000
end
if toolchains.enabled 'python' then
  formatters_by_ft.python = { 'black', lsp_format = 'never' }
  save_timeout_ms.python = 3000
end
if toolchains.enabled 'rust' then
  -- rustfmt comes from the project's Rust toolchain, not Mason.
  formatters_by_ft.rust = { 'rustfmt' }
  save_timeout_ms.rust = 500
end
if toolchains.enabled 'shell' then formatters_by_ft.sh = { 'shfmt' } end

return {
  notify_on_error = true,
  format_on_save = function(bufnr)
    if vim.bo[bufnr].buftype ~= '' or not vim.bo[bufnr].modifiable or vim.bo[bufnr].binary then return end
    if vim.api.nvim_buf_get_name(bufnr):lower():match '%.ipynb$' then return end
    local timeout_ms = save_timeout_ms[vim.bo[bufnr].filetype]
    if timeout_ms then return { timeout_ms = timeout_ms } end
  end,
  default_format_opts = { lsp_format = 'fallback' },
  formatters_by_ft = formatters_by_ft,
  formatters = {
    markdown_table_pipes = {
      format = function(_, ctx, lines, callback)
        local normalized = require('custom.markdown').normalize(lines, ctx.range)
        callback(nil, normalized)
      end,
    },
    stylua = { prepend_args = { '--indent-type', 'Spaces', '--indent-width', '2' } },
    clang_format = { prepend_args = { '--style=file' } },
    prettier = { prepend_args = { '--tab-width', '4', '--single-quote' } },
  },
}
