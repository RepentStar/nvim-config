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
for _, event in ipairs { 'TextChangedI', 'CursorMovedI', 'CursorHoldI' } do
  assert(#vim.api.nvim_get_autocmds { group = 'RenderMarkdown', buf = 0, event = event } == 1, 'First Markdown buffer needs ' .. event)
end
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
assert(vim.fn.maparg('|', 'i', false, true).expr == 1, 'Table editing must distinguish code pipes from column separators')
assert(vim.fn.maparg('<leader>tm', 'n', false, true).desc == 'Existing minimap', 'Table mode must preserve minimap shortcut')
vim.cmd 'TableModeDisable'
assert(vim.fn.maparg('|', 'i') == '', 'Disabling table editing must restore plain pipe input')

lines { '| key | value |', '| --- | --- |', '| `hour|region` | ok |' }
vim.api.nvim_win_set_cursor(0, { 3, 8 })
vim.cmd 'TableModeRealign'
table_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
assert(table_lines[3]:find('`hour\\|region`', 1, true), 'Manual alignment must escape code pipes before splitting columns')
assert(#table_lines[1] == #table_lines[3], 'Code pipes must not create additional columns')
vim.cmd 'TableModeEnable'
lines { '| key | value |', '| --- | --- |', '| `hour` | ok |' }
vim.api.nvim_win_set_cursor(0, { 3, 6 })
keys 'a|region<Esc>'
assert(vim.api.nvim_get_current_line() == '| `hour\\|region` | ok |', 'Typing a code pipe must escape it without triggering alignment')
keys 'A extra |last<Esc>'
assert(vim.api.nvim_get_current_line():find('`hour\\|region`', 1, true), 'Typing a later separator must preserve code pipes')
assert(vim.api.nvim_get_current_line():match 'last$', 'Alignment must preserve the insertion position after a separator')
lines { '| key | value |', '| --- | --- |', '| `hour|region` | ok |' }
vim.api.nvim_win_set_cursor(0, { 3, 0 })
vim.api.nvim_exec_autocmds('CursorHold', { buf = 0 })
assert(vim.api.nvim_get_current_line():find('`hour\\|region`', 1, true), 'Idle alignment must protect code pipes too')
lines { '| key | value |', '|' }
vim.api.nvim_win_set_cursor(0, { 2, 0 })
keys 'A|<Esc>'
assert(vim.api.nvim_get_current_line():find('-', 1, true), 'Double pipes must still generate a table border')
lines { '```markdown', '| key | value |', '| --- | --- |', '| `hour` | ok |', '```' }
vim.api.nvim_win_set_cursor(0, { 4, 6 })
keys 'a|region<Esc>'
assert(vim.api.nvim_get_current_line() == '| `hour|region` | ok |', 'Table mode must preserve literal pipes in fenced examples')
vim.cmd 'TableModeRealign'
assert(vim.api.nvim_get_current_line() == '| `hour|region` | ok |', 'Manual alignment must leave fenced examples untouched')
vim.cmd 'TableModeDisable'

lines { '# Heading', '', '```lua', 'local answer = 42', '```', '', '```vim', ':checkhealth vim.lsp', '```', '', '- [ ] task', '', 'End' }
vim.api.nvim_win_set_cursor(0, { 13, 0 })
vim.treesitter.start(0, 'markdown')
local parser = vim.treesitter.get_parser(0, 'markdown')
parser:parse(true)
local injected_lua, injected_vim = false, false
parser:for_each_tree(function(_, tree)
  if tree:lang() == 'lua' then injected_lua = true end
  if tree:lang() == 'vim' then injected_vim = true end
end)
assert(injected_lua, 'Markdown fences must inject the Lua parser for language highlighting')
assert(injected_vim, 'Markdown fences must inject the Vim parser with a compatible injection query')
local renderer = require 'render-markdown'
renderer.render { buf = vim.api.nvim_get_current_buf() }
local ns = vim.api.nvim_get_namespaces()['render-markdown.nvim']
assert(vim.wait(3000, function() return #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0 end, 20), 'Renderer must create terminal decorations')
local source = vim.api.nvim_buf_get_lines(0, 0, -1, false)
renderer.disable()
assert(vim.deep_equal(source, vim.api.nvim_buf_get_lines(0, 0, -1, false)), 'Rendering must preserve Markdown source')
renderer.enable()

vim.cmd 'enew!'
vim.bo.filetype = 'markdown'
lines { '| key | value |', '| --- | --- |', '| `hour|region` | ok |', '', '', '', '', '', '', 'End' }
vim.cmd 'TableModeRealign'
vim.api.nvim_win_set_cursor(0, { 10, 0 })
vim.treesitter.start(0, 'markdown')
vim.treesitter.get_parser(0, 'markdown'):parse(true)
renderer.render { buf = vim.api.nvim_get_current_buf() }
assert(
  vim.wait(3000, function()
    local borders = 0
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, { 2, 0 }, { 2, -1 }, { details = true })) do
      for _, chunk in ipairs(mark[4].virt_text or {}) do
        if chunk[1] == '│' then borders = borders + 1 end
      end
    end
    return borders == 3
  end, 20),
  'Rendered body row must have exactly three borders for two cells, leaving the code pipe literal'
)

-- Verify <leader>ml toggles render-markdown's LaTeX state and persists it cleanly.
local latex_state_file = vim.fs.joinpath(vim.fn.stdpath 'state', 'markdown-latex-disabled')
local was_disabled = vim.uv.fs_stat(latex_state_file) ~= nil
local latex_ok, latex_err = pcall(function()
  local rm_state = require 'render-markdown.state'
  local buf = vim.api.nvim_get_current_buf()
  local initial = rm_state.config.latex.enabled
  local toggle = vim.fn.maparg('<leader>ml', 'n', false, true).callback
  assert(toggle, '<leader>ml must be mapped in Markdown buffers')
  toggle()
  assert(rm_state.config.latex.enabled == not initial, '<leader>ml must flip default LaTeX config')
  assert(rm_state.cache[buf] and rm_state.cache[buf].latex.enabled == not initial, '<leader>ml must flip cached buffer LaTeX config')
  assert((vim.uv.fs_stat(latex_state_file) ~= nil) == initial, '<leader>ml must persist LaTeX toggle state')
  toggle()
  assert(rm_state.config.latex.enabled == initial, 'Second <leader>ml must restore default LaTeX config')
  assert(rm_state.cache[buf].latex.enabled == initial, 'Second <leader>ml must restore cached buffer LaTeX config')
  assert((vim.uv.fs_stat(latex_state_file) ~= nil) == was_disabled, 'Second <leader>ml must restore persisted state')
end)
if was_disabled then
  vim.fn.mkdir(vim.fn.stdpath 'state', 'p')
  vim.fn.writefile({}, latex_state_file)
else
  vim.uv.fs_unlink(latex_state_file)
end
assert(latex_ok, latex_err)

vim.cmd 'enew!'
vim.bo.filetype = 'lua'
assert(vim.fn.maparg('<CR>', 'i'):find('bullets', 1, true) == nil, 'Bullets must not take over Enter in code buffers')
assert(vim.fn.maparg('<leader>mt', 'n') == '', 'Markdown shortcuts must stay buffer-local')
print 'Markdown plugin integration tests passed'
