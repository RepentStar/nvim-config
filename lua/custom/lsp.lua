-- Personal language-server definitions consumed by init.lua.

local get_python_path = require('custom.util').get_python_path
local toolchains = require 'custom.toolchains'

vim.lsp.inlay_hint.enable(true)

---@param servers table<string, vim.lsp.Config>
---@return table<string, vim.lsp.Config>
return function(servers)
  -- StyLua runs through conform; upstream's server entry would also be enabled by vim.lsp.
  servers.stylua = nil
  servers.lua_ls.on_init = function(client)
    client.server_capabilities.documentFormattingProvider = false
    local workspace = client.workspace_folders and client.workspace_folders[1] and client.workspace_folders[1].name or client.root_dir
    if not workspace then return end

    local function normalize(path)
      path = vim.fs.normalize(vim.uv.fs_realpath(path) or path)
      return vim.fn.has 'win32' == 1 and path:lower() or path
    end
    if normalize(workspace) ~= normalize(vim.fn.stdpath 'config') then return end

    local current_settings = client.settings or client.config.settings or {}
    current_settings.Lua = vim.tbl_deep_extend('force', current_settings.Lua or {}, {
      runtime = {
        version = 'LuaJIT',
        path = { 'lua/?.lua', 'lua/?/init.lua' },
      },
      workspace = {
        checkThirdParty = false,
        library = {
          vim.env.VIMRUNTIME,
          '${3rd}/luv/library',
          '${3rd}/busted/library',
        },
      },
    })
    client.settings = current_settings
    client.config.settings = current_settings
    if client.notify then client:notify('workspace/didChangeConfiguration', { settings = client.settings }) end
  end

  if toolchains.enabled 'c' then servers.clangd = {} end
  if toolchains.enabled 'go' then servers.gopls = {} end
  if toolchains.enabled 'rust' then servers.rust_analyzer = {} end
  -- typescript-language-server provides semantic features for both JS and TS.
  -- Copilot's language server only supplies AI suggestions.
  if toolchains.enabled 'npm' then servers.ts_ls = {} end

  -- 官方 server 经 npm 分发；mlint 诊断需要本机 MATLAB。
  -- installPath 取 PATH 中 matlab 可执行文件的上两级目录（<install>/bin/matlab）。
  if toolchains.enabled 'matlab' and toolchains.enabled 'npm' then
    local matlab = vim.fn.exepath 'matlab'
    local install_path = matlab ~= '' and vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(matlab))) or nil
    -- Windows 的 TEMP 常是 8.3 短路径，libuv fs-event 在短路径上断言崩溃
    -- （src/win/fs-event.c:72）。server 用 os.tmpdir() 建 watch 目录，需要长路径。
    local cmd_env
    if vim.fn.has 'win32' == 1 then
      local temp = vim.env.TEMP and vim.uv.fs_realpath(vim.env.TEMP) or nil
      if temp then cmd_env = { TEMP = temp, TMP = temp } end
    end
    servers.matlab_ls = {
      cmd_env = cmd_env,
      settings = {
        MATLAB = {
          indexWorkspace = true, -- 跳转/补全依赖工作区索引
          installPath = install_path,
          telemetry = false,
        },
      },
    }
  end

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
