-- nvim --headless -u NONE -i NONE -n -l tests/shell.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local has = vim.fn.has
vim.fn.has = function(name) return name == 'win32' and 0 or has(name) end
local executable = vim.fn.executable
vim.fn.executable = function(path) return path == '/missing/bash' and 0 or 1 end
local shell = require 'custom.platform.shell'

for _, path in ipairs { '/bin/sh', '/bin/bash', '/usr/bin/zsh', '/bin/dash', '/usr/bin/ksh' } do
  vim.o.shell = path
  shell.setup()
  assert(vim.o.shell == path, 'Preserve an available POSIX shell')
end
for _, path in ipairs { '/usr/bin/fish', '/usr/bin/nu', '/bin/csh', '/missing/bash' } do
  vim.o.shell = path
  vim.o.shellcmdflag = 'incompatible'
  shell.setup()
  assert(vim.o.shell == '/bin/sh' and vim.o.shellcmdflag == '-c', 'Fall back to a working POSIX shell')
end

-- Linux must never probe or launch Weasel, even when Windows paths exist.
vim.fn.glob = function() error 'Linux must not search for WeaselServer.exe' end
local rime = require 'custom.platform.rime'
assert(not rime.status().enabled)
assert(#vim.api.nvim_get_autocmds { group = 'RimeImeAutoSwitch' } == 0)
vim.fn.has, vim.fn.executable = has, executable
print 'Linux shell and platform tests passed'
