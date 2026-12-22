-- nvim --headless -u NONE -i NONE -n -l tests/spell.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local config = vim.fn.tempname() .. ' spell test'
local stdpath = vim.fn.stdpath
vim.fn.stdpath = function(name) return name == 'config' and config or stdpath(name) end
local source = vim.fs.joinpath(config, 'spell', 'en.utf-8.add')
local compiled = source .. '.spl'
vim.fn.mkdir(vim.fs.dirname(source), 'p')
vim.fn.writefile({ 'xyzzyplugh' }, source)

vim.wo.spell = true
require 'custom.plugins.spell'
assert(vim.fn.filereadable(compiled) == 1, 'The first sync must compile the dictionary')
vim.fn.writefile({ 'xyzzyplugh', 'quuxxyzzy' }, source)
assert(vim.uv.fs_utime(compiled, 1, 1))
package.loaded['custom.plugins.spell'] = nil
require 'custom.plugins.spell'
assert(vim.fn.getftime(compiled) > 1, 'A stale dictionary must be rebuilt')
assert(vim.uv.fs_utime(source, 1, 1))
assert(vim.uv.fs_utime(compiled, 2, 2))
package.loaded['custom.plugins.spell'] = nil
require 'custom.plugins.spell'
assert(vim.fn.getftime(compiled) == 2, 'An up-to-date dictionary must be reused')
assert(not vim.wo.spell, 'Spell checking must be disabled by default')
vim.bo.filetype = 'markdown'
assert(not vim.wo.spell, 'Markdown must preserve the default')
assert(vim.deep_equal(vim.opt.spelllang:get(), { 'en_us', 'cjk' }))
assert(vim.fs.normalize(vim.bo.spellfile):match 'spell/en%.utf%-8%.add$')
vim.fn.maparg('<leader>tS', 'n', false, true).callback()
assert(vim.wo.spell, 'The toggle must enable spell checking')
assert(vim.fn.spellbadword('quuxxyzzy')[1] == '', 'Synced words must be recognized')
vim.bo.filetype = 'gitcommit'
assert(vim.wo.spell, 'Filetype changes must preserve the manual choice')
vim.fn.maparg('<leader>tS', 'n', false, true).callback()
assert(not vim.wo.spell, 'The toggle must disable spell checking')
print 'spell tests passed'
