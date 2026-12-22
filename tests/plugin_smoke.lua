-- Run with: nvim --headless -i NONE -n -c "luafile tests/plugin_smoke.lua" -c "qa!"
for _, module in ipairs { 'git-conflict', 'bqf', 'treesitter-context', 'illuminate', 'mini.sessions', 'mini.visits' } do
  assert(package.loaded[module], module .. ' must load during startup')
end
for _, module in ipairs { 'ibl', 'nvim-autopairs', 'neo-tree', 'luasnip.loaders.from_vscode' } do
  assert(package.loaded[module], module .. ' must load through the upstream integration module')
end
assert(#vim.api.nvim_get_autocmds { group = 'custom-config', event = 'PackChanged' } == 1, 'Molten build hook must be registered before plugins')
assert(#vim.api.nvim_get_runtime_file('rplugin/python3/molten', false) > 0, 'Molten must be discoverable before opening a notebook')
for _, module in ipairs { 'telescope', 'diffview', 'toggleterm', 'code_runner', 'render-markdown', 'quarto', 'spectre', 'yazi' } do
  assert(not package.loaded[module], module .. ' should wait for its first use')
end

for _, command in ipairs {
  ':Telescope',
  ':TodoTelescope',
  ':DiffviewOpen',
  ':DiffviewFileHistory',
  ':DiffviewClose',
  ':TSContext',
  ':IlluminateToggle',
  ':ToggleTerm',
  ':RunFile',
  ':JupyterSetup',
  ':JupyterNew',
  ':Yazi',
  ':UndotreeToggle',
  ':JavaHealth',
  ':JavaSetup',
} do
  assert(vim.fn.exists(command) == 2, command .. ' must be available')
end

for _, mapping in ipairs {
  '<leader>tC',
  '<leader>ti',
  '<leader>st',
  '<leader>sv',
  '<leader>ws',
  '<leader>wr',
  '<leader>wd',
  '<leader>y',
  '<leader>Y',
  '<leader>tu',
  '<leader>tS',
  '<leader>bo',
  '[b',
  ']b',
} do
  assert(vim.fn.maparg(mapping, 'n') ~= '', mapping .. ' must be mapped')
end
assert(vim.fn.maparg('<leader>bc', 'n') == '' and vim.fn.maparg('<leader>bC', 'n') == '')

vim.fn.setqflist({ { filename = vim.fn.getcwd() .. '/init.lua', lnum = 1, col = 1, text = 'probe' } }, 'r')
vim.cmd.copen()
assert(vim.bo.filetype == 'qf' and vim.fn.exists ':BqfToggle' == 2, 'bqf must attach to the Quickfix window')
vim.cmd.cclose()

vim.cmd.setfiletype 'lua'
assert(#(require('luasnip').get_snippets 'lua' or {}) > 0, 'friendly-snippets must provide Lua snippets')
vim.cmd.edit(vim.fn.tempname() .. '.qmd')
assert(vim.bo.filetype == 'quarto' and vim.b.slime_cell_delimiter == '```', 'The first Quarto file must run its ftplugin')
assert(require('otter.keeper').has_raft(vim.api.nvim_get_current_buf()), 'Otter must attach to the first Quarto file')

print 'Plugin smoke tests passed'
