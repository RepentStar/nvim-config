-- lua/custom/motion.lua
-- flash.nvim：快速跳转 / Treesitter 选择

local gh = require('custom.util').gh

vim.pack.add { gh 'folke/flash.nvim' }

local ok, flash = pcall(require, 'flash')
if ok then
  flash.setup {
    -- 需要时再打开：'/' 搜索时也显示跳转标签
    -- modes = { search = { enabled = true } },
    modes = {
      char = {
        keys = { 'f', 'F', 'T', ';', ',' },
      },
    },
  }

  -- 主跳转：按 f 或 <leader>j，再输入字符，再按标签键跳过去
  local function flash_jump() require('flash').jump() end
  vim.keymap.set({ 'n', 'x', 'o' }, '<leader>j', flash_jump, { desc = 'Flash jump' })
  vim.keymap.set({ 'n', 'x', 'o' }, 'f', flash_jump, { desc = 'Flash jump' })

  -- Treesitter 选节点（选词/选块很方便）
  vim.keymap.set({ 'n', 'x', 'o' }, '<leader>S', function() require('flash').treesitter() end, { desc = 'Flash Treesitter' })

  -- 操作符等待模式：远程操作，例如 yr + 标签 + iw
  vim.keymap.set('o', 'r', function() require('flash').remote() end, { desc = 'Remote Flash' })

  -- 可视 / 操作符：Treesitter 搜索
  vim.keymap.set({ 'o', 'x' }, 'R', function() require('flash').treesitter_search() end, { desc = 'Treesitter Search' })

  -- 命令行搜索时开关 flash 标签
  vim.keymap.set('c', '<C-s>', function() require('flash').toggle() end, { desc = 'Toggle Flash Search' })
end
