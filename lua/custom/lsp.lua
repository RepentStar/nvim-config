-- Personal language-server definitions consumed by init.lua.

local get_python_path = require('custom.util').get_python_path
local toolchains = require 'custom.toolchains'

vim.lsp.inlay_hint.enable(true)

-- Extend upstream defaults without replacing Lua's on_init behavior.
---@param servers table<string, vim.lsp.Config>
---@return table<string, vim.lsp.Config>
return function(servers)
  local lua_on_init = servers.lua_ls.on_init
  servers.lua_ls.on_init = function(client)
    lua_on_init(client)
    if client.workspace_folders and client.workspace_folders[1] then
      local path = client.workspace_folders[1].name
      if path ~= vim.fn.stdpath 'config' and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc')) then return end
    end
    vim.list_extend(client.config.settings.Lua.workspace.library, {
      '${3rd}/luv/library',
      '${3rd}/busted/library',
    })
  end

  if toolchains.enabled 'c' then servers.clangd = {} end
  if toolchains.enabled 'go' then servers.gopls = {} end
  if toolchains.enabled 'rust' then servers.rust_analyzer = {} end
  -- typescript-language-server provides semantic features for both JS and TS.
  -- Copilot's language server only supplies AI suggestions.
  if toolchains.enabled 'npm' then servers.ts_ls = {} end

  -- Markdown: goto-definition on `[text](#anchor)` links, `gO` for the outline.
  servers.marksman = {}

  if toolchains.enabled 'python' then
    servers.basedpyright = {
      settings = {
        basedpyright = {
          analysis = {
            diagnosticMode = 'workspace',
            useLibraryCodeForTypes = true,
            autoImportCompletions = true,
            typeCheckingMode = 'standard',
          },
        },
      },
      on_init = function(client)
        local root = (client.workspace_folders and client.workspace_folders[1] and client.workspace_folders[1].name) or vim.fn.getcwd()
        local python = get_python_path(root)
        if not python then return end

        client.settings = vim.tbl_deep_extend('force', client.settings or client.config.settings or {}, {
          python = { pythonPath = python },
        })
        client.config.settings = client.settings
        client:notify('workspace/didChangeConfiguration', { settings = client.settings })
      end,
    }

    servers.ruff = {
      on_attach = function(client) client.server_capabilities.hoverProvider = false end,
      init_options = {
        settings = { lint = { ignore = { 'I', 'UP009', 'CPY', 'ANN' } } },
      },
    }
  end

  return servers
end
