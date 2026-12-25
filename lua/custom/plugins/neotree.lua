-- Neo-tree file explorer with lazy loading for `\` / `:Neotree` and
-- automatic activation when editing a directory (`nvim .`, `:edit <dir>`).
-- https://github.com/nvim-neo-tree/neo-tree.nvim

local util = require 'custom.util'
local M = {}

-- Disable Neovim's built-in directory buffer and netrw so Neo-tree owns
-- directory buffers both on startup (`nvim .`) and during `:edit <dir>`.
vim.g.loaded_nvim_dir_plugin = 1
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

local initialized = false
function M.setup()
  if initialized then return end
  initialized = true
  pcall(vim.api.nvim_del_user_command, 'Neotree')
  pcall(vim.api.nvim_clear_autocmds, { group = 'nvim.dir' })

  vim.pack.add {
    { src = util.gh 'nvim-neo-tree/neo-tree.nvim', version = vim.version.range '*' },
    util.gh 'nvim-lua/plenary.nvim',
    util.gh 'MunifTanjim/nui.nvim',
  }

  vim.keymap.set('n', '\\', '<Cmd>Neotree reveal<CR>', { desc = 'NeoTree reveal', silent = true })

  require('neo-tree').setup {
    filesystem = {
      window = {
        width = '24%',
        mappings = {
          ['\\'] = 'close_window',
        },
      },
    },
  }
end

local function is_directory_buffer(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return false end
  local path = vim.api.nvim_buf_get_name(buf)
  if path == '' then return false end
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == 'directory'
end

local function open_directory(buf)
  if initialized then return true end
  if buf ~= vim.api.nvim_get_current_buf() or not is_directory_buffer(buf) then return false end
  M.setup()
  require('neo-tree.setup.netrw').hijack()
  return true
end

vim.api.nvim_create_autocmd('BufEnter', {
  group = vim.api.nvim_create_augroup('custom-neotree-lazy', { clear = true }),
  desc = 'Lazy-load Neo-tree when editing a directory',
  callback = function(args)
    if open_directory(args.buf) then return true end
  end,
})

vim.keymap.set('n', '\\', function()
  M.setup()
  vim.cmd 'Neotree reveal'
end, { desc = 'NeoTree reveal', silent = true })

vim.api.nvim_create_user_command('Neotree', function(opts)
  M.setup()
  util.forward_command(opts)
end, { nargs = '*', desc = 'Neo-tree (lazy)' })

open_directory(vim.api.nvim_get_current_buf())

return M
