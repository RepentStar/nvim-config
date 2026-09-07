-- Java runtime discovery shared by jdtls and the single-file runner.

local M = {}
local is_win = vim.fn.has 'win32' == 1
local executable_name = is_win and 'java.exe' or 'java'

---@param output string
---@return integer?
function M.parse_major_version(output)
  local version = output:match '[Vv]ersion%s+"([^"]+)"' or output:match 'openjdk%s+([%d][^%s]*)'
  if not version then return nil end

  local first, second = version:match '^(%d+)[%.%-_]?([%d]*)'
  local major = tonumber(first)
  if major == 1 then return tonumber(second) end
  return major
end

local function java_from_home(home)
  if not home or home == '' then return nil end
  return vim.fs.normalize(vim.fs.joinpath(vim.fn.expand(home), 'bin', executable_name))
end

local function standard_patterns()
  if is_win then
    local local_apps = vim.env.LOCALAPPDATA or ''
    return {
      'C:/Program Files/Java/*/bin/java.exe',
      'C:/Program Files/Eclipse Adoptium/*/bin/java.exe',
      'C:/Program Files/Microsoft/jdk-*/bin/java.exe',
      'C:/Program Files/Amazon Corretto/jdk*/bin/java.exe',
      'C:/Program Files/BellSoft/LibericaJDK-*/bin/java.exe',
      'C:/Program Files/Zulu/zulu-*/bin/java.exe',
      local_apps ~= '' and vim.fs.joinpath(local_apps, 'Programs', 'Eclipse Adoptium', '*', 'bin', 'java.exe') or nil,
    }
  end

  return {
    '/usr/lib/jvm/*/bin/java',
    '/usr/java/*/bin/java',
    '/opt/homebrew/opt/openjdk*/bin/java',
    '/Library/Java/JavaVirtualMachines/*/Contents/Home/bin/java',
  }
end

local function add_candidate(candidates, seen, path, source)
  if not path or path == '' then return end
  path = vim.fs.normalize(path)
  path = vim.uv.fs_realpath(path) or path
  local key = is_win and path:lower() or path
  if seen[key] or not vim.uv.fs_stat(path) then return end
  seen[key] = true
  candidates[#candidates + 1] = { executable = path, source = source }
end

---@return table[]
function M.runtimes()
  local candidates, seen = {}, {}
  add_candidate(candidates, seen, java_from_home(vim.env.JDTLS_JAVA_HOME), 'JDTLS_JAVA_HOME')
  add_candidate(candidates, seen, java_from_home(vim.env.JAVA_HOME), 'JAVA_HOME')
  add_candidate(candidates, seen, vim.fn.exepath 'java', 'PATH')

  for _, pattern in ipairs(standard_patterns()) do
    if pattern then
      for _, path in ipairs(vim.fn.glob(pattern, true, true)) do
        add_candidate(candidates, seen, path, 'standard location')
      end
    end
  end

  for _, candidate in ipairs(candidates) do
    local result = vim.system({ candidate.executable, '-version' }, { text = true }):wait(3000)
    local output = (result.stdout or '') .. '\n' .. (result.stderr or '')
    candidate.major = M.parse_major_version(output)
    candidate.home = vim.fs.dirname(vim.fs.dirname(candidate.executable))
  end
  return candidates
end

---@param minimum integer
---@param runtimes? table[]
---@return table?
function M.find_runtime(minimum, runtimes)
  local best
  for _, runtime in ipairs(runtimes or M.runtimes()) do
    if runtime.major and runtime.major >= minimum then
      if runtime.source == 'JDTLS_JAVA_HOME' or runtime.source == 'JAVA_HOME' then return runtime end
      if not best or runtime.major > best.major then best = runtime end
    end
  end
  return best
end

return M
