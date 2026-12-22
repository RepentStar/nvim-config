-- Run with: nvim --headless -u NONE -i NONE -n -l tests/quit.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
package.loaded['which-key'] = { add = function() end }
require 'custom.keymaps'

local function enter(command)
  local keys = vim.api.nvim_replace_termcodes(':' .. command .. '<CR>', true, false, true)
  vim.api.nvim_feedkeys(keys, 'xt', false)
end

-- Verify process exit in a separate Neovim instance.
local exit_command = vim.env.NVIM_QUIT_EXIT_COMMAND
if exit_command then
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'unsaved work' })
  if not exit_command:find('!', 1, true) then
    enter(exit_command)
    assert(vim.bo.modified, 'the last unsaved buffer must survive a failed quit')
    vim.bo.modified = false
  end
  enter(exit_command)
  error(exit_command .. ' must exit from the last window')
end

local function check(command, layout)
  local other = vim.api.nvim_get_current_buf()
  local other_win = vim.api.nvim_get_current_win()
  local current = vim.api.nvim_create_buf(true, false)
  local win
  if layout == 'float' then
    win = vim.api.nvim_open_win(current, true, { relative = 'editor', row = 1, col = 1, width = 40, height = 10 })
  else
    vim.cmd.vsplit()
    win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_buf(win, current)
  end
  vim.api.nvim_buf_set_lines(current, 0, -1, false, { 'unsaved work' })
  vim.bo[current].modified = false

  enter(command)
  assert(not vim.api.nvim_win_is_valid(win), command .. ' must close the current window')
  assert(vim.api.nvim_get_current_win() == other_win, command .. ' must return to the previous window')
  assert(vim.api.nvim_get_current_buf() == other, command .. ' must restore the previous buffer')
end

for _, layout in ipairs { 'split', 'float' } do
  check('q', layout)
  check('Q', layout)
  check('q!', layout)
  check('Q!', layout)
end

-- Diagnostic location lists use the same window-closing behavior.
for _, command in ipairs { 'q', 'Q', 'q!', 'Q!' } do
  local source_win = vim.api.nvim_get_current_win()
  vim.fn.setloclist(0, { { bufnr = vim.api.nvim_get_current_buf(), lnum = 1, col = 1, text = 'diagnostic' } }, 'r')
  vim.cmd.lopen()
  local diagnostic_win = vim.api.nvim_get_current_win()
  assert(diagnostic_win ~= source_win, command .. ' test requires a location-list window')
  enter(command)
  assert(not vim.api.nvim_win_is_valid(diagnostic_win), command .. ' must close the diagnostic window')
  assert(vim.api.nvim_get_current_win() == source_win, command .. ' must return to the source window')
end

-- With a single buffer shared across splits, preserve its other window.
local shared = vim.api.nvim_get_current_buf()
local first_win = vim.api.nvim_get_current_win()
vim.cmd.vsplit()
local shared_win = vim.api.nvim_get_current_win()
enter 'q'
assert(not vim.api.nvim_win_is_valid(shared_win), 'q must close the current split')
assert(vim.api.nvim_win_is_valid(first_win), 'q must preserve the other split')
assert(vim.api.nvim_win_get_buf(first_win) == shared, 'q must preserve the shared buffer')

for _, command in ipairs { 'q', 'Q', 'q!', 'Q!' } do
  local result = vim
    .system({ vim.v.progpath, '--headless', '-u', 'NONE', '-i', 'NONE', '-n', '-l', 'tests/quit.lua' }, {
      env = { NVIM_QUIT_EXIT_COMMAND = command },
      text = true,
    })
    :wait(10000)
  assert(result.code == 0, 'last-window quit failed (' .. command .. '): ' .. (result.stderr or ''))
end

print 'quit command tests passed'
