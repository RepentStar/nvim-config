local M = {}

function M.python()
  local configured = vim.env.NVIM_JUPYTER_KERNEL_PYTHON
  return configured and vim.fn.expand(configured) or require('custom.util').get_global_python()
end

-- A path-specific name prevents setup in another environment from replacing it.
function M.kernel_name(python)
  local path = vim.fs.normalize(vim.uv.fs_realpath(python) or python)
  if vim.fn.has 'win32' == 1 then path = path:lower() end
  return 'nvim-python-' .. vim.fn.sha256(path):sub(1, 16)
end

return M
