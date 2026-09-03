-- mini.map ships with mini.nvim, which kickstart already installs.
local map = require 'mini.map'

map.setup {
  integrations = {
    map.gen_integration.builtin_search(),
    map.gen_integration.diagnostic {
      error = 'DiagnosticError',
      warn = 'DiagnosticWarn',
      info = 'DiagnosticInfo',
      hint = 'DiagnosticHint',
    },
    map.gen_integration.gitsigns(),
  },
  symbols = {
    encode = map.gen_encode_symbols.dot '4x2',
  },
  window = {
    side = 'right',
    width = 10,
    winblend = 25,
    show_integration_count = false,
  },
}

-- 快捷键（与 which-key 的 <leader>t Toggle 分组一致）
vim.keymap.set('n', '<leader>tm', map.toggle, { desc = '[T]oggle [M]ap' })
vim.keymap.set('n', '<leader>tF', map.toggle_focus, { desc = '[T]oggle map [F]ocus' }) -- tF：避开 terminal 的 tf
vim.keymap.set('n', '<leader>tr', map.refresh, { desc = '[T]oggle map [R]efresh' })
