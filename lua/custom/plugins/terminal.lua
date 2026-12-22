local util = require 'custom.util'
local M = {}
local initialized = false
local commands = {
  ToggleTerm = { nargs = '*', count = true, desc = 'Toggle terminal' },
  TermExec = { nargs = '*', count = true },
  TermNew = { nargs = '*', count = true },
  TermSelect = { bang = true },
  ToggleTermToggleAll = { bang = true },
  ToggleTermSendVisualLines = { nargs = '?', range = true },
  ToggleTermSendVisualSelection = { nargs = '?', range = true },
  ToggleTermSendCurrentLine = { nargs = '?' },
  ToggleTermSetName = { nargs = '?', count = true },
}

function M.setup()
  if initialized then return end
  vim.pack.add { util.gh 'akinsho/toggleterm.nvim' }

  require('toggleterm').setup {
    direction = 'float',
    start_in_insert = true,
    insert_mappings = true,
    terminal_mappings = true,
    persist_size = true,
    close_on_exit = false,
    shell = vim.o.shell,
    float_opts = {
      border = 'curved',
      width = function() return math.floor(vim.o.columns * 0.85) end,
      height = function() return math.floor(vim.o.lines * 0.8) end,
    },
  }
  initialized = true
end

local function toggle(args)
  M.setup()
  vim.cmd.ToggleTerm { args = args }
end

vim.keymap.set('n', '<leader>tf', function() toggle { 'direction=float' } end, { desc = '[T]oggle term [F]loat' })
vim.keymap.set('n', '<leader>th', function() toggle { 'direction=horizontal' } end, { desc = '[T]oggle term horizontal' })
vim.keymap.set('n', '<leader>tv', function() toggle { 'direction=vertical', 'size=80' } end, { desc = '[T]oggle term [V]ertical' })

for name, spec in pairs(commands) do
  vim.api.nvim_create_user_command(name, function(opts)
    M.setup()
    util.forward_command(opts)
  end, spec)
end

return M
