-- 内置终端 shell 设置 + toggleterm.nvim

require('custom.platform.shell').setup()

vim.pack.add { require('custom.util').gh 'akinsho/toggleterm.nvim' }

require('toggleterm').setup {
  direction = 'float',
  start_in_insert = true,
  insert_mappings = true,
  terminal_mappings = true,
  persist_size = true,
  -- code_runner 使用 ToggleTerm 承载一次性命令；自动关闭会让输出在
  -- Python/PowerShell 等命令结束后瞬间消失，看起来像“没有运行”。
  close_on_exit = false,
  shell = vim.o.shell,
  float_opts = {
    border = 'curved',
    width = function() return math.floor(vim.o.columns * 0.85) end,
    height = function() return math.floor(vim.o.lines * 0.8) end,
  },
}

vim.keymap.set('n', '<leader>tf', '<cmd>ToggleTerm direction=float<CR>', { desc = '[T]oggle term [F]loat' })
vim.keymap.set('n', '<leader>th', '<cmd>ToggleTerm direction=horizontal<CR>', { desc = '[T]oggle term horizontal' })
vim.keymap.set('n', '<leader>tv', '<cmd>ToggleTerm direction=vertical size=80<CR>', { desc = '[T]oggle term [V]ertical' })
