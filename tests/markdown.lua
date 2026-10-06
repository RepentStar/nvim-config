-- nvim --headless -u NONE -i NONE -n -l tests/markdown.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '
vim.g.have_nerd_font = true
vim.cmd 'filetype plugin indent on'
vim.cmd 'syntax on'
vim.pack.add {
  'https://github.com/nvim-mini/mini.nvim',
  'https://github.com/folke/which-key.nvim',
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter', version = 'main' },
  'https://github.com/windwp/nvim-autopairs',
}
require('mini.icons').setup()
require('nvim-autopairs').setup {}
vim.keymap.set('n', '<leader>tm', '<Nop>', { desc = 'Existing minimap' })
require 'custom.plugins.markdown'

local function lines(content)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, content)
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
end
local function keys(input) vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(input, true, false, true), 'xt', false) end
vim.bo.filetype = 'markdown'
lines { '- first' }
keys 'A<CR>second<Esc>'
assert(vim.api.nvim_buf_get_lines(0, 0, -1, false)[2] == '- second', 'Enter must continue a list with autopairs loaded')
lines { '1. first' }
keys 'osecond<Esc>'
assert(vim.api.nvim_buf_get_lines(0, 0, -1, false)[2] == '2. second', 'o must continue numbered lists')
lines { '- [ ] task' }
keys '<Space>mx'
assert(vim.api.nvim_get_current_line() == '- [x] task', 'Checkboxes must use Markdown-compatible markers')

lines { '| name | value |', '| --- | --- |', '| long name | x |' }
vim.cmd 'TableModeRealign'
local table_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(#table_lines[1] == #table_lines[3], 'Table columns must align')
assert(not table_lines[2]:find('+', 1, true), 'Table borders must use Markdown pipe separators')
vim.cmd 'TableModeEnable'
assert(vim.fn.maparg('|', 'i') == '<Plug>(table-mode-tableize)', 'Table editing must map pipe for immediate alignment')
assert(vim.fn.maparg('<leader>tm', 'n', false, true).desc == 'Existing minimap', 'Table mode must preserve minimap shortcut')
vim.cmd 'TableModeDisable'
assert(vim.fn.maparg('|', 'i') == '', 'Disabling table editing must restore plain pipe input')

lines { '# Heading', '', '```lua', 'local answer = 42', '```', '', '- [ ] task', '', 'End' }
vim.api.nvim_win_set_cursor(0, { 9, 0 })
vim.treesitter.start(0, 'markdown')
local parser = vim.treesitter.get_parser(0, 'markdown')
parser:parse(true)
local injected = false
parser:for_each_tree(function(_, tree)
  if tree:lang() == 'lua' then injected = true end
end)
assert(injected, 'Markdown fences must inject the Lua parser for language highlighting')
local renderer = require 'render-markdown'
renderer.render { buf = vim.api.nvim_get_current_buf() }
local ns = vim.api.nvim_get_namespaces()['render-markdown.nvim']
assert(vim.wait(3000, function() return #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0 end, 20), 'Renderer must create terminal decorations')
local source = vim.api.nvim_buf_get_lines(0, 0, -1, false)
renderer.disable()
assert(vim.deep_equal(source, vim.api.nvim_buf_get_lines(0, 0, -1, false)), 'Rendering must preserve Markdown source')
renderer.enable()

vim.cmd 'enew!'
vim.bo.filetype = 'lua'
assert(vim.fn.maparg('<CR>', 'i'):find('bullets', 1, true) == nil, 'Bullets must not take over Enter in code buffers')
assert(vim.fn.maparg('<leader>mt', 'n') == '', 'Markdown shortcuts must stay buffer-local')
print 'Markdown plugin integration tests passed'
