-- Run with: nvim --headless -u NONE -i NONE -n -l tests/java.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

vim.g.mapleader = ' '
vim.pack.add = function() end
local which_key_spec
package.loaded['which-key'] = { add = function(spec) which_key_spec = spec end }

local runtime_module = require 'custom.java'
assert(runtime_module.parse_major_version 'openjdk version "21.0.8"' == 21)
assert(runtime_module.parse_major_version 'java version "1.8.0_402"' == 8)
local real_runtimes = runtime_module.runtimes
runtime_module.runtimes = function()
  return {
    { source = 'PATH', major = 25 },
    { source = 'JDTLS_JAVA_HOME', major = 21 },
  }
end
assert(runtime_module.find_runtime(21).source == 'JDTLS_JAVA_HOME')
runtime_module.runtimes = real_runtimes

local runtime_available = true
local runtime_major = 25
package.loaded['custom.java'] = {
  find_runtime = function(minimum)
    if not runtime_available or minimum > runtime_major then return nil end
    return { executable = [[C:\jdk-25\bin\java.exe]], home = [[C:\jdk-25]], major = 25, source = 'test' }
  end,
  runtimes = function() return {} end,
  runtimes_async = function(callback) callback {} end,
  clear_cache = function() end,
}

local captured
package.loaded['blink.cmp'] = {
  get_lsp_capabilities = function()
    return { textDocument = { completion = { completionItem = { snippetSupport = true } } } }
  end,
}
package.loaded.jdtls = {
  start_or_attach = function(config, opts)
    captured = config
    assert(opts.dap.hotcodereplace == 'auto')
    config.on_attach(nil, vim.api.nvim_get_current_buf())
  end,
  test_nearest_method = function() end,
  test_class = function() end,
  organize_imports = function() end,
}

local jdtls_available = true
local executable = vim.fn.executable
local exepath = vim.fn.exepath
vim.fn.executable = function(name)
  if name == 'jdtls' then return jdtls_available and 1 or 0 end
  return executable(name)
end
vim.fn.exepath = function(name)
  if name == 'jdtls' then return 'jdtls-test' end
  return exepath(name)
end

local root = vim.fn.tempname() .. '-java-project'
vim.fn.mkdir(vim.fs.joinpath(root, 'src'), 'p')
vim.fn.writefile({ '<project />' }, vim.fs.joinpath(root, 'pom.xml'))
local source = vim.fs.joinpath(root, 'src', 'Main.java')
vim.fn.writefile({ 'class Main { public static void main(String[] args) {} }' }, source)
local unmanaged = root .. '-unmanaged'
vim.fn.mkdir(vim.fs.joinpath(unmanaged, 'Calc', 'calc'), 'p')
local packaged_source = vim.fs.joinpath(unmanaged, 'Calc', 'calc', 'Main.java')
vim.fn.writefile({ 'package calc;', 'class Main {}' }, packaged_source)

