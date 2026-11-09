-- Compile plain Java exercises together; keep class files out of the source tree.
local M = {}

function M.command(file)
  local is_win = vim.fn.has 'win32' == 1
  local runtime = require('custom.java').find_runtime(11)
  local java = runtime and runtime.executable or 'java'
  local javac = runtime and vim.fs.joinpath(vim.fs.dirname(java), is_win and 'javac.exe' or 'javac') or 'javac'
  local dir = vim.fs.dirname(file)
  local text = table.concat(vim.fn.readfile(file), '\n'):gsub('/%*.-%*/', ''):gsub('//[^\n]*', '')
  local package_name = text:match '^%s*package%s+([%w_$.]+)%s*;'
  local root = dir
  if package_name then
    local candidate = dir
    local parts = vim.split(package_name, '.', { plain = true })
    for i = #parts, 1, -1 do
      if vim.fs.basename(candidate) ~= parts[i] then
        candidate = nil
        break
      end
      candidate = vim.fs.dirname(candidate)
    end
    root = candidate or dir
  end

  local output = vim.fn.tempname()
  vim.fn.mkdir(output, 'p')
  -- javac argument files avoid command length limits and shell wildcard differences.
  local sources = {}
  for name, kind in vim.fs.dir(dir) do
    if kind == 'file' and name:match '%.java$' then
      local path = vim.fs.joinpath(dir, name):gsub('\\', '/')
      sources[#sources + 1] = '"' .. path:gsub('"', '\\"') .. '"'
    end
  end
  table.sort(sources)
  local argfile = vim.fs.joinpath(output, 'sources.args')
  vim.fn.writefile(sources, argfile)

  local quote = is_win and function(value) return "'" .. value:gsub("'", "''") .. "'" end or vim.fn.shellescape
  local class = (package_name and package_name .. '.' or '') .. vim.fn.fnamemodify(file, ':t:r')
  local compile =
    table.concat({ quote(javac), '-encoding UTF-8 -d', quote(output), '-sourcepath', quote(root), '-classpath', quote(root), quote('@' .. argfile) }, ' ')
  local run = table.concat({ quote(java), '-cp', quote(output), quote(class) }, ' ')
  if is_win then return ('Set-Location -LiteralPath %s -ErrorAction Stop; & %s; if ($LASTEXITCODE -eq 0) { & %s }'):format(quote(dir), compile, run), root end
  return ('cd %s && %s && %s'):format(quote(dir), compile, run), root
end

return M
