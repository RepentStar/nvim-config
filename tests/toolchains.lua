-- nvim --headless -u NONE -i NONE -n -l tests/toolchains.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.lsp.log.set_level(vim.log.levels.OFF)

local original_executable = vim.fn.executable
local original_exepath = vim.fn.exepath
local original_java = package.loaded['custom.java']
local original_override = vim.g.custom_toolchains
local original_environment = vim.env.NVIM_TOOLCHAINS
local available = {}

vim.fn.executable = function(name) return available[name] and 1 or 0 end
vim.fn.exepath = function(name) return available[name] and ('/test/bin/' .. name) or '' end
package.loaded['custom.java'] = { find_runtime = function() return available.java and {} or nil end }
package.loaded['custom.toolchains'] = nil
local toolchains = require 'custom.toolchains'
local function load_servers()
  return require('custom.lsp') { lua_ls = { on_init = function() end } }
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
  toolchains.clear_cache()
  local tools = toolchains.tools()
  for _, name in ipairs { 'stylua', 'black', 'clang-format', 'java-debug-adapter', 'java-test', 'jdtls', 'markdownlint', 'prettier', 'shfmt' } do
    assert(vim.tbl_contains(tools, name), 'Missing mapped tool: ' .. name)
  end
  for _, name in ipairs { 'delve', 'debugpy', 'codelldb' } do
    assert(vim.tbl_contains(toolchains.debuggers(), name), 'Missing mapped debugger: ' .. name)
  end

  vim.g.custom_toolchains = { c = false, go = false, java = false, node = false, npm = false, python = false, rust = false, shell = false }
  package.loaded['custom.lsp'] = nil
  package.loaded['custom.formatting'] = nil
  package.loaded['custom.treesitter'] = nil
  local disabled_servers = load_servers()
  assert(vim.deep_equal(vim.tbl_keys(disabled_servers), { 'lua_ls' }))
  assert(vim.deep_equal(toolchains.tools(), { 'stylua' }))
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
  assert(toolchains.enabled 'node', 'Node remains usable without npm')
end, debug.traceback)

vim.fn.executable = original_executable
vim.fn.exepath = original_exepath
package.loaded['custom.java'] = original_java
vim.g.custom_toolchains = original_override
vim.env.NVIM_TOOLCHAINS = original_environment
if not ok then error(err) end
print 'toolchain detection tests passed'
