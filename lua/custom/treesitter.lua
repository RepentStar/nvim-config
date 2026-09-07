-- Personal Treesitter parsers and buffer-local behavior consumed by init.lua.

local M = {}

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
