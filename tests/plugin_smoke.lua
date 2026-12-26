-- Run with: nvim --headless -i NONE -n -c "luafile tests/plugin_smoke.lua" -c "qa!"
for _, module in ipairs { 'mini.sessions', 'mini.visits' } do
  assert(package.loaded[module], module .. ' must load during startup')
end
assert(#vim.api.nvim_get_autocmds { group = 'custom-config', event = 'PackChanged' } == 1, 'Molten build hook must be registered before plugins')
assert(#vim.api.nvim_get_runtime_file('rplugin/python3/molten', false) > 0, 'Molten must be discoverable before opening a notebook')
for _, module in ipairs {
  'git-conflict',
  'bqf',
  'treesitter-context',
  'illuminate',
  'ibl',
  'nvim-autopairs',
  'neo-tree',
  'telescope',
  'diffview',
  'toggleterm',
  'code_runner',
  'render-markdown',
  'quarto',
  'grug-far',
  'yazi',
  'undotree',
} do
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
  ':Undotree',
  ':UndotreeToggle',
  ':GrugFar',
  ':Neotree',
  ':JavaHealth',
  ':JavaSetup',
} do
  assert(vim.fn.exists(command) == 2, command .. ' must be available')
end

for _, mapping in ipairs {
  '\\',
  '<leader>tC',
  '<leader>ti',
  '<leader>sR',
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
for _, prefix in ipairs { '', '2-', '3-', '4-' } do
  for _, mode in ipairs { 's', 'o', 'i', 'c' } do
    assert(vim.fn.maparg('<' .. prefix .. 'MiddleMouse>', mode) == '<Nop>', mode .. ': <' .. prefix .. 'MiddleMouse> paste must remain disabled')
  end
  for _, mode in ipairs { 'n', 'x' } do
    for _, event in ipairs { 'MiddleMouse', 'MiddleDrag', 'MiddleRelease' } do
      local key = '<' .. prefix .. event .. '>'
      local info = vim.fn.maparg(key, mode, false, true)
      assert(type(info.callback) == 'function' and info.expr == 1, mode .. ': ' .. key .. ' must be mapped as an expr callback')
    end
  end
end

-- Persistent cleanup macros must be characterwise (no trailing newline).
for _, reg in ipairs { 'l', 'd', 'm', 's' } do
  assert(vim.fn.getregtype(reg) == 'v', 'cleanup macro @' .. reg .. ' must be characterwise')
  assert(vim.fn.getreg(reg):sub(-1) == '\r', 'cleanup macro @' .. reg .. ' must end with <CR>')
end

vim.fn.setqflist({ { filename = vim.fn.getcwd() .. '/init.lua', lnum = 1, col = 1, text = 'probe' } }, 'r')
vim.cmd.copen()
assert(vim.bo.filetype == 'qf' and vim.fn.exists ':BqfToggle' == 2, 'bqf must attach to the Quickfix window')
vim.cmd.cclose()

vim.cmd.Undotree()
assert(package.loaded.undotree, 'built-in nvim.undotree must load on demand')
vim.wait(10)
vim.cmd.Undotree()

vim.api.nvim_exec_autocmds('BufReadPost', { buf = 0 })
for _, module in ipairs { 'ibl', 'illuminate', 'treesitter-context', 'git-conflict' } do
  assert(package.loaded[module], module .. ' must load on first file read')
end

assert(#(require('luasnip').get_snippets 'lua' or {}) == 0, 'friendly-snippets should wait for InsertEnter')
vim.api.nvim_exec_autocmds('InsertEnter', { buf = 0 })
assert(package.loaded['nvim-autopairs'], 'nvim-autopairs must load on first InsertEnter')
vim.cmd.setfiletype 'lua'
assert(#(require('luasnip').get_snippets 'lua' or {}) > 0, 'friendly-snippets must provide Lua snippets')

vim.cmd.edit(vim.fn.tempname() .. '.qmd')
assert(vim.bo.filetype == 'quarto' and vim.b.slime_cell_delimiter == '```', 'The first Quarto file must run its ftplugin')
assert(require('otter.keeper').has_raft(vim.api.nvim_get_current_buf()), 'Otter must attach to the first Quarto file')

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
vim.cmd.edit(vim.fn.fnameescape(dir))
local neotree_opened = vim.wait(1000, function()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == 'neo-tree' then return true end
  end
  return false
end)
assert(neotree_opened and package.loaded['neo-tree'], 'Opening a directory must lazy-load and display Neo-tree')
vim.fn.delete(dir, 'rf')

print 'Plugin smoke tests passed'
