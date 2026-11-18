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

local function notify(message, level) vim.notify(message, level or vim.log.levels.WARN, { title = 'Jupyter Notebook' }) end

local image_formats = {
  { 'image/png', '.png' },
  { 'image/jpeg', '.jpg' },
  { 'image/webp', '.webp' },
  { 'image/gif', '.gif' },
  { 'image/svg+xml', '.svg' },
}

local function cell_at_cursor(kernel, row, col)
  local path = vim.fs.normalize(vim.fn.tempname()) .. '.json'
  -- MoltenSave includes live outputs and their extmark positions without saving the notebook.
  local ok, result = pcall(function()
    -- Molten receives Ex arguments through <f-args>, which splits at unescaped spaces.
    vim.cmd.MoltenSave { args = { vim.fn.fnameescape(path), vim.fn.fnameescape(kernel) }, mods = { silent = true } }
    return vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
  end)
  vim.fn.delete(path)
  if not ok then error(result, 0) end

  for index = #result.cells, 1, -1 do
    local cell = result.cells[index]
    local first, last = cell.span.begin, cell.span['end']
    local starts_before_cursor = first.lineno < row or (first.lineno == row and first.colno <= col)
    local ends_after_cursor = last.lineno > row or (last.lineno == row and last.colno > col)
    if starts_before_cursor and ends_after_cursor then return cell end
  end
end

local function open_image(image)
  local preview = require 'markdown-image-preview'
  local ok, bytes = pcall(function()
    if image.ext == '.svg' then return image.data end
    return vim.base64.decode((image.data:gsub('%s', '')))
  end)
  if not ok then return notify('无法解码单元图片：' .. tostring(bytes), vim.log.levels.ERROR) end

  local path = vim.fn.tempname() .. image.ext
  local file, err = io.open(path, 'wb')
  if not file then return notify('无法创建预览文件：' .. tostring(err), vim.log.levels.ERROR) end
  local written, write_error = file:write(bytes)
  local closed, close_error = file:close()
  if not written or not closed then
    vim.fn.delete(path)
    return notify('无法写入预览文件：' .. tostring(write_error or close_error), vim.log.levels.ERROR)
  end

  local started, shown = pcall(preview.preview, path)
  if started and shown then
    vim.api.nvim_create_autocmd('BufWipeout', {
      buffer = vim.api.nvim_get_current_buf(),
      once = true,
      callback = function() vim.fn.delete(path) end,
    })
    return
  end
  vim.fn.delete(path)
  if not started then notify('无法打开图片预览：' .. tostring(shown), vim.log.levels.ERROR) end
end

function M.preview_image()
  if vim.fn.exists ':MoltenSave' ~= 2 then return notify 'Molten 尚未注册，请运行 :JupyterSetup' end
  local ok, kernels = pcall(vim.fn.MoltenRunningKernels, true)
  if not ok or #kernels == 0 then return notify '请先初始化 Notebook kernel 并运行当前单元' end

  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local images = {}
  for _, kernel in ipairs(kernels) do
    local saved, cell = pcall(cell_at_cursor, kernel, row - 1, col)
    if not saved then return notify('无法读取 Molten 输出：' .. tostring(cell), vim.log.levels.ERROR) end
    if cell then
      for _, chunk in ipairs(cell.chunks) do
        for _, format in ipairs(image_formats) do
          local mime, ext = unpack(format)
          local data = chunk.data[mime]
          if type(data) == 'string' and data ~= '' then
            images[#images + 1] = { ext = ext, data = data }
            break
          end
        end
      end
      break -- Molten cells from different kernels cannot overlap.
    end
  end

  if #images == 0 then return notify '光标所在单元没有可预览的图片输出' end
  if #images == 1 then return open_image(images[1]) end
  vim.ui.select(vim.fn.range(1, #images), {
    prompt = '选择要预览的单元图片',
    format_item = function(index) return ('图片 %d (%s)'):format(index, images[index].ext:sub(2)) end,
  }, function(index)
    if index then open_image(images[index]) end
  end)
end

return M
