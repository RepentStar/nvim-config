-- 暖色复古风格：实体边框、不透明浮窗，复古终端质感。

vim.o.termguicolors = true
vim.o.winborder = 'single'
vim.o.pumblend = 0
vim.o.winblend = 0

vim.diagnostic.config { float = { border = 'single' } }

-- gruvbox 默认把 inlay hint 链到 Comment（无底纹）、同词引用链到黄/橙粗体（改字色），
-- 且 String 与 Function 同绿、操作符/括号/内置函数同橙；这里按旧主题习惯覆盖。
local function apply_highlights()
  local p = require('gruvbox').palette
  local hl = vim.api.nvim_set_hl

  -- 自动补全的类型注解等 inlay hint：灰色底纹，与真实代码区分
  hl(0, 'LspInlayHint', { fg = p.gray, bg = p.dark1 })

  -- 同词引用（vim-illuminate / LSP reference）：底纹凸出，不改文本颜色
  for _, group in ipairs {
    'IlluminatedWordText',
    'IlluminatedWordRead',
    'IlluminatedWordWrite',
    'LspReferenceText',
    'LspReferenceRead',
    'LspReferenceWrite',
  } do
    hl(0, group, { bg = p.dark2 })
  end

  -- 语法区分度：函数用水色与字符串的绿分开，操作符/括号退为浅色避免与内置函数的橙混淆
  hl(0, 'Function', { fg = p.bright_aqua, bold = true })
  hl(0, 'Operator', { fg = p.light1 })
  hl(0, 'Delimiter', { fg = p.light4 })
end

apply_highlights()
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('custom-ui-highlights', { clear = true }),
  pattern = 'gruvbox',
  callback = apply_highlights,
})
