-- Personal conform.nvim options consumed by init.lua.

local toolchains = require 'custom.toolchains'

local formatters_by_ft = { lua = { 'stylua' } }
local format_on_save = { lua = true }

if toolchains.enabled 'c' then
  formatters_by_ft.c = { 'clang_format' }
  formatters_by_ft.cpp = { 'clang_format' }
  format_on_save.c = true
  format_on_save.cpp = true
end
if toolchains.enabled 'java' then
  formatters_by_ft.java = { lsp_format = 'fallback' }
  format_on_save.java = true
end
if toolchains.enabled 'npm' then
  formatters_by_ft.markdown = function(bufnr)
    local prettier = require('conform').get_formatter_info('prettierd', bufnr).available and 'prettierd' or 'prettier'
    return { 'markdown_table_pipes', prettier }
  end
  formatters_by_ft.javascript = { 'prettierd', 'prettier', stop_after_first = true }
  format_on_save.markdown = true
end
if toolchains.enabled 'python' then
  formatters_by_ft.python = { 'black', lsp_format = 'never' }
  format_on_save.python = true
end
if toolchains.enabled 'rust' then
  -- rustfmt comes from the project's Rust toolchain, not Mason.
  formatters_by_ft.rust = { 'rustfmt' }
  format_on_save.rust = true
end
if toolchains.enabled 'shell' then formatters_by_ft.sh = { 'shfmt' } end

return {
  notify_on_error = true,
  format_on_save = function(bufnr)
    if vim.bo[bufnr].buftype ~= '' or not vim.bo[bufnr].modifiable or vim.bo[bufnr].binary then return end
    if vim.api.nvim_buf_get_name(bufnr):lower():match '%.ipynb$' then return end
    local filetype = vim.bo[bufnr].filetype
    -- Give Black's Python startup enough time on Windows.
    if format_on_save[filetype] then return { timeout_ms = filetype == 'python' and 3000 or 500 } end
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
