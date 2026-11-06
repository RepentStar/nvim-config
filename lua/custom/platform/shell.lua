-- Keep generated runner/build commands compatible with the configured shell.
local M = {}

function M.setup()
  if vim.fn.has 'win32' == 1 then
    vim.opt.shell = vim.fn.executable 'pwsh' == 1 and 'pwsh' or 'powershell'
    -- :! displays output as text, so suppress PowerShell 7's ANSI formatting.
    -- Windows PowerShell and older pwsh versions do not provide $PSStyle.
    vim.opt.shellcmdflag =
      [[-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -Command [Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.Encoding]::UTF8; if ($PSStyle) { $PSStyle.OutputRendering = 'PlainText' };]]
    -- Backtick expansion and :! redirection append this to the command directly.
    vim.opt.shellredir = '2>&1 | Out-File -Encoding UTF8 %s; exit $LastExitCode'
    vim.opt.shellpipe = '2>&1 | Out-File -Encoding UTF8 %s; exit $LastExitCode'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = ''
  else
    -- $SHELL may be fish, nu or csh; generated commands use POSIX syntax.
    -- Preserve sh/bash/zsh and other Bourne-compatible shells when available.
    local shell = vim.fs.basename(vim.o.shell)
    if not vim.tbl_contains({ 'sh', 'bash', 'zsh', 'dash', 'ksh' }, shell) or vim.fn.executable(vim.o.shell) ~= 1 then
      vim.opt.shell = '/bin/sh'
      vim.opt.shellcmdflag = '-c'
      vim.opt.shellredir = '>%s 2>&1'
      vim.opt.shellpipe = '2>&1| tee'
      vim.opt.shellquote = ''
      vim.opt.shellxquote = ''
    end
  end
end

return M
