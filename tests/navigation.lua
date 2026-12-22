-- nvim --headless -u NONE -i NONE -n -l tests/navigation.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.g.mapleader = ' '

local packs = 0
local yazi_calls = {}
local setup_opts
vim.pack.add = function() packs = packs + 1 end
package.loaded.yazi = {
  setup = function(opts) setup_opts = opts end,
  yazi = function(_, cwd) yazi_calls[#yazi_calls + 1] = { cwd = cwd } end,
}
local visits = 0
package.loaded['mini.visits'] = {
  setup = function() end,
  select_path = function() visits = visits + 1 end,
}

require 'custom.plugins.navigation'
assert(packs == 0 and vim.fn.exists ':Yazi' == 2)
local open = vim.fn.maparg('<leader>y', 'n', false, true).callback
local executable, notify = vim.fn.executable, vim.notify
local available = false
vim.fn.executable = function(name)
  if name == 'yazi' then return available and 1 or 0 end
  return executable(name)
end
local warning
vim.notify = function(message) warning = message end
open()
vim.notify = notify
assert(warning and warning:find 'Yazi' and packs == 0 and #yazi_calls == 0)
assert(vim.fn.exists ':Yazi' == 2, 'Missing executable must leave the lazy command available for retry')

available = true
open()
vim.fn.executable = executable
assert(packs == 1 and #yazi_calls == 1 and yazi_calls[1].cwd == nil, vim.inspect { packs = packs, calls = yazi_calls })
assert(setup_opts.open_for_directories == false)
vim.fn.maparg('<leader>Y', 'n', false, true).callback()
assert(packs == 1 and yazi_calls[2].cwd == vim.fn.getcwd())
vim.fn.maparg('<leader>sv', 'n', false, true).callback()
assert(visits == 1)
print 'navigation tests passed'
