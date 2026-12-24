-- Personal Treesitter parsers and buffer-local behavior consumed by init.lua.

local M = {}
local toolchains = require 'custom.toolchains'

-- Tree-sitter's Java indent query treats an incomplete top-level local
-- variable declaration as a block.  While editing, this makes a newline after
-- `float f1 = 1f;` jump one shiftwidth to the right.  Keep the parser enabled
-- for highlighting and folds, but let the Java ftplugin's GetJavaIndent()
-- handle indentation.
local indent_disabled = { java = true }

M.parsers = {
  'diff',
  'json',
  'latex',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'query',
  'toml',
  'vim',
  'vimdoc',
  'yaml',
}

local parsers_by_toolchain = {
  c = { 'c', 'cpp' },
  go = { 'go', 'gomod', 'gosum', 'gowork' },
  java = { 'java' },
  matlab = { 'matlab' },
  node = { 'html', 'javascript', 'typescript', 'tsx' },
  python = { 'python' },
  rust = { 'rust' },
  shell = { 'bash' },
}
for name, parsers in pairs(parsers_by_toolchain) do
  if toolchains.enabled(name) then vim.list_extend(M.parsers, parsers) end
end
table.sort(M.parsers)

---@param buf integer
---@param language string
function M.attach(buf, language)
  -- Check if the buffer is valid (might not be after install completes).
  -- Also skip unloaded buffers or buffers whose language changed during installation.
  if not vim.api.nvim_buf_is_valid(buf) then return end
  if not vim.api.nvim_buf_is_loaded(buf) or vim.treesitter.language.get_lang(vim.bo[buf].filetype) ~= language then return end
  -- Check if a parser exists and load it.
  if not vim.treesitter.language.add(language) then return end
  -- Enable syntax highlighting and other treesitter features.
  vim.treesitter.start(buf, language)
  -- Enable treesitter based folds; see `:help folds`.
  -- vim.wo.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
  -- vim.wo.foldmethod = 'expr'
  M.setup_buffer(buf)
  -- Check if treesitter indentation is available for this language, and if so enable it.
  -- Without an indent query, keep Vim's built-in indentation.
  local has_indent_query = vim.treesitter.query.get(language, 'indents') ~= nil
  -- Enable treesitter based indentation, except for the personal language overrides above.
  if not indent_disabled[language] and has_indent_query then vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()" end
end

---@param buf integer
function M.setup_buffer(buf)
  -- Window-local fold options must be applied to every window displaying the
  -- buffer, not whichever window happened to be current during FileType.
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.wo[win].foldmethod = 'expr'
    vim.wo[win].foldexpr = 'v:lua.vim.treesitter.foldexpr()'
    vim.wo[win].foldlevel = 99
    vim.wo[win].foldenable = true
  end
end

return M
