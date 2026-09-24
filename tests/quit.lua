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

local function check(command, force)
  local other = vim.api.nvim_create_buf(true, false)
  local current = vim.api.nvim_create_buf(true, false)
  vim.api.nvim_set_current_buf(current)
  vim.api.nvim_buf_set_lines(current, 0, -1, false, { 'unsaved work' })

  if not force then
    enter(command)
    assert(vim.api.nvim_get_current_buf() == current, command .. ' must keep an unsaved buffer')
    assert(vim.bo[current].modified, command .. ' must preserve unsaved changes')
    vim.bo[current].modified = false
  end

  enter(command)
  assert(vim.api.nvim_get_current_buf() ~= current, command .. ' must leave the current buffer')
  assert(not vim.bo[current].buflisted, command .. ' must delete the current buffer')
  assert(vim.bo[other].buflisted, command .. ' must preserve other buffers')
  vim.api.nvim_buf_delete(other, { force = true })
end

check('q', false)
check('Q', false)
check('q!', true)
check('Q!', true)
print 'quit command tests passed'
