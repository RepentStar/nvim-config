-- Keep the current syntax context visible while navigating long buffers.
local gh = require('custom.util').gh

vim.pack.add { gh 'nvim-treesitter/nvim-treesitter-context' }
require('treesitter-context').setup { max_lines = 3 }

vim.keymap.set('n', '<leader>tC', '<Cmd>TSContext toggle<CR>', { desc = '[T]oggle [C]ode context' })
