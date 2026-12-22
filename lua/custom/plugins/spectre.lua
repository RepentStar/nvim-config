local gh = require('custom.util').gh

local initialized = false
local function initialize()
  if initialized then return true end
  local missing = {}
  for _, command in ipairs { 'rg', 'sed' } do
    if vim.fn.executable(command) ~= 1 then missing[#missing + 1] = command end
  end
  if #missing > 0 then
    vim.notify('nvim-spectre requires these commands in PATH: ' .. table.concat(missing, ', '), vim.log.levels.WARN)
    return false
  end

  pcall(vim.api.nvim_del_user_command, 'Spectre')
  vim.pack.add { gh 'nvim-lua/plenary.nvim', gh 'nvim-pack/nvim-spectre' }
  require('spectre').setup {
    open_cmd = 'vnew',
    live_update = true,
    is_insert_mode = true,
    default = {
      find = { cmd = 'rg', options = {} },
      replace = { cmd = 'sed' },
    },
  }
  initialized = true
  return true
end

vim.keymap.set('n', '<leader>sR', function()
  if initialize() then require('spectre').open() end
end, { desc = '[S]earch and [R]eplace', silent = true })

vim.api.nvim_create_user_command('Spectre', function(opts)
  if initialize() then vim.cmd { cmd = 'Spectre', args = opts.fargs } end
end, { nargs = '*', desc = 'Project-wide search and replace' })
require('which-key').add { { '<leader>sR', desc = '[S]earch and [R]eplace' } }
