-- nvim --headless -u NONE -i NONE -n -l tests/java_discovery.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local root = vim.fn.has 'win32' == 1 and 'C:/test/jdk' or '/test/jdk'
local java = root .. '/bin/' .. (vim.fn.has 'win32' == 1 and 'java.exe' or 'java')
vim.env.JDTLS_JAVA_HOME, vim.env.JAVA_HOME = root, nil
vim.fn.glob = function() return {} end
vim.fn.exepath = function() return java end
vim.uv.fs_realpath = function(path) return path end
vim.uv.fs_stat = function() return {} end
local release = true
vim.fn.readfile = function()
  if not release then error 'missing release' end
  return { 'JAVA_VERSION="21.0.8"' }
end
local processes, process_callback = 0, nil
vim.system = function(_, opts, callback)
  assert(opts.timeout == 3000 and callback, 'FileType must not block on version discovery')
  processes = processes + 1
  process_callback = callback
end
local runtime = require 'custom.java'
local resolved = 0
local function done(found)
  assert(runtime.find_runtime(21, found).major == 21)
  resolved = resolved + 1
end
runtime.runtimes_async(done)
assert(resolved == 1 and processes == 0, 'release file must avoid starting Java')
release = false
runtime.runtimes_async(done)
assert(resolved == 2 and processes == 0, 'Cached runtime must be reused')
runtime.clear_cache()
runtime.runtimes_async(done)
runtime.runtimes_async(done)
assert(processes == 1 and resolved == 2, 'Concurrent buffers must share discovery')
process_callback { code = 0, stderr = 'openjdk version "21.0.8"' }
assert(vim.wait(1000, function() return resolved == 4 end))
runtime.runtimes_async(done)
assert(resolved == 5 and processes == 1)

local portable_pattern = vim.fs.joinpath(vim.fn.stdpath 'data', 'java', '*', 'bin', vim.fs.basename(java))
vim.fn.glob = function(pattern)
  assert(pattern ~= portable_pattern, 'Neovim data directory must not be scanned for JDKs')
  return {}
end
vim.fn.readfile = function() return { 'JAVA_VERSION="25.0.5"' } end
runtime.clear_cache()
runtime.runtimes_async(function(found)
  local selected = assert(runtime.find_runtime(25, found))
  assert(selected.source == 'JDTLS_JAVA_HOME' and selected.major == 25)
end)
print 'Java discovery tests passed'
