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

-- Verify process exit in a separate Neovim instance.
local exit_command = vim.env.NVIM_QUIT_EXIT_COMMAND
if exit_command then
  vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved work' })
  if not exit_command:find('!', 1, true) then
    enter(exit_command)
    assert(vim.bo.modified, 'the last unsaved buffer must survive a failed quit')
    vim.bo.modified = false
  end
  enter(exit_command)
  error(exit_command .. ' must exit when only the current listed buffer remains')
end

local function check(command, force, layout)
  local other = vim.api.nvim_get_current_buf()
  local current = vim.api.nvim_create_buf(true, false)
  local win
  if layout == 'float' then
    win = vim.api.nvim_open_win(current, true, { relative = 'editor', row = 1, col = 1, width = 40, height = 10 })
  else
    if layout == 'split' then vim.cmd.vsplit() end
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
  assert(vim.api.nvim_get_current_win() == win, command .. ' must keep the current window')
  assert(vim.bo[other].buflisted, command .. ' must preserve other buffers')
  assert(vim.api.nvim_get_current_buf() == other, command .. ' must return to the alternate buffer')
  if layout ~= 'single' then vim.api.nvim_win_close(win, true) end
end

for _, layout in ipairs { 'single', 'split', 'float' } do
  check('q', false, layout)
  check('Q', false, layout)
  check('q!', true, layout)
  check('Q!', true, layout)
end

-- With a single buffer shared across splits, use native window closing.
local shared = vim.api.nvim_get_current_buf()
local first_win = vim.api.nvim_get_current_win()
vim.cmd.vsplit()
local shared_win = vim.api.nvim_get_current_win()
enter 'q'
assert(not vim.api.nvim_win_is_valid(shared_win), 'q must close the current split when only one buffer remains')
assert(vim.api.nvim_win_get_buf(first_win) == shared, 'q must preserve the buffer in the other split')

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
assert(vim.api.nvim_win_is_valid(term_win), 'q must keep the terminal window')
assert(not vim.api.nvim_buf_is_valid(term_buf) or not vim.api.nvim_buf_is_loaded(term_buf), 'q must delete the terminal buffer')
assert(vim.fn.jobwait({ job }, 1000)[1] ~= -1, 'q must stop the terminal job')

for _, command in ipairs { 'q', 'Q', 'q!', 'Q!' } do
  local result = vim
    .system({ vim.v.progpath, '--headless', '-u', 'NONE', '-i', 'NONE', '-n', '-l', 'tests/quit.lua' }, {
      env = { NVIM_QUIT_EXIT_COMMAND = command },
      text = true,
    })
    :wait(10000)
  assert(result.code == 0, 'last-buffer quit failed (' .. command .. '): ' .. (result.stderr or ''))
end

print 'quit command tests passed'
