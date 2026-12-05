-- nvim-spectre: project-wide search & replace
-- Requires: ripgrep (rg), sed
-- plenary.nvim is usually already present in kickstart; listed here for safety.

local gh = require('custom.util').gh

local missing = {}
for _, command in ipairs { 'rg', 'sed' } do
  if vim.fn.executable(command) ~= 1 then missing[#missing + 1] = command end
end
if #missing > 0 then
  vim.schedule(function() vim.notify('nvim-spectre 已跳过加载；请安装并加入 PATH：' .. table.concat(missing, ', '), vim.log.levels.WARN) end)
  return
end

vim.pack.add { gh 'nvim-lua/plenary.nvim', gh 'nvim-pack/nvim-spectre' }

require('spectre').setup {
  open_cmd = 'vnew',
  live_update = true,
  is_insert_mode = true,
  default = {
    find = {
      cmd = 'rg',
      options = {},
    },
    replace = {
      cmd = 'sed',
    },
  },
}

local map = vim.keymap.set
local opts = { noremap = true, silent = true }

-- Open Spectre (cwd / project)
map('n', '<leader>sR', function() require('spectre').open() end, vim.tbl_extend('force', opts, { desc = '[S]earch and [R]eplace' }))

require('which-key').add { { '<leader>sR', desc = '[S]earch and [R]eplace' } }
