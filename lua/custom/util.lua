-- lua/custom/util.lua
-- 自定义配置共用的小工具函数

local M = {}

---Because most plugins are hosted on GitHub, this helper reduces repetition.
---@param repo string
---@return string
function M.gh(repo) return 'https://github.com/' .. repo end

-- Replay a lazy command with its original escaping. A count is a single address.
function M.forward_command(opts)
  local address = ''
  if opts.range == 1 then
    address = tostring(opts.line2)
  elseif opts.range == 2 then
    address = opts.line1 .. ',' .. opts.line2
  end
  vim.api.nvim_command(address .. opts.name .. (opts.bang and '!' or '') .. ' ' .. opts.args)
end

function M.buffer_dir(buf)
  local name = vim.api.nvim_buf_get_name(buf or 0)
  return name ~= '' and vim.fs.dirname(name) or vim.fn.getcwd()
end

-- Ignore activated environments when choosing the Notebook's global Python.
function M.get_global_python()
  local is_win = vim.fn.has 'win32' == 1
  local names = is_win and { 'python.exe', 'python3.exe' } or { 'python3', 'python' }
  for _, name in ipairs(names) do
    for _, dir in ipairs(vim.split(vim.env.PATH or '', is_win and ';' or ':', { trimempty = true })) do
      dir = vim.fs.normalize((dir:gsub('^"(.*)"$', '%1')))
      local normalized = is_win and dir:lower() or dir
      local excluded = vim.uv.fs_stat(vim.fs.joinpath(vim.fs.dirname(dir), 'pyvenv.cfg')) ~= nil
      for _, env in ipairs { 'VIRTUAL_ENV', 'CONDA_PREFIX' } do
        local root = vim.env[env]
        if root then
          root = vim.fs.normalize(root)
          if is_win then root = root:lower() end
          excluded = excluded or normalized == root or normalized:sub(1, #root + 1) == root .. '/'
        end
      end
      local path = vim.fs.joinpath(dir, name)
      if not excluded and not normalized:find('/microsoft/windowsapps', 1, true) and vim.fn.executable(path) == 1 then return path end
    end
  end
end

---检测某个工作区应使用的 Python 解释器路径。
---优先级：已激活的 venv/conda 环境 > 项目内 .venv/venv/env 目录（向上查找）> PATH 中的 python。
---与 lua/custom/plugins/runner.lua 中 code_runner 的探测逻辑保持一致的思路。
---@param workspace string 项目根目录
---@return string|nil
function M.get_python_path(workspace)
  local is_win = vim.fn.has 'win32' == 1
  local bin_dir = is_win and 'Scripts' or 'bin'
  local py_name = is_win and 'python.exe' or 'python'

  -- 1) 已经 activate 过的虚拟环境 (VIRTUAL_ENV) 或 conda 环境 (CONDA_PREFIX)
  for _, env in ipairs { 'VIRTUAL_ENV', 'CONDA_PREFIX' } do
    local active_env = vim.env[env]
    if active_env then
      local py = env == 'CONDA_PREFIX' and is_win and vim.fs.joinpath(active_env, py_name) or vim.fs.joinpath(active_env, bin_dir, py_name)
      if vim.fn.executable(py) == 1 then return py end
    end
  end

  -- 2) uv / venv 默认会在项目根目录建一个 .venv, 从 workspace 向上逐级查找
  -- (兼容 monorepo: 子目录打开 nvim 时也能找到根目录的 .venv)
  local venv_dir = vim.fs.find('.venv', { path = workspace, upward = true, type = 'directory', follow = true })[1]
  if venv_dir then
    local py = vim.fs.joinpath(venv_dir, bin_dir, py_name)
    if vim.fn.executable(py) == 1 then return py end
  end

  -- 3) uv 有时会把某些工具环境放在别的目录名，这里兜底找一次常见的 venv / env
  for _, name in ipairs { 'venv', 'env' } do
    local dir = vim.fs.find(name, { path = workspace, upward = true, type = 'directory', follow = true })[1]
    if dir then
      local py = vim.fs.joinpath(dir, bin_dir, py_name)
      if vim.fn.executable(py) == 1 then return py end
    end
  end

  -- 4) 都没找到, 回退到 PATH 里的 python
  -- Windows commonly exposes a Microsoft Store `python3.exe` app-execution
  -- alias even when the real installation is available as `python.exe`.
  -- Prefer the latter there so callers do not select the launcher stub.
  local fallback = vim.fn.exepath(is_win and 'python' or 'python3')
  if fallback == '' then fallback = vim.fn.exepath(is_win and 'python3' or 'python') end
  return fallback ~= '' and fallback or nil
end

return M
