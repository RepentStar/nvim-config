-- Personal blink.cmp options consumed by init.lua.

return {
  keymap = {
    preset = 'super-tab',
    ['<Up>'] = { 'select_prev', 'fallback' },
    ['<Down>'] = { 'select_next', 'fallback' },
    ['<C-j>'] = { 'select_next', 'fallback' },
    ['<C-k>'] = { 'select_prev', 'fallback' },
  },
  cmdline = {
    keymap = { preset = 'inherit' },
    completion = { menu = { auto_show = true } },
  },
  appearance = { nerd_font_variant = 'mono' },
  completion = {
    menu = { border = 'single' },
    documentation = { auto_show = false, auto_show_delay_ms = 500, window = { border = 'single' } },
  },
  sources = { default = { 'lsp', 'path', 'snippets', 'buffer' } },
  snippets = { preset = 'luasnip' },
  fuzzy = { implementation = 'prefer_rust_with_warning' },
  signature = {
    enabled = true,
    window = { border = 'single', show_documentation = true },
  },
}
