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
    for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
      if line:find '%$.-%$' then return { 'markdown_table_pipes', 'markdown_prettier' } end
    end
    return { 'markdown_table_pipes', 'prettier' }
  end
  for _, ft in ipairs { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'json', 'jsonc', 'yaml', 'html', 'css' } do
    formatters_by_ft[ft] = { 'prettier' }
  end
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
    markdown_prettier = {
      condition = function(_, ctx) return require('conform').get_formatter_info('prettier', ctx.buf).available end,
      format = function(_, ctx, lines, callback)
        local masked, restore = require('custom.markdown').mask_math(lines)
        if not masked then return callback(tostring(restore)) end
        local prettier = require('conform').get_formatter_info('prettier', ctx.buf)
        local cmd = { vim.fn.exepath(prettier.command), '--stdin-filepath', ctx.filename }
        local input = table.concat(masked, '\n') .. (vim.bo[ctx.buf].eol and '\n' or '')
        if ctx.range then
          -- Prettier counts UTF-16 units in stdin. Masking and pipe escaping
          -- can change offsets, so use the selected lines in the actual input.
          local function offset(row)
            if row > #masked then return vim.str_utfindex(input, 'utf-16') end
            return vim.str_utfindex(table.concat(masked, '\n', 1, row - 1), 'utf-16') + (row > 1 and 1 or 0)
          end
          cmd[#cmd + 1] = '--range-start=' .. offset(ctx.range.start[1])
          cmd[#cmd + 1] = '--range-end=' .. offset(ctx.range['end'][1] + 1)
        end
        vim.system(
          cmd,
          { cwd = prettier.cwd, stdin = input, text = true, timeout = save_timeout_ms.markdown },
          vim.schedule_wrap(function(result)
            if result.code ~= 0 or not result.stdout then return callback(result.stderr or 'Prettier failed') end
            local output = result.stdout
            if restore then output = restore(output) end
            if not output then return callback 'Prettier changed an inline math placeholder. Discarding its output.' end
            callback(nil, vim.split(output:gsub('\n$', ''), '\n', { plain = true }))
          end)
        )
      end,
    },
    clang_format = { prepend_args = { '--style=file' } },
  },
}
