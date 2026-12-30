-- nvim --headless -u NONE -i NONE -n -l tests/windows_input.lua
if vim.fn.has 'win32' ~= 1 then return end
vim.opt.rtp:prepend(vim.fn.getcwd())

local api = vim.api
vim.env.WT_SESSION = 'test'
api.nvim_ui_send = nil
require 'custom.autocmds'

local sent = {}
api.nvim_ui_send = function(data) table.insert(sent, data) end
for _, event in ipairs { 'UIEnter', 'VimLeavePre' } do
  api.nvim_exec_autocmds(event, { group = 'custom-config' })
end
assert(vim.deep_equal(sent, { '\027[?9001l', '\027[?9001l' }))
print 'Windows terminal input tests passed'
