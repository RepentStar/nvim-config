-- nvim --headless -u NONE -i NONE -n -l tests/runner_posix.lua
-- On Windows, uses sh from PATH to exercise POSIX commands (not a Linux runtime).
vim.opt.rtp:prepend(vim.fn.getcwd())
local windows = vim.fn.has 'win32' == 1
if windows then
  vim.opt.shellslash = true
  local has = vim.fn.has
  vim.fn.has = function(name) return name == 'win32' and 0 or has(name) end
end
vim.o.shell = 'sh'
assert(vim.fn.executable 'sh' == 1 and vim.fn.executable 'gcc' == 1 and vim.fn.executable 'g++' == 1)

local options, project_command
vim.pack.add = function() end
package.loaded.code_runner = { setup = function(opts) options = opts end }
package.loaded['which-key'] = { add = function() end }
package.loaded.toggleterm = { setup = function() end, exec = function(command) project_command = command end }
require 'custom.plugins.terminal'
require('custom.plugins.runner').setup()

local root = vim.fn.tempname() .. " space ' dollar$"
vim.fn.mkdir(root, 'p')
local function run(command) return vim.system({ 'sh', '-c', command }, { text = true }):wait(30000) end
local original_tempname = vim.fn.tempname
-- A temporary directory may itself contain spaces and shell metacharacters.
local next_output = 0
vim.fn.tempname = function()
  next_output = next_output + 1
  return vim.fs.joinpath(root, 'output ' .. next_output)
end
local languages = {
  { ft = 'c', text = '#include <stdio.h>\nint main(int argc, char **argv) { if (argc != 1) return 1; puts("RUNNER_OK"); return 0; }' },
  {
    ft = 'cpp',
    text = '#include <stdio.h>\nint main(int argc, char **argv) { auto ok = [](int n) { return n == 1; }; if (!ok(argc)) return 1; puts("RUNNER_OK"); }',
  },
}
if vim.fn.executable 'rustc' == 1 then
  languages[#languages + 1] = { ft = 'rust', text = 'fn main() { assert_eq!(std::env::args().count(), 1); println!("RUNNER_OK"); }' }
else
  print 'rustc not found; skipping the Rust integration case'
end
local ok, err = xpcall(function()
  for _, language in ipairs(languages) do
    local source = vim.fs.joinpath(root, 'hello world.' .. language.ft)
    vim.fn.writefile(vim.split(language.text, '\n'), source)
    vim.cmd.edit(vim.fn.fnameescape(source))
    local command = options.filetype[language.ft]()
    -- code_runner removes $end during expansion, preventing its automatic
    -- source-file argument. The raw command is also valid shell syntax.
    assert(command:find('# $end', 1, true))
    local result = run(command)
    assert(result.code == 0 and result.stdout:find('RUNNER_OK', 1, true), vim.inspect(result))
    vim.fn.writefile({ 'this is not valid source code' }, source)
    result = run(command)
    assert(result.code ~= 0 and not result.stdout:find('RUNNER_OK', 1, true), 'Never run a stale executable after compiler failure')
    assert(result.stderr ~= '', 'Expected compiler diagnostic')
    assert(options.filetype[language.ft]() ~= command, 'Each run needs its own executable path')
  end

  vim.fn.writefile({}, vim.fs.joinpath(root, 'CMakeLists.txt'))
  vim.fn.maparg('\\rp', 'n', false, true).callback()
  assert(project_command)
  for _, code in ipairs { 0, 1 } do
    local fake_cmake = ('cmake() { if [ "$1" = "-S" ]; then return %d; else printf BUILD_OK; fi; }; '):format(code)
    local result = run(fake_cmake .. project_command)
    assert((result.stdout:find('BUILD_OK', 1, true) ~= nil) == (code == 0), vim.inspect(result))
  end
  vim.fn.delete(vim.fs.joinpath(root, 'CMakeLists.txt'))
  vim.fn.writefile({ vim.json.encode { command = 'printf CUSTOM_OK' } }, vim.fs.joinpath(root, '.nvim-run.json'))
  vim.fn.maparg('\\rp', 'n', false, true).callback()
  local result = run(project_command)
  assert(result.code == 0 and result.stdout == 'CUSTOM_OK', vim.inspect(result))
end, debug.traceback)
vim.fn.tempname = original_tempname
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'POSIX C/C++/Rust and project runner tests passed'
