-- Run with: nvim --headless -i NONE -n -c "luafile tests/plugin_smoke.lua" -c "qa!"
local modules = { 'diffview', 'bqf', 'treesitter-context', 'illuminate' }
for _, module in ipairs(modules) do
  assert(package.loaded[module], module .. ' must load during startup')
end

for _, command in ipairs { ':DiffviewOpen', ':DiffviewFileHistory', ':DiffviewClose', ':TSContext', ':IlluminateToggle' } do
  assert(vim.fn.exists(command) == 2, command .. ' must be available')
end

local context_mapping = vim.fn.maparg('<leader>tC', 'n')
assert(context_mapping:find('TSContext toggle', 1, true), 'context toggle must use the plugin command')
assert(vim.fn.maparg('<leader>ti', 'n'):find('IlluminateToggle', 1, true), 'illumination toggle must be mapped')

vim.fn.setqflist({ { filename = vim.fn.getcwd() .. '/init.lua', lnum = 1, col = 1, text = 'probe' } }, 'r')
vim.cmd.copen()
assert(vim.bo.filetype == 'qf' and vim.fn.exists ':BqfToggle' == 2, 'bqf must attach to the Quickfix window')
vim.cmd.cclose()

print 'Plugin smoke tests passed'
