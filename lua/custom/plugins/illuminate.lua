-- Highlight other references to the word under the cursor.
local gh = require('custom.util').gh

vim.pack.add { gh 'RRethy/vim-illuminate' }
require('illuminate').configure {
  delay = 250,
  min_count_to_highlight = 2,
  filetypes_denylist = { 'dirbuf', 'dirvish', 'fugitive', 'neo-tree', 'TelescopePrompt', 'qf', 'help', 'DiffviewFiles', 'DiffviewFileHistory' },
}

vim.keymap.set('n', '<leader>ti', '<Cmd>IlluminateToggle<CR>', { desc = '[T]oggle reference [I]llumination' })
