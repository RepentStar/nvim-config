-- lua/custom/terminal.lua
-- 内置终端 shell 设置 + toggleterm.nvim

if vim.fn.has 'win32' == 1 then
  local shell = vim.fn.executable 'pwsh' == 1 and 'pwsh' or 'powershell'
  vim.opt.shell = shell
  vim.opt.shellcmdflag =
    '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command [Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.Encoding]::UTF8;'
  vim.opt.shellredir = '-RedirectStandardOutput %s -NoNewWindow -Wait'
  vim.opt.shellpipe = '2>&1 | Out-File -Encoding UTF8 %s; exit $LastExitCode'
  vim.opt.shellquote = ''
  vim.opt.shellxquote = ''
end

vim.pack.add { 'https://github.com/akinsho/toggleterm.nvim' }

require('toggleterm').setup {
  open_mapping = [[<c-t>]],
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
