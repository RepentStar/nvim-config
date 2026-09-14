-- Debug/test extensions and CLI tools installed through Mason.  The list is
-- derived from the host toolchains, so a fresh machine only downloads tools
-- for languages it can actually run.  LSP servers are added separately from
-- custom.lsp in init.lua.
return require('custom.toolchains').tools()
