-- lua/custom/util.lua
-- 自定义配置共用的小工具函数

local M = {}

---Because most plugins are hosted on GitHub, this helper reduces repetition.
---@param repo string
---@return string
function M.gh(repo) return 'https://github.com/' .. repo end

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
  local active_env = vim.env.VIRTUAL_ENV or vim.env.CONDA_PREFIX
  if active_env then
    local py = vim.fs.joinpath(active_env, bin_dir, py_name)
    if vim.fn.executable(py) == 1 then return py end
  end

  -- 2) uv / venv 默认会在项目根目录建一个 .venv, 从 workspace 向上逐级查找
  -- (兼容 monorepo: 子目录打开 nvim 时也能找到根目录的 .venv)
  local venv_dir = vim.fs.find('.venv', { path = workspace, upward = true, type = 'directory' })[1]
  if venv_dir then
    local py = vim.fs.joinpath(venv_dir, bin_dir, py_name)
    if vim.fn.executable(py) == 1 then return py end
  end

  -- 3) uv 有时会把某些工具环境放在别的目录名，这里兜底找一次常见的 venv / env
  for _, name in ipairs { 'venv', 'env' } do
    local dir = vim.fs.find(name, { path = workspace, upward = true, type = 'directory' })[1]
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
