-- Run with: nvim --headless -u NONE -i NONE -n -l tests/history_restart.lua
local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')
local init = root .. '/init.lua'
local path = root .. '/file.txt'
local other = root .. '/other.txt'
local lines = {}
for index = 1, 100 do
  lines[index] = 'line ' .. index
end
vim.fn.writefile(lines, path)
vim.fn.writefile(lines, other)
vim.fn.writefile({
  ('vim.opt.rtp:prepend(%q)'):format(vim.fn.getcwd()),
  ('vim.opt.viewdir = %q'):format(root .. '/view'),
  'vim.g.custom_view_allow_temp = true',
  "require 'custom.autocmds'",
}, init)

local function run(commands)
  local argv = { vim.v.progpath, '--headless', '-u', init, '-i', root .. '/history.shada', '-n', path }
  for _, command in ipairs(commands) do
    vim.list_extend(argv, { '-c', command })
  end
  local result = vim.system(argv, { text = true }):wait(15000)
  assert(result and result.code == 0, result and result.stderr or 'child Neovim timed out')
  assert(not result.stderr:find('E5113', 1, true), result.stderr)
end

run { 'lua vim.api.nvim_win_set_cursor(0, {60, 3}); vim.fn.winrestview {topline = 50}', 'qall' }
run {
  "lua assert(vim.api.nvim_win_get_cursor(0)[1] == 60, 'restart must restore the cursor'); assert(vim.api.nvim_win_get_cursor(0)[2] == 3, 'restart must restore the column')",
  'qall',
}

run {
  'lua vim.api.nvim_win_set_cursor(0, {70, 2})',
  'vsplit ' .. vim.fn.fnameescape(other),
  'lua vim.api.nvim_win_set_cursor(0, {30, 1})',
  'qall',
}
run {
  "lua assert(vim.api.nvim_win_get_cursor(0)[1] == 70, 'exit must save non-current windows too')",
  'qall',
}

vim.fn.delete(root, 'rf')
print 'history restart tests passed'
