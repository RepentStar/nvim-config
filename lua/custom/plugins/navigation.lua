local gh = require('custom.util').gh

local initialized = false
local function initialize_yazi()
  if initialized then return true end
  if vim.fn.executable 'yazi' ~= 1 then
    vim.notify('Yazi executable was not found in PATH', vim.log.levels.ERROR)
    return false
  end

  pcall(vim.api.nvim_del_user_command, 'Yazi')
  vim.pack.add { { src = gh 'mikavilpas/yazi.nvim', version = vim.version.range '*' } }
  require('yazi').setup {
    open_for_directories = false,
    keymaps = { show_help = '<f1>' },
  }
  initialized = true
  return true
end

local function open_yazi(cwd)
  if not initialize_yazi() then return end
  require('yazi').yazi(nil, cwd and vim.fn.getcwd() or nil)
end

vim.keymap.set('n', '<leader>y', function() open_yazi(false) end, { desc = 'Open Yazi at current file' })
vim.keymap.set('n', '<leader>Y', function() open_yazi(true) end, { desc = 'Open Yazi at cwd' })
vim.api.nvim_create_user_command('Yazi', function(opts)
  if initialize_yazi() then vim.cmd { cmd = 'Yazi', args = opts.fargs } end
end, { nargs = '*', desc = 'Open Yazi' })

require('mini.visits').setup()
vim.keymap.set('n', '<leader>sv', function() require('mini.visits').select_path() end, { desc = '[S]earch [V]isited paths' })
