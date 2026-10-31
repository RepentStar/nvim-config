-- Run with: nvim --headless -u NONE -i NONE -n -l tests/hex.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.o.swapfile = false
vim.o.undofile = false
local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')
local function write(path, bytes)
  local file = assert(io.open(path, 'wb'))
  assert(file:write(bytes))
  file:close()
end
local function read(path)
  local file = assert(io.open(path, 'rb'))
  local bytes = file:read '*a'
  file:close()
  return bytes
end
local function equal(actual, expected) assert(actual == expected, vim.inspect { actual = actual, expected = expected }) end
local hex = require 'custom.hex'
local ok, err = xpcall(function()
  local original, copy = root .. '/original.bin', root .. '/copy with spaces.bin'
  -- Undo must never restore plain text into an active hex writer.
  write(original, 'ABC\n')
  vim.cmd.edit(original)
  vim.bo.undofile = true
  hex.enable()
  assert(not vim.bo.undofile, 'Hex undo must not be persisted as the binary file undo history')
  local initial = vim.api.nvim_get_current_line()
  vim.cmd 'undo'
  equal(vim.api.nvim_get_current_line(), initial)
  vim.cmd.write()
  equal(read(original), 'ABC\n')
  -- Saving must preserve undo/redo of actual byte edits, excluding conversions.
  vim.api.nvim_buf_set_lines(0, 0, 1, false, { (initial:gsub('41 42 43', '44 42 43')) })
  vim.cmd.write()
  equal(read(original), 'DBC\n')
  vim.cmd 'undo'
  equal(vim.api.nvim_get_current_line(), initial)
  vim.cmd 'redo'
  assert(vim.api.nvim_get_current_line():find('44 42 43', 1, true))
  -- xxd itself accepts invalid text; our writer must reject it before writing.
  for _, invalid in ipairs { 'ABC', '00000000: gg', '00000010: 41' } do
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { invalid })
    assert(not pcall(vim.cmd.write), 'Invalid hex must fail to save')
    equal(read(original), 'DBC\n')
    assert(vim.bo.modified)
  end
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { initial })
  hex.disable { quiet = true }
  assert(vim.bo.undofile, 'Leaving hex mode must restore the original undo-file setting')
  vim.bo.undofile = false
  local plain = vim.api.nvim_get_current_line()
  vim.cmd 'undo'
  equal(vim.api.nvim_get_current_line(), plain)
  vim.cmd.bwipeout { bang = true }

  write(original, 'ABC\n')
  vim.cmd.edit(original)
  hex.enable()
  vim.api.nvim_buf_set_lines(0, 0, 1, false, { '00000000: 44 42 43 0a                                      DBC.' })
  vim.cmd.write { args = { copy } }
  equal(read(original), 'ABC\n')
  equal(read(copy), 'DBC\n')
  write(copy, 'KEEP')
  vim.bo.modified = true
  equal(pcall(vim.cmd.write, { args = { copy } }), false)
  equal(read(copy), 'KEEP')
  equal(vim.bo.filetype, 'xxd')
  assert(vim.bo.modified)
  vim.cmd.write { args = { copy }, bang = true }
  equal(read(copy), 'DBC\n')
  hex.disable { quiet = true }
  equal(vim.bo.filetype, '')
  vim.cmd.bwipeout { bang = true }

  local samples = {
    crlf = 'ABC\r\nDEF\r\n',
    no_eol = 'ABC',
    empty = '',
    zero_bytes = 'A\0B\r\n\255',
    utf8_bom = '\239\187\191hello\r\n',
    utf16 = '\255\254A\0\13\0\10\0',
    gbk = '\214\208\206\196\r\n',
  }
  for name, bytes in pairs(samples) do
    local path = root .. '/' .. name .. '.bin'
    write(path, bytes)
    vim.cmd.edit(path)
    if name == 'gbk' then vim.cmd 'edit ++enc=gbk' end
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local fileformat, fileencoding, bomb = vim.bo.fileformat, vim.bo.fileencoding, vim.bo.bomb
    hex.enable()
    vim.cmd.write()
    equal(read(path), bytes)
    hex.disable { quiet = true }
    equal(vim.bo.filetype, '')
    equal(vim.bo.fileformat, fileformat)
    equal(vim.bo.fileencoding, fileencoding)
    equal(vim.bo.bomb, bomb)
    assert(vim.deep_equal(vim.api.nvim_buf_get_lines(0, 0, -1, false), lines), name)
    vim.cmd.bwipeout { bang = true }
  end

  -- Unsaved edits must be encoded using the buffer's original text options.
  write(original, 'ABC\r\n')
  vim.cmd.edit(original)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'EDITED' })
  hex.enable()
  assert(vim.bo.modified)
  vim.cmd.write()
  equal(read(original), 'EDITED\r\n')
  hex.disable { quiet = true }
  equal(vim.bo.filetype, '')
  vim.cmd.bwipeout { bang = true }
end, debug.traceback)
vim.fn.delete(root, 'rf')
if not ok then error(err) end
print 'hex write tests passed'
