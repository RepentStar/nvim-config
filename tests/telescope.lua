-- Run with: nvim --headless -u NONE -i NONE -n -l tests/telescope.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local path = vim.fn.tempname() .. '.txt'
local lines = {}
for index = 1, 60 do
  lines[index] = ('line %d target'):format(index)
end
vim.fn.writefile(lines, path)
vim.cmd.edit(vim.fn.fnameescape(path))

vim.wo.foldmethod = 'manual'
vim.cmd '20,30fold'
vim.api.nvim_win_set_cursor(0, { 5, 0 })

local selected = false
package.loaded['telescope.actions'] = {
  select_default = function(prompt_bufnr)
    assert(prompt_bufnr == 42, 'the picker buffer must be forwarded to Telescope')
    selected = true
  end,
}
package.loaded['telescope.actions.state'] = {
  get_selected_entry = function() return { filename = path, lnum = 25, col = 3 } end,
}

local mappings = {}
local attach = require('custom.telescope').grep_attach_mappings()
assert(attach(42, function(mode, lhs, rhs) mappings[mode .. lhs] = rhs end), 'default Telescope mappings must remain enabled')
assert(mappings['i<CR>'] == mappings['n<CR>'], 'insert and normal mode must use the same selection action')

mappings['i<CR>']()
vim.wait(1000, function() return vim.api.nvim_win_get_cursor(0)[1] == 25 end)

local cursor = vim.api.nvim_win_get_cursor(0)
assert(selected, 'the default Telescope selection must still run')
assert(cursor[1] == 25, 'grep selection must jump to the matching line')
assert(cursor[2] == 2, 'ripgrep column must be converted to a zero-based byte offset')
assert(vim.fn.foldclosed(25) == -1, 'a fold containing the grep match must be opened')

vim.fn.delete(path)
print 'telescope tests passed'
