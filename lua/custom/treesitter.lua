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
  node = { 'html', 'javascript' },
  python = { 'python' },
  rust = { 'rust' },
  shell = { 'bash' },
}
for name, parsers in pairs(parsers_by_toolchain) do
  if toolchains.enabled(name) then vim.list_extend(M.parsers, parsers) end
end
table.sort(M.parsers)

function M.attach(buf, language)
  if not vim.api.nvim_buf_is_loaded(buf) or vim.treesitter.language.get_lang(vim.bo[buf].filetype) ~= language then return end
  if not vim.treesitter.language.add(language) then return end
  vim.treesitter.start(buf, language)
  M.setup_buffer(buf)
  if not indent_disabled[language] and vim.treesitter.query.get(language, 'indents') then
    vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end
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
