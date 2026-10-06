-- Markdown rendering stays in the terminal; Treesitter handles fenced languages.
local gh = require('custom.util').gh

-- Set Vimscript options before vim.pack sources the plugins.
vim.g.bullets_enabled_file_types = { 'markdown' }
vim.g.bullets_enable_in_empty_buffers = 0
vim.g.bullets_set_mappings = 0
vim.g.bullets_custom_mappings = {
  { 'imap', '<CR>', '<Plug>(bullets-newline)' },
  { 'nmap', 'o', '<Plug>(bullets-newline)' },
  { 'imap', '<C-t>', '<Plug>(bullets-demote)' },
  { 'imap', '<C-d>', '<Plug>(bullets-promote)' },
}
vim.g.bullets_delete_last_bullet_if_empty = 1
vim.g.bullets_renumber_on_change = 1
vim.g.bullets_checkbox_markers = ' x'

-- The default <leader>tm belongs to mini.map. Use explicit local mappings.
vim.g.table_mode_map_prefix = '<leader>mt'
vim.g.table_mode_disable_mappings = 1
vim.g.table_mode_disable_tableize_mappings = 1
vim.g.table_mode_corner = '|'

vim.pack.add {
  gh 'MeanderingProgrammer/render-markdown.nvim',
  gh 'bullets-vim/bullets.vim',
  gh 'dhruvasagar/vim-table-mode',
}

require('render-markdown').setup {
  file_types = { 'markdown' },
  render_modes = { 'n', 'c', 'i' },
  debounce = 100,
  anti_conceal = { enabled = true },
  code = { sign = false, style = 'full', width = 'block', left_pad = 1, right_pad = 1 },
  heading = { enabled = false }, -- Keep # markers visible at every heading level.
  -- Table mode edits the source; rendering keeps the same rows and columns.
  pipe_table = { style = 'normal' },
  win_options = { conceallevel = { default = vim.o.conceallevel, rendered = 2 } },
}

local function setup_buffer(buf)
  local function map(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = 'Markdown: ' .. desc }) end
  map('n', '<leader>mr', '<Cmd>RenderMarkdown toggle<CR>', 'Toggle rendering')
  map('n', '<leader>mt', '<Cmd>TableModeToggle<CR>', 'Toggle table editing')
  map('n', '<leader>ma', '<Cmd>TableModeRealign<CR>', 'Align table')
  map('x', '<leader>mc', ':Tableize<CR>', 'Convert CSV selection to table')
  map('n', '<leader>mx', '<Plug>(bullets-toggle-checkbox)', 'Toggle checkbox')
  map({ 'n', 'x' }, '<leader>mn', '<Plug>(bullets-renumber)', 'Renumber list')
  map('i', '<C-CR>', '<CR>', 'Insert plain newline')
end

local group = vim.api.nvim_create_augroup('custom-markdown', { clear = true })
vim.api.nvim_create_autocmd('User', {
  group = group,
  pattern = { 'TableModeEnabled', 'TableModeDisabled' },
  callback = function(event)
    if vim.bo.filetype ~= 'markdown' then return end
    if event.match == 'TableModeEnabled' then
      vim.keymap.set('i', '|', '<Plug>(table-mode-tableize)', { buffer = true, desc = 'Markdown: Align table separator' })
    elseif vim.fn.maparg('|', 'i') == '<Plug>(table-mode-tableize)' then
      vim.keymap.del('i', '|', { buffer = true })
    end
  end,
})
vim.api.nvim_create_autocmd('FileType', {
  group = group,
  pattern = 'markdown',
  callback = function(event) setup_buffer(event.buf) end,
})
for _, buf in ipairs(vim.api.nvim_list_bufs()) do
  if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == 'markdown' then setup_buffer(buf) end
end

require('which-key').add { { '<leader>m', group = '[M]arkdown', mode = { 'n', 'x' } } }
