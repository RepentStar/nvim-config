-- Personal configuration entry point.
--
-- Personal options and autocommands load before plugins in init.lua. The
-- remaining personal configuration loads here, with platform integrations last.

require 'custom.keymaps'
require 'custom.hex'

local toolchains = require 'custom.toolchains'

vim.api.nvim_create_user_command(
  'ToolchainInfo',
  function() vim.notify(table.concat(toolchains.summary(), '\n'), vim.log.levels.INFO, { title = 'ToolchainInfo' }) end,
  { desc = 'Show detected language toolchains and automatic installs' }
)

-- You can add your own plugins here or in other files in this directory!
-- See the kickstart.nvim README for more information.
-- Upstream's convenience loader iterates over all Lua files in the plugins directory.
-- `vim.fs.dir()` iteration order is unspecified and must not be relied upon.
-- Keep explicit ordering and toolchain selection here instead.
local plugins = {
  'buffers',
  'debug',
  'editing',
  'formatting',
  'git',
  'illuminate',
  'lint',
  'markdown',
  'minimap',
  'motion',
  'terminal',
  'runner',
  'quickfix',
  'spectre',
  'treesitter_context',
}

if toolchains.enabled 'node' then
  toolchains.copilot_supported_async(function(supported)
    if supported then
      require 'custom.plugins.copilot'
    else
      vim.notify('Copilot 需要 Node.js 22.11+；其他 Node 功能保持启用', vim.log.levels.WARN)
    end
  end)
end
if toolchains.enabled 'java' then plugins[#plugins + 1] = 'java' end
if toolchains.enabled 'python' then plugins[#plugins + 1] = 'notebook' end
if toolchains.enabled 'rust' then plugins[#plugins + 1] = 'rust' end

for _, plugin in ipairs(plugins) do
  require('custom.plugins.' .. plugin)
end

require 'custom.platform.rime'
