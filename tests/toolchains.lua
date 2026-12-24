-- nvim --headless -u NONE -i NONE -n -l tests/toolchains.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)

local original_executable = vim.fn.executable
local original_exepath = vim.fn.exepath
local original_java = package.loaded['custom.java']
local original_override = vim.g.custom_toolchains
local original_environment = vim.env.NVIM_TOOLCHAINS
local original_system = vim.system
local available = {}
local node_release = 'v22.11.0'

vim.fn.executable = function(name) return available[name] and 1 or 0 end
vim.fn.exepath = function(name) return available[name] and ('/test/bin/' .. name) or '' end
vim.system = function(command, ...)
  if command[1] == 'node' and command[2] == '--version' then
    local result = { code = 0, stdout = node_release }
    local _, callback = ...
    if callback then callback(result) end
    return { wait = function() return result end }
  end
  return original_system(command, ...)
end
package.loaded['custom.java'] = { find_runtime = function() return available.java and {} or nil end }
package.loaded['custom.toolchains'] = nil
local toolchains = require 'custom.toolchains'
local function load_servers()
  return require 'custom.lsp' { lua_ls = { on_init = function() end } }
end

local ok, err = xpcall(function()
  assert(toolchains.enabled 'lua')
  assert(not toolchains.enabled 'go')
  assert(not vim.tbl_contains(toolchains.debuggers(), 'delve'))

  available.go = true
  -- Detection is stable for the session until explicitly refreshed.
  assert(not toolchains.enabled 'go')
  toolchains.clear_cache()
  assert(toolchains.enabled 'go')
  assert(vim.tbl_contains(toolchains.debuggers(), 'delve'))
  for _, parser in ipairs { 'go', 'gomod', 'gosum', 'gowork' } do
    assert(vim.tbl_contains(require('custom.treesitter').parsers, parser), 'Missing Go parser: ' .. parser)
  end

  available.python, available.gcc, available.java = true, true, true
  available.node, available.npm, available.sh = true, true, true
  available.matlab = true
  node_release = 'v22.10.0'
  toolchains.clear_cache()
  assert(not toolchains.copilot_supported(), 'Copilot must require Node.js 22.11+')
  node_release = 'v22.11.0'
  toolchains.clear_cache()
  assert(toolchains.copilot_supported(), 'Node.js 22.11 must enable Copilot')
  node_release = 'v23.0.0'
  toolchains.clear_cache()
  assert(toolchains.copilot_supported(), 'Newer Node.js versions must enable Copilot')
  toolchains.clear_cache()
  local async_supported
  toolchains.copilot_supported_async(function(supported) async_supported = supported end)
  assert(vim.wait(1000, function() return async_supported ~= nil end), 'Async Node.js detection did not finish')
  assert(async_supported, 'Async Node.js detection must enable Copilot')
  local tools = toolchains.tools()
  for _, name in ipairs { 'stylua', 'black', 'clang-format', 'java-debug-adapter', 'java-test', 'jdtls', 'markdownlint', 'prettier', 'shfmt' } do
    assert(vim.tbl_contains(tools, name), 'Missing mapped tool: ' .. name)
  end
  for _, name in ipairs { 'delve', 'python', 'codelldb' } do
    assert(vim.tbl_contains(toolchains.debuggers(), name), 'Missing mapped debugger: ' .. name)
  end
  available.gdb = true
  assert(not vim.tbl_contains(toolchains.debuggers(), 'codelldb'), 'Skip codelldb when gdb handles C/C++ without Rust')
  available.cargo = true
  toolchains.clear_cache()
  assert(vim.tbl_contains(toolchains.debuggers(), 'codelldb'), 'Rust must still install codelldb even when gdb is present')
  available.gdb, available.cargo = nil, nil
  toolchains.clear_cache()
  package.loaded['custom.treesitter'] = nil
  for _, parser in ipairs { 'html', 'javascript', 'typescript', 'tsx' } do
    assert(vim.tbl_contains(require('custom.treesitter').parsers, parser), 'Missing Node parser: ' .. parser)
  end

  assert(toolchains.enabled 'matlab')
  package.loaded['custom.lsp'] = nil
  package.loaded['custom.treesitter'] = nil
  local matlab_servers = load_servers()
  assert(matlab_servers.matlab_ls ~= nil, 'MATLAB + npm must enable matlab_ls')
  assert(matlab_servers.matlab_ls.settings.MATLAB.installPath == '/test', 'installPath derives from matlab on PATH')
  assert(vim.tbl_contains(require('custom.treesitter').parsers, 'matlab'), 'Missing MATLAB parser')

  vim.g.custom_toolchains = { c = false, go = false, java = false, matlab = false, node = false, npm = false, python = false, rust = false, shell = false }
  package.loaded['custom.lsp'] = nil
  package.loaded['custom.formatting'] = nil
  package.loaded['custom.treesitter'] = nil
  local disabled_servers = load_servers()
  local disabled_names = vim.tbl_keys(disabled_servers)
  table.sort(disabled_names)
  assert(vim.deep_equal(disabled_names, { 'lua_ls', 'marksman' }))
  assert(vim.deep_equal(toolchains.tools(), { 'stylua' }))
  assert(vim.deep_equal(toolchains.java_tools(), { 'java-debug-adapter', 'java-test', 'jdtls' }))
  assert(#toolchains.debuggers() == 0)
  assert(not toolchains.dap_enabled())
  assert(require('custom.formatting').formatters_by_ft.python == nil)
  assert(not vim.tbl_contains(require('custom.treesitter').parsers, 'c'))

  vim.g.custom_toolchains = nil
  vim.env.NVIM_TOOLCHAINS = '-go,+rust'
  toolchains.clear_cache()
  assert(not toolchains.enabled 'go' and toolchains.enabled 'rust', 'Environment overrides must win over detection')

  vim.g.custom_toolchains = { go = false, rust = true }
  assert(not toolchains.enabled 'go' and toolchains.enabled 'rust', 'Explicit overrides must win')

  package.loaded['custom.lsp'] = nil
  local servers = load_servers()
  assert(servers.gopls == nil)
  assert(servers.rust_analyzer ~= nil)
  assert(servers.basedpyright ~= nil and servers.ruff ~= nil)
  assert(servers.ts_ls ~= nil, 'Node/npm must enable the JavaScript and TypeScript language server')

  available.npm = nil
  toolchains.clear_cache()
  package.loaded['custom.lsp'] = nil
  assert(load_servers().ts_ls == nil, 'Do not install npm-based servers without npm')
  assert(load_servers().matlab_ls == nil, 'matlab-language-server also needs npm for installation')
  assert(toolchains.enabled 'node', 'Node remains usable without npm')
end, debug.traceback)

vim.fn.executable = original_executable
vim.fn.exepath = original_exepath
vim.system = original_system
package.loaded['custom.java'] = original_java
vim.g.custom_toolchains = original_override
vim.env.NVIM_TOOLCHAINS = original_environment
if not ok then error(err) end
print 'toolchain detection tests passed'
