local M = {}

local candidates = {
  c = { 'gcc', 'clang', 'cl' },
  cpp = { 'g++', 'clang++', 'cl' },
}

function M.select(language)
  for _, name in ipairs(candidates[language] or {}) do
    local executable = vim.fn.exepath(name)
    if executable ~= '' then return { executable = executable, family = name == 'cl' and 'msvc' or 'gnu' } end
  end
end

function M.command(language, source, output, debug)
  local compiler = M.select(language)
  if not compiler then return nil end

  local command = { compiler.executable, source }
  if compiler.family == 'msvc' then
    command[#command + 1] = '/nologo'
    vim.list_extend(command, language == 'cpp' and { '/EHsc', '/std:c++17' } or { '/std:c17' })
    vim.list_extend(command, debug and { '/Zi', '/Od', '/W4' } or { '/O2' })
    vim.list_extend(command, { '/Fe:' .. output, '/Fo:' .. output .. '.obj', '/Fd:' .. output .. '.pdb' })
  else
    if language == 'cpp' then command[#command + 1] = '-std=c++17' end
    vim.list_extend(command, debug and { '-g', '-Wall' } or { '-O2' })
    vim.list_extend(command, { '-o', output })
  end
  return command
end

return M
