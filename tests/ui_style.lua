-- nvim --headless -i NONE -n -c "luafile tests/ui_style.lua" +qa!
assert(vim.g.colors_name == 'gruvbox', 'colorscheme must be gruvbox')
assert(package.loaded['gruvbox'], 'gruvbox.nvim must load at startup')
assert(vim.o.termguicolors, 'termguicolors must be enabled')
assert(vim.o.winborder == 'single', 'winborder must be single')
assert(vim.o.pumblend == 0, 'pumblend must stay opaque')
assert(vim.o.winblend == 0, 'winblend must stay opaque')
assert(vim.diagnostic.config().float.border == 'single', 'diagnostic float border must be single')
assert(vim.o.statusline:find('MiniStatusline', 1, true), 'mini.statusline must drive the statusline')

local blink = require 'custom.completion'
assert(blink.completion.menu.border == 'single', 'blink menu border must be single')
assert(blink.completion.documentation.window.border == 'single', 'blink documentation border must be single')
assert(blink.signature.window.border == 'single', 'blink signature border must be single')

local function hl(name) return vim.api.nvim_get_hl(0, { name = name, link = false }) end
assert(hl('LspInlayHint').bg, 'inlay hints must keep a shaded background')
for _, group in ipairs { 'IlluminatedWordText', 'IlluminatedWordRead', 'IlluminatedWordWrite', 'LspReferenceText', 'LspReferenceRead', 'LspReferenceWrite' } do
  assert(hl(group).bg and not hl(group).fg, group .. ' must shade background without changing text color')
end
assert(hl('Function').fg ~= hl('String').fg, 'functions and strings must use distinct colors')

print 'UI style tests passed'
