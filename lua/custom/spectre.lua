-- nvim-spectre: project-wide search & replace
-- Requires: ripgrep (rg), sed
-- plenary.nvim is usually already present in kickstart; listed here for safety.

vim.pack.add {
  'https://github.com/nvim-lua/plenary.nvim',
  'https://github.com/nvim-pack/nvim-spectre',
}

require('spectre').setup {
  open_cmd = 'vnew',
  live_update = true,
  is_insert_mode = true,
  default = {
    find = {
      cmd = 'rg',
      options = {},
    },
    replace = {
      cmd = 'sed',
    },
  },
}

local map = vim.keymap.set
local opts = { noremap = true, silent = true }

-- Open Spectre (cwd / project)
map('n', '<leader>sR', function() require('spectre').open() end, vim.tbl_extend('force', opts, { desc = '[S]earch and [R]eplace' }))

require('which-key').add { { '<leader>sR', desc = '[S]earch and [R]eplace' } }
