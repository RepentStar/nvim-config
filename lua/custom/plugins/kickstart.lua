require 'kickstart.plugins.indent_line'
require 'kickstart.plugins.autopairs'
require 'kickstart.plugins.neo-tree'

vim.pack.add { require('custom.util').gh 'rafamadriz/friendly-snippets' }
require('luasnip.loaders.from_vscode').lazy_load()
