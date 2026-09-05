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
