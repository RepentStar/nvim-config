-- nvim --headless -u NONE -i NONE -n -l tests/compiler.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

local original_exepath = vim.fn.exepath
local available = {}
vim.fn.exepath = function(name) return available[name] or '' end

local compiler = require 'custom.compiler'
available = { gcc = 'C:/tools/gcc.exe', clang = 'C:/tools/clang.exe', cl = 'C:/tools/cl.exe' }
assert(compiler.select('c').executable == available.gcc)
available = { clang = 'C:/tools/clang.exe', cl = 'C:/tools/cl.exe' }
assert(compiler.select('c').executable == available.clang)
available = { cl = 'C:/tools/cl.exe' }
assert(compiler.select('cpp').family == 'msvc')

local msvc = compiler.command('cpp', 'C:/work space/main.cpp', 'C:/tmp space/main.exe', true)
assert(msvc[1] == available.cl and msvc[2] == 'C:/work space/main.cpp')
assert(vim.tbl_contains(msvc, '/std:c++17') and vim.tbl_contains(msvc, '/EHsc'))
assert(vim.tbl_contains(msvc, '/Zi') and vim.tbl_contains(msvc, '/Od'))
assert(vim.tbl_contains(msvc, '/Fe:C:/tmp space/main.exe'))
assert(vim.tbl_contains(msvc, '/Fo:C:/tmp space/main.exe.obj'))

local msvc_c = compiler.command('c', 'C:/work space/main.c', 'C:/tmp space/main.exe', false)
assert(vim.tbl_contains(msvc_c, '/std:c17') and vim.tbl_contains(msvc_c, '/O2'))
assert(not vim.tbl_contains(msvc_c, '/std:c++17') and not vim.tbl_contains(msvc_c, '/EHsc'))

available = { ['g++'] = 'C:/tools/g++.exe' }
local gnu = compiler.command('cpp', 'main.cpp', 'main.exe', false)
assert(gnu[1] == available['g++'])
assert(vim.tbl_contains(gnu, '-O2') and vim.tbl_contains(gnu, '-std=c++17'))
assert(not vim.tbl_contains(gnu, '-g'))
assert(gnu[#gnu - 1] == '-o' and gnu[#gnu] == 'main.exe')

available = {}
assert(compiler.select 'c' == nil)
assert(compiler.command('c', 'main.c', 'main', false) == nil)
vim.fn.exepath = original_exepath
print 'compiler selection tests passed'
