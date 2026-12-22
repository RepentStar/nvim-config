vim.opt.spell = false
vim.opt.spelllang = { 'en_us', 'cjk' }
local spellfile = vim.fs.joinpath(vim.fn.stdpath 'config', 'spell', 'en.utf-8.add')
vim.opt.spellfile = spellfile

-- Only the word list is tracked. Rebuild the local dictionary after a sync.
local function newer(a, b)
  if a.sec ~= b.sec then return a.sec > b.sec end
  return a.nsec > b.nsec
end

local source = vim.uv.fs_stat(spellfile)
local compiled = vim.uv.fs_stat(spellfile .. '.spl')
if source and (not compiled or newer(source.mtime, compiled.mtime)) then
  local ok, err = pcall(vim.cmd, 'silent mkspell! ' .. vim.fn.fnameescape(spellfile))
  if not ok then vim.notify('Failed to compile spelling dictionary: ' .. tostring(err), vim.log.levels.WARN) end
end

vim.keymap.set('n', '<leader>tS', function() vim.wo.spell = not vim.wo.spell end, { desc = '[T]oggle [S]pell checking' })
