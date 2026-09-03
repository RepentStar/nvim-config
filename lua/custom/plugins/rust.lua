-- rust.vim provides Rust filetype detection, syntax/indent rules and commands
-- such as :RustFmt, :RustTest, :RustRun and :Cargo.

-- Keep rust.vim's conventional 4-space indentation and 99-column text width.
vim.g.rust_recommended_style = 1

-- Formatting on save is handled centrally by conform.nvim. Leaving this off
-- prevents rustfmt from being invoked twice for the same write.
vim.g.rustfmt_autosave = 0
vim.g.rustfmt_fail_silently = 0

-- Required by rust.vim for all syntax, ftplugin and indent functionality.
vim.cmd 'syntax enable'
vim.cmd 'filetype plugin indent on'

vim.pack.add { require('custom.util').gh 'rust-lang/rust.vim' }