local ok, err = xpcall(function()
  local java = require 'custom.plugins.java'
  vim.cmd.edit(source)
  vim.bo.filetype = 'java'
  vim.api.nvim_exec_autocmds('FileType', { buffer = 0 })

  assert(captured, 'jdtls was not started')
  assert(captured.root_dir == vim.fs.normalize(root), captured.root_dir)
  assert(captured.cmd[1] == 'jdtls-test')
  assert(captured.cmd[2] == '-data')
  assert(captured.cmd[3] == java.workspace_dir(vim.fs.normalize(root)))
  assert(captured.cmd[4] == '-configuration')
  assert(captured.cmd[5] == vim.fs.joinpath(captured.cmd[3], 'configuration'))
  assert(captured.capabilities.textDocument.completion.completionItem.snippetSupport)
  assert(captured.cmd_env.JAVA_HOME == [[C:\jdk-25]])
  assert(captured.settings.java.project == nil, 'Marked projects must retain their source-path configuration')
  assert(vim.fn.maparg('<leader>rr', 'n', false, true).buffer ~= 1)
  assert(vim.fn.maparg('<leader>rt', 'n', false, true).buffer ~= 1)
  assert(vim.fn.maparg('<leader>Jr', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Jt', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>JT', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>dj', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>dt', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>dT', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Jo', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Ju', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>rd', 'n', false, true).lhs == nil)
  assert(vim.fn.maparg('<leader>ro', 'n', false, true).lhs == nil)

  vim.cmd.edit(packaged_source)
  vim.bo.filetype = 'java'
  vim.api.nvim_exec_autocmds('FileType', { buffer = 0 })
  assert(captured.root_dir == vim.fs.normalize(vim.fs.joinpath(unmanaged, 'Calc')), captured.root_dir)
  assert(vim.deep_equal(captured.settings.java.project.sourcePaths, { '.' }))
  assert(captured.cmd[3] == java.workspace_dir(captured.root_dir))

  local bundles = java.extension_bundles()
  assert(#bundles >= 2, 'Java debug/test bundles are missing')
  for _, bundle in ipairs(bundles) do
    local name = vim.fs.basename(bundle)
    assert(name ~= 'com.microsoft.java.test.runner-jar-with-dependencies.jar')
    assert(name ~= 'jacocoagent.jar')
  end

  local glob = vim.fn.glob
  vim.fn.glob = function(pattern)
    if pattern:find('/jdtls/plugins/', 1, true) then
      return '/jdtls/plugins/org.objectweb.asm_9.10.1.jar\n/jdtls/plugins/org.objectweb.asm.tree_9.10.1.jar\n/jdtls/plugins/org.objectweb.asm.commons_9.10.1.jar'
    elseif pattern:find('/java-test/', 1, true) then
      return table.concat({
        '/java-test/org.objectweb.asm_9.10.1.jar',
        '/java-test/org.objectweb.asm.tree_9.10.1.jar',
        '/java-test/org.objectweb.asm.commons_9.10.1.jar',
        '/java-test/org.objectweb.asm_9.11.jar',
        '/java-test/com.microsoft.java.test.plugin-0.43.1.jar',
        '/java-test/jacocoagent.jar',
        '/java-test/com.microsoft.java.test.runner-jar-with-dependencies.jar',
      }, '\n')
    end
    return '/java-debug/com.microsoft.java.debug.plugin-0.53.jar'
  end
  local filtered = java.extension_bundles()
  vim.fn.glob = glob
  assert(
    vim.deep_equal(filtered, {
      '/java-debug/com.microsoft.java.debug.plugin-0.53.jar',
      '/java-test/org.objectweb.asm_9.11.jar',
      '/java-test/com.microsoft.java.test.plugin-0.43.1.jar',
    }),
    'Only dependencies already shipped with jdtls and non-extension jars must be excluded'
  )

  runtime_major = 21
  captured = nil
  vim.cmd.enew()
  vim.api.nvim_buf_set_name(0, vim.fs.joinpath(root, 'src', 'OldRuntime.java'))
  vim.bo.filetype = 'java'
  vim.api.nvim_exec_autocmds('FileType', { buffer = 0 })
  assert(not captured, 'JDK 21 must not be accepted for current jdtls bundles')

  jdtls_available = false
  runtime_available = false
  vim.cmd.enew()
  vim.api.nvim_buf_set_name(0, vim.fs.joinpath(root, 'src', 'Fallback.java'))
  vim.bo.filetype = 'java'
  vim.api.nvim_exec_autocmds('FileType', { buffer = 0 })
  assert(vim.fn.maparg('<leader>rr', 'n', false, true).buffer ~= 1)
  assert(vim.fn.maparg('<leader>rf', 'n', false, true).buffer ~= 1)
  assert(vim.fn.maparg('<leader>Jr', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Jh', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Js', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Jo', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Ju', 'n', false, true).buffer == 1)
  assert(vim.fn.maparg('<leader>Jv', 'n', false, true).buffer == 1)
  assert(which_key_spec[1][1] == '<leader>J')
  assert(which_key_spec[2][1] == '<leader>dj')
  assert(which_key_spec[3][1] == '<leader>dt')
  assert(which_key_spec[4][1] == '<leader>dT')
  assert(#which_key_spec == 12)
end, debug.traceback)

vim.fn.executable = executable
vim.fn.exepath = exepath
vim.fn.delete(root, 'rf')
vim.fn.delete(unmanaged, 'rf')
if not ok then error(err) end
print 'Java configuration tests passed'
