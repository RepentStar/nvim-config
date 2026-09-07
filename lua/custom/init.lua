-- Personal configuration entry point.
--
-- Keep this module as the only custom hook in init.lua.  Core settings are
-- loaded first, followed by plugins in a deterministic order and optional
-- platform integrations last.

require 'custom.options'
require 'custom.keymaps'
require 'custom.autocmds'
require 'custom.hex'

local plugins = {
  'buffers',
  'copilot',
  'debug',
  'editing',
  'formatting',
  'git',
  'java',
  'minimap',
  'motion',
  'notebook',
  'rust',
  'terminal',
  'runner',
  'spectre',
}

for _, plugin in ipairs(plugins) do
  require('custom.plugins.' .. plugin)
end

require 'custom.platform.rime'
