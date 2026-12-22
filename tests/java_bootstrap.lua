-- nvim --headless -u NONE -i NONE -n -l tests/java_bootstrap.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local major
local runtime_clears = 0
local toolchain_clears = 0
local packs = 0
local jdtls_starts = 0
local installed
local runner_setups = 0
local run_files = 0

package.loaded['custom.java'] = {
  find_runtime = function(minimum)
    if major and major >= minimum then return { executable = 'java', home = 'C:/jdk', major = major, source = 'test' } end
  end,
  runtimes = function() return major and { { major = major, source = 'test', home = 'C:/jdk' } } or {} end,
  runtimes_async = function(callback) callback(major and { { major = major, source = 'test', home = 'C:/jdk' } } or {}) end,
  clear_cache = function() runtime_clears = runtime_clears + 1 end,
}
package.loaded['custom.toolchains'] = {
  enabled = function(name) return name == 'java' and major ~= nil and major >= 25 end,
  java_tools = function() return { 'java-debug-adapter', 'java-test', 'jdtls' } end,
  clear_cache = function() toolchain_clears = toolchain_clears + 1 end,
}
package.loaded['which-key'] = { add = function() end }
package.loaded['custom.plugins.runner'] = { setup = function() runner_setups = runner_setups + 1 end }
package.loaded['blink.cmp'] = { get_lsp_capabilities = function() return {} end }
package.loaded.jdtls = { start_or_attach = function() jdtls_starts = jdtls_starts + 1 end }

local original_executable = vim.fn.executable
local original_exepath = vim.fn.exepath
local jdtls_available = false
vim.fn.executable = function(name) return name == 'jdtls' and (jdtls_available and 1 or 0) or original_executable(name) end
vim.fn.exepath = function(name) return name == 'jdtls' and 'jdtls' or original_exepath(name) end
vim.pack.add = function() packs = packs + 1 end
vim.api.nvim_create_user_command('MasonInstall', function(opts) installed = opts.fargs end, { nargs = '+' })
vim.api.nvim_create_user_command('RunFile', function() run_files = run_files + 1 end, {})
vim.notify = function() end

require 'custom.plugins.java'
assert(vim.fn.exists ':JavaHealth' == 2 and vim.fn.exists ':JavaSetup' == 2)
vim.bo.filetype = 'java'
assert(vim.fn.maparg('<leader>Jh', 'n') ~= '' and vim.fn.maparg('<leader>Jr', 'n') ~= '')
assert(packs == 0 and jdtls_starts == 0)

vim.cmd.JavaHealth()
assert(runtime_clears == 1 and toolchain_clears == 1)
vim.cmd.JavaSetup()
assert(vim.deep_equal(installed, { 'java-debug-adapter', 'java-test', 'jdtls' }))
assert(runtime_clears == 2 and toolchain_clears == 2)

major = 21
vim.bo.filetype = 'java'
vim.fn.maparg('<leader>Jr', 'n', false, true).callback()
assert(runner_setups == 1 and run_files == 1 and jdtls_starts == 0)

major = 25
jdtls_available = true
vim.bo.filetype = 'java'
assert(packs == 1 and jdtls_starts == 1)
print 'Java bootstrap tests passed'
