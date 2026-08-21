-- lua/custom/runner.lua
-- code_runner.nvim：单文件 / 项目一键运行

local gh = require('custom.util').gh
local get_python_path = require('custom.util').get_python_path

vim.pack.add { gh 'CRAG666/code_runner.nvim' }

-- runner 命令里需要带引号（Windows 路径可能含空格），且 -u 走非缓冲输出
local function runner_python()
  local py = get_python_path(vim.fn.getcwd())
  if py then return ('"%s" -u'):format(py) end
  return 'python -u'
end

local is_win = vim.fn.has 'win32' == 1
-- Windows 没有 /tmp，用 TEMP；Unix 用 /tmp
local tmp = is_win and (vim.env.TEMP or vim.env.TMP or '.') or '/tmp'
-- 路径分隔：code_runner 变量里用 $dir，shell 由 pwsh/cmd 解释
local exe_suffix = is_win and '.exe' or ''

require('code_runner').setup {
  mode = 'toggleterm',
  focus = true,
  startinsert = true,
  term = {
    position = 'bot',
    size = 15,
  },
  float = {
    border = 'curved', -- 与 toggleterm float_opts 风格一致
  },
  -- 保存后再跑，避免跑到未保存内容
  before_run_filetype = function() vim.cmd.write() end,
  filetype = {
    -- Python：走 venv
    python = runner_python,

    -- Lua（配置/小脚本）
    lua = 'nvim -l',

    -- Shell
    sh = 'bash',
    bash = 'bash',
    zsh = 'zsh',
    ps1 = is_win and 'pwsh -NoProfile -File' or 'pwsh -File',

    -- C / C++（单文件）
    c = {
      'cd $dir &&',
      ('gcc $fileName -o %s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },
    cpp = {
      'cd $dir &&',
      ('g++ $fileName -std=c++17 -O2 -o %s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },

    -- Go
    go = 'go run',

    -- JS / TS
    javascript = 'node',
    typescript = 'npx tsx', -- 或 deno run / ts-node，按你环境改

    -- Rust 单文件
    rust = {
      'cd $dir &&',
      'rustc $fileName -o',
      ('%s/$fileNameWithoutExt%s &&'):format(tmp, exe_suffix),
      ('%s/$fileNameWithoutExt%s'):format(tmp, exe_suffix),
    },
  },

  -- 项目级：路径用 Lua pattern，目录末尾写 /.- ；- . 等要 % 转义
  project = {
    -- 示例：某个 ML 项目用 uv run
    -- [ [[D:/work/my%-train/.-]] ] = {
    --   name = 'train',
    --   description = 'uv run train',
    --   command = 'uv run python train.py',
    -- },
    -- 示例：CMake 构建目录
    -- [ [[~/proj/foo/.-]] ] = {
    --   name = 'foo-build',
    --   command = 'cmake --build build && ./build/main',
    -- },
  },
}

-- 键位：leader=Space，与 which-key 的 <leader>r 分组对齐
-- 注意：不要占用已有的 <leader>t*（终端）和 LSP gr*
vim.keymap.set('n', '<leader>rr', '<cmd>RunCode<CR>', { desc = '[R]un code (ft/project)' })
vim.keymap.set('n', '<leader>rf', '<cmd>RunFile<CR>', { desc = '[R]un [F]ile' })
vim.keymap.set('n', '<leader>rp', '<cmd>RunProject<CR>', { desc = '[R]un [P]roject' })
vim.keymap.set('n', '<leader>rc', '<cmd>RunClose<CR>', { desc = '[R]un [C]lose' })
vim.keymap.set('n', '<leader>rF', '<cmd>RunFile float<CR>', { desc = '[R]un file [F]loat' })
vim.keymap.set('n', '<leader>rt', '<cmd>RunFile tab<CR>', { desc = '[R]un file [T]ab' })

pcall(function() require('which-key').add { { '<leader>r', group = '[R]un' } } end)
