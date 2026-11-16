-- Run with: nvim --headless -u NONE -i NONE -n -l tests/quit.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/mini.nvim')
package.loaded['which-key'] = { add = function() end }
require 'custom.keymaps'
require 'custom.plugins.buffers'

local function enter(command)
  local keys = vim.api.nvim_replace_termcodes(':' .. command .. '<CR>', true, false, true)
  vim.api.nvim_feedkeys(keys, 'xt', false)
end

-- Exercise actual process exit in a child so the remaining tests can run.
local exit_case = vim.env.NVIM_QUIT_EXIT_CASE
if exit_case then
  local current = vim.api.nvim_get_current_buf()
  local hidden = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_buf_set_lines(hidden, 0, -1, false, { 'hidden unsaved work' })
  if exit_case == 'hidden' then
    enter('q')
    assert(vim.api.nvim_buf_is_loaded(hidden) and vim.bo[hidden].modified, 'q must preserve hidden unsaved work')
    assert(vim.api.nvim_buf_is_valid(current), 'a failed quit must not delete the original buffer')
  elseif exit_case == 'force' then
    vim.api.nvim_buf_set_lines(current, 0, -1, false, { 'current unsaved work' })
  end
  vim.bo[hidden].modified = false
  enter(exit_case == 'force' and 'q!' or 'q')
  error('q must exit at the last normal window, even with hidden buffers')
end

local function check(command, force, floating)
  local other = vim.api.nvim_get_current_buf()
  local current = vim.api.nvim_create_buf(true, false)
  local win
  if floating then
    win = vim.api.nvim_open_win(current, true, { relative = 'editor', row = 1, col = 1, width = 40, height = 10 })
  else
    vim.cmd.vsplit()
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, current)
  end
  vim.api.nvim_buf_set_lines(current, 0, -1, false, { 'unsaved work' })

  if not force then
    enter(command)
    assert(vim.api.nvim_get_current_buf() == current, command .. ' must keep an unsaved buffer')
    assert(vim.api.nvim_win_is_valid(win), command .. ' must keep the window on failure')
    assert(vim.bo[current].modified, command .. ' must preserve unsaved changes')
    vim.bo[current].modified = false
  end

  enter(command)
  assert(vim.api.nvim_get_current_buf() ~= current, command .. ' must leave the current buffer')
  assert(not vim.api.nvim_buf_is_valid(current) or not vim.bo[current].buflisted, command .. ' must delete the current buffer')
  assert(not vim.api.nvim_win_is_valid(win), command .. ' must close the current window')
  assert(vim.bo[other].buflisted, command .. ' must preserve other buffers')
end

for _, floating in ipairs { false, true } do
  check('q', false, floating)
  check('Q', false, floating)
  check('q!', true, floating)
  check('Q!', true, floating)
end

-- Deleting a buffer shared by splits must leave the other window usable.
local shared = vim.api.nvim_get_current_buf()
vim.cmd.vsplit()
local shared_win = vim.api.nvim_get_current_win()
enter('q')
assert(not vim.api.nvim_win_is_valid(shared_win), 'q must close its window when the buffer is shared')
assert(not vim.bo[shared].buflisted, 'q must delete a shared buffer')
assert(vim.api.nvim_win_is_valid(vim.api.nvim_get_current_win()), 'q must preserve the other editing window')

vim.opt.rtp:append(vim.fn.stdpath 'data' .. '/site/pack/core/opt/toggleterm.nvim')
require('toggleterm').setup {
  direction = 'float',
  start_in_insert = false,
  close_on_exit = false,
  shell = vim.fn.has 'win32' == 1 and 'cmd.exe' or 'sh',
}
local term = require('toggleterm.terminal').Terminal:new {
  cmd = vim.fn.has 'win32' == 1 and 'powershell.exe -NoLogo -NoProfile -Command "Start-Sleep -Seconds 60"' or 'sleep 60',
  direction = 'float',
}
term:open()
vim.wait(30, function() return false end)
vim.cmd.stopinsert()
local term_win, term_buf, job = term.window, term.bufnr, term.job_id
assert(vim.fn.jobwait({ job }, 0)[1] == -1, 'terminal job must be running before q')
vim.cmd.Q()
assert(not vim.api.nvim_win_is_valid(term_win), 'q must close the terminal float')
assert(not vim.api.nvim_buf_is_valid(term_buf) or not vim.api.nvim_buf_is_loaded(term_buf), 'q must delete the terminal buffer')
assert(vim.fn.jobwait({ job }, 1000)[1] ~= -1, 'q must stop the terminal job')

for _, case in ipairs { 'clean', 'hidden', 'force' } do
  local result = vim.system({ vim.v.progpath, '--headless', '-u', 'NONE', '-i', 'NONE', '-n', '-l', 'tests/quit.lua' }, {
    env = { NVIM_QUIT_EXIT_CASE = case },
    text = true,
  }):wait(10000)
  assert(result.code == 0, 'last-window quit failed (' .. case .. '): ' .. (result.stderr or ''))
end
print 'quit command tests passed'
