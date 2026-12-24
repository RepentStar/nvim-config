-- Project-wide search and replace via grug-far.nvim (uses ripgrep, no sed required).
local util = require 'custom.util'
local M = {}
local initialized = false

function M.setup()
  if initialized then return true end
  if vim.fn.executable 'rg' ~= 1 then
    vim.notify('grug-far.nvim requires rg in PATH', vim.log.levels.WARN)
    return false
  end

  pcall(vim.api.nvim_del_user_command, 'GrugFar')
  pcall(vim.api.nvim_del_user_command, 'GrugFarWithin')
  vim.pack.add { util.gh 'MagicDuck/grug-far.nvim' }
  require('grug-far').setup {}
  initialized = true
  return true
end

vim.keymap.set('n', '<leader>sR', function()
  if M.setup() then require('grug-far').open() end
end, { desc = '[S]earch and [R]eplace', silent = true })

vim.keymap.set('x', '<leader>sR', function()
  if M.setup() then require('grug-far').with_visual_selection() end
end, { desc = '[S]earch and [R]eplace selection', silent = true })

for _, name in ipairs { 'GrugFar', 'GrugFarWithin' } do
  vim.api.nvim_create_user_command(name, function(opts)
    if M.setup() then util.forward_command(opts) end
  end, { nargs = '*', range = true, desc = 'Project-wide search and replace (lazy)' })
end

require('which-key').add { { '<leader>sR', desc = '[S]earch and [R]eplace', mode = { 'n', 'x' } } }

return M
