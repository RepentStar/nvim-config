-- Run on Windows with gcc available:
-- nvim --headless -u NONE -i NONE -n -l tests/runner.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
assert(vim.fn.has 'win32' == 1)
assert(vim.fn.executable 'gcc' == 1, 'gcc is required for the runner integration test')
local options, project_command
vim.pack.add = function() end
package.loaded.code_runner = { setup = function(opts) options = opts end }
package.loaded['which-key'] = { add = function() end }
package.loaded.toggleterm = { setup = function() end, exec = function(command) project_command = command end }
package.loaded['custom.java'] = { find_runtime = function() return { executable = [[C:\jdk path\bin\java.exe]] } end }
local root = vim.fn.tempname() .. " space ' dollar$"
vim.fn.mkdir(root, 'p')
local old_temp = vim.env.TEMP
vim.env.TEMP = root
local ok, err = xpcall(function()
  require('custom.platform.shell').setup()
  require 'custom.plugins.terminal'
  require('custom.plugins.runner').setup()
  assert(options.filetype.ps1 == vim.o.shell .. ' -NoProfile -File')
  assert(options.filetype.java() == [[& "C:\jdk path\bin\java.exe"]])
  local source = root .. '/hello.c'
  vim.fn.writefile({ '#include <stdio.h>', 'int main(void) { puts("RUNNER_OK"); return 0; }' }, source)
  vim.cmd.edit(source)
  local command = options.filetype.c()
  vim.fn.writefile({}, root .. '/CMakeLists.txt')
  vim.fn.maparg('\\rp', 'n', false, true).callback()
  assert(project_command)
  for _, shell in ipairs { 'pwsh', 'powershell' } do
    assert(vim.fn.executable(shell) == 1, shell .. ' is required')
    local result = vim.system({ shell, '-NoProfile', '-NonInteractive', '-Command', command }, { text = true }):wait(20000)
    assert(result.code == 0 and result.stdout:find('RUNNER_OK', 1, true), vim.inspect(result))
    -- The previous executable remains present; a compile error must not run it.
    vim.fn.writefile({ 'this is not valid C' }, source)
    result = vim.system({ shell, '-NoProfile', '-NonInteractive', '-Command', command }, { text = true }):wait(20000)
    assert(not result.stdout:find('RUNNER_OK', 1, true), 'Ran stale executable after compiler failure')
    assert(result.stderr ~= '', 'Expected compiler diagnostic')
    vim.fn.writefile({ '#include <stdio.h>', 'int main(void) { puts("RUNNER_OK"); return 0; }' }, source)
    for _, code in ipairs { 0, 1 } do
      local fake_cmake = ('function cmake { if ($args[0] -eq "-S") { $global:LASTEXITCODE = %d } else { Write-Output "BUILD_OK" } }; '):format(code)
      result = vim.system({ shell, '-NoProfile', '-NonInteractive', '-Command', fake_cmake .. project_command }, { text = true }):wait(20000)
      assert((result.stdout:find('BUILD_OK', 1, true) ~= nil) == (code == 0), vim.inspect(result))
    end
  end
  -- MATLAB：路径覆盖两层引号转义；定时关闭 figure，验证 runner 等到关闭后才继续。
  vim.fn.writefile({
    "disp('RUNNER_OK')",
    'nvim_test_figure = figure;',
    "nvim_test_timer = timer('StartDelay', 1, 'TimerFcn', @(~,~) close(nvim_test_figure));",
    'start(nvim_test_timer);',
  }, root .. '/hello.m')
  vim.cmd.edit(root .. '/hello.m')
  local matlab_command = options.filetype.matlab()
  assert(matlab_command:find 'matlab %-batch' and matlab_command:find 'waitfor' and matlab_command:find '# %$file', matlab_command)
  if vim.fn.executable 'matlab' == 1 then
    local check = matlab_command:gsub("' # %$file$", ";assert(~isgraphics(nvim_test_figure));disp(''RUNNER_DONE'')' # $file")
    assert(check ~= matlab_command, 'Failed to append the MATLAB post-wait assertion')
    local result = vim.system({ 'pwsh', '-NoProfile', '-NonInteractive', '-Command', check }, { text = true }):wait(120000)
    assert(result.code == 0 and result.stdout:find('RUNNER_OK', 1, true) and result.stdout:find('RUNNER_DONE', 1, true), vim.inspect(result))
  end
  -- Simulate a machine without pwsh and verify the script runner follows the fallback.
  local executable = vim.fn.executable
  vim.fn.executable = function(name) return name == 'pwsh' and 0 or executable(name) end
  package.loaded['custom.plugins.terminal'] = nil
  package.loaded['custom.plugins.runner'] = nil
  require('custom.platform.shell').setup()
  require 'custom.plugins.terminal'
  require('custom.plugins.runner').setup()
  vim.fn.executable = executable
  assert(vim.o.shell == 'powershell')
  assert(options.filetype.ps1 == 'powershell -NoProfile -File')
end, debug.traceback)
vim.env.TEMP = old_temp
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'PowerShell 5/7 runner integration tests passed'
