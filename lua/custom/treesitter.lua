-- Personal Treesitter parsers and buffer-local behavior consumed by init.lua.

local M = {}

-- Tree-sitter's Java indent query treats an incomplete top-level local
-- variable declaration as a block.  While editing, this makes a newline after
-- `float f1 = 1f;` jump one shiftwidth to the right.  Keep the parser enabled
-- for highlighting and folds, but let the Java ftplugin's GetJavaIndent()
-- handle indentation.
local indent_disabled = { java = true }

M.parsers = {
  'bash',
  'c',
  'cpp',
  'diff',
  'html',
  'java',
  'javascript',
  'json',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'python',
  'query',
  'rust',
  'toml',
  'vim',
  'vimdoc',
  'yaml',
}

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
