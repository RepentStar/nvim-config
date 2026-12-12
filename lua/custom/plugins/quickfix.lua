-- Quickfix list preview and filtering.
local gh = require('custom.util').gh

vim.pack.add { gh 'kevinhwang91/nvim-bqf' }
require('bqf').setup {}
