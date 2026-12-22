-- nvim --headless -u NONE -i NONE -n -l tests/runner_java.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local command
vim.pack.add = function() end
package.loaded.code_runner = { setup = function() end }
package.loaded['which-key'] = { add = function() end }
package.loaded.toggleterm = { setup = function() end, exec = function(value) command = value end }
require('custom.plugins.runner').setup()
local root = vim.fn.tempname() .. " java space ' dollar$ 中文"
vim.fn.mkdir(root, 'p')
local function write(path, lines)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  vim.fn.writefile(lines, path)
end
local function edit(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
  vim.bo.filetype = 'java'
end
local rr = vim.fn.maparg('<leader>rr', 'n', false, true).callback
local shells = vim.fn.has 'win32' == 1 and { 'pwsh', 'powershell' } or { 'sh' }
local function run(shell)
  local args = shell == 'sh' and { shell, '-c', command } or { shell, '-NoProfile', '-NonInteractive', '-Command', command }
  return vim.system(args, { text = true }):wait(30000)
end
local ok, err = xpcall(function()
  local main = root .. '/Q2/Main.java'
  local helper = root .. '/Q2/Family.java'
  write(main, {
    'public class Main { public static void main(String[] args) {',
    'if (args.length != 0) throw new AssertionError();',
    'System.out.println(new Family().homeTV.message()); } }',
  })
  write(helper, { 'public class Family { public TV homeTV = new TV(); }' })
  write(root .. '/Q2/TV.java', { 'public class TV { public String message() { return "JAVA_OK"; } }' })
  -- Unrelated exercises in sibling directories must not be compiled.
  write(root .. '/Q3/Main.java', { 'invalid java' })
  edit(helper)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'public class Family { public TV homeTV = new TV(); } // saved peer' })
  edit(main)
  rr()
  assert(vim.fn.readfile(helper)[1]:find('saved peer', 1, true), 'Save Java dependencies before compiling')
  for _, shell in ipairs(shells) do
    local result = run(shell)
    assert(result.code == 0 and result.stdout:find('JAVA_OK', 1, true), vim.inspect(result))
    write(helper, { 'invalid java' })
    result = run(shell)
    assert(not result.stdout:find('JAVA_OK', 1, true) and result.stderr ~= '', 'Do not run stale classes after a compiler error: ' .. vim.inspect(result))
    write(helper, { 'public class Family { public TV homeTV = new TV(); }' })
  end
  assert(#vim.fn.glob(root .. '/Q2/*.class', false, true) == 0, 'Do not write class files into the exercise')

  local packaged = root .. '/src/demo/Main.java'
  write(packaged, {
    '/* package wrong; */',
    '// package also.wrong;',
    'package demo;',
    'import model.Message;',
    'public class Main { public static void main(String[] args) { System.out.println(Message.text()); } }',
  })
  write(root .. '/src/model/Message.java', { 'package model; public class Message { public static String text() { return "PACKAGE_OK"; } }' })
  edit(packaged)
  rr()
  for _, shell in ipairs(shells) do
    local result = run(shell)
    assert(result.code == 0 and result.stdout:find('PACKAGE_OK', 1, true), vim.inspect(result))
  end

  write(root .. '/.nvim-run.json', { '{"command":"echo CUSTOM_OK"}' })
  rr()
  assert(command:find('echo CUSTOM_OK', 1, true), 'Explicit project commands take priority over Java compilation')
end, debug.traceback)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'Java multi-file runner tests passed'
