-- Detect the language toolchains that are usable on this computer.
--
-- Mason can download most editor-side tools, but some packages still need a
-- host language runtime/compiler.  Keeping that knowledge here prevents each
-- LSP/DAP/formatter configuration from making a different decision.

local M = {}

local cache = {}
local environment_cache, environment_source
local node_version_cache

local function environment_overrides()
  local source = vim.env.NVIM_TOOLCHAINS or ''
  if source == environment_source then return environment_cache end
  environment_source, environment_cache = source, {}
  for sign, name in source:gmatch '([+-])([%w_]+)' do
    environment_cache[name] = sign == '+'
  end
  return environment_cache
end

local function has_any(names)
  for _, name in ipairs(names) do
    if vim.fn.executable(name) == 1 then return true end
  end
  return false
end

local function parse_node_version(result)
  if result.code ~= 0 then return false end
  local major, minor, patch = (result.stdout or ''):match '^v?(%d+)%.(%d+)%.(%d+)'
  return major and { major = tonumber(major), minor = tonumber(minor), patch = tonumber(patch) } or false
end

local function node_version()
  if node_version_cache ~= nil then return node_version_cache or nil end
  if not has_any { 'node' } then
    node_version_cache = false
    return nil
  end

  local ok, result = pcall(function() return vim.system({ 'node', '--version' }, { text = true }):wait(3000) end)
  node_version_cache = ok and parse_node_version(result) or false
  return node_version_cache or nil
end

local detectors = {
  -- Neovim itself provides the Lua runtime needed to edit this configuration.
  lua = function() return true end,
  c = function() return has_any { 'gcc', 'g++', 'clang', 'clang++', 'cc', 'cl' } end,
  go = function() return has_any { 'go' } end,
  node = function() return has_any { 'node' } end,
  npm = function() return has_any { 'node' } and has_any { 'npm' } end,
  python = function()
    local ok, util = pcall(require, 'custom.util')
    local python = ok and util.get_python_path(vim.fn.getcwd()) or nil
    -- Windows exposes Store launcher aliases even when Python is not installed.
    if python and not vim.fs.normalize(python):lower():find('/microsoft/windowsapps/', 1, true) then return true end
    local launcher = vim.fn.exepath 'py'
    return launcher ~= '' and vim.fn.executable(launcher) == 1
  end,
  rust = function() return has_any { 'cargo', 'rustc' } end,
  shell = function() return has_any { 'bash', 'sh', 'zsh' } end,
  java = function()
    local ok, runtime = pcall(require, 'custom.java')
    return ok and runtime.find_runtime(25) ~= nil
  end,
  matlab = function() return has_any { 'matlab' } end,
}

M.names = { 'lua', 'c', 'go', 'java', 'matlab', 'node', 'npm', 'python', 'rust', 'shell' }

---Return whether a language toolchain is available on this computer.
---`vim.g.custom_toolchains` can force an entry on or off for remote or
---non-standard setups, for example `{ go = false, rust = true }`.  The
---`NVIM_TOOLCHAINS=-go,+rust` environment variable is the per-machine form.
---@param name string
---@return boolean
function M.enabled(name)
  local overrides = vim.g.custom_toolchains
  if type(overrides) == 'table' and overrides[name] ~= nil then return overrides[name] == true end
  overrides = environment_overrides()
  if overrides[name] ~= nil then return overrides[name] end

  if cache[name] == nil then
    local detector = detectors[name]
    cache[name] = detector ~= nil and detector() or false
  end
  return cache[name]
end

function M.copilot_supported()
  if not M.enabled 'node' then return false end
  local version = node_version()
  return version ~= nil and (version.major > 22 or version.major == 22 and version.minor >= 11)
end

function M.copilot_supported_async(callback)
  if not M.enabled 'node' then
    callback(false)
    return
  end
  if node_version_cache ~= nil then
    callback(M.copilot_supported())
    return
  end

  local ok = pcall(vim.system, { 'node', '--version' }, { text = true }, function(result)
    vim.schedule(function()
      node_version_cache = parse_node_version(result)
      callback(M.copilot_supported())
    end)
  end)
  if not ok then
    node_version_cache = false
    callback(false)
  end
end

function M.clear_cache()
  cache = {}
  environment_source = nil
  node_version_cache = nil
end

---@return boolean
function M.dap_enabled()
  for _, name in ipairs { 'c', 'go', 'java', 'python', 'rust' } do
    if M.enabled(name) then return true end
  end
  return false
end

---Return adapter names accepted by mason-nvim-dap.
---@return string[]
function M.debuggers()
  local result = {}
  if M.enabled 'go' then result[#result + 1] = 'delve' end
  if M.enabled 'python' then result[#result + 1] = 'python' end
  if M.enabled 'rust' or (M.enabled 'c' and vim.fn.executable 'gdb' ~= 1) then result[#result + 1] = 'codelldb' end
  return result
end

---@return string[]
function M.java_tools() return { 'java-debug-adapter', 'java-test', 'jdtls' } end

function M.tools()
  local result = { 'stylua' }
  if M.enabled 'python' then result[#result + 1] = 'black' end
  if M.enabled 'c' then result[#result + 1] = 'clang-format' end
  if M.enabled 'java' then vim.list_extend(result, M.java_tools()) end
  if M.enabled 'npm' then vim.list_extend(result, { 'markdownlint', 'prettier' }) end
  if M.enabled 'shell' then result[#result + 1] = 'shfmt' end
  return result
end

---@return string[]
function M.summary()
  local lines = { '本机语言工具链：' }
  for _, name in ipairs(M.names) do
    lines[#lines + 1] = ('  %-6s %s'):format(name, M.enabled(name) and 'enabled' or 'disabled')
  end
  local debuggers = M.debuggers()
  lines[#lines + 1] = 'Mason tools: ' .. table.concat(M.tools(), ', ')
  lines[#lines + 1] = 'DAP adapters: ' .. (#debuggers > 0 and table.concat(debuggers, ', ') or '(none)')
  return lines
end

return M
