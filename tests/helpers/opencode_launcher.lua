-- Test helpers specific to the `opencode_launcher` module. Shared by both
-- colocated unit tests and tests/integration (which is why they live in the
-- generic tests/helpers directory rather than tests/integration/helpers).
--
-- The production module persists the last launch mode to
-- `vim.fn.stdpath('data') .. '/opencode_launch_mode'` - the file the user
-- really uses day-to-day. Tests must NEVER touch it: instead they use a mock
-- location under tests/testdata/ and redirect the production config there.
local generic =
  dofile(debug.getinfo(1, 'S').source:sub(2):match('^(.*)/') .. '/init.lua')

local Helpers = {}

-- # Mock config location -------------------------------------------------------

--- Directory with well-known mock files for this module (kept in git via the
--- mock file itself).
Helpers.testdata_dir = generic.root() .. '/tests/testdata/opencode_launcher'

--- Mock replacement for `config.CONFIG_FILE` (empty content means "not yet
--- configured", which maps to DEFAULT_LAUNCH_MODE).
Helpers.mock_config_file = Helpers.testdata_dir .. '/opencode_launch_mode'

-- Mock replacement for the launcher-owned strategy registry
-- (`config.STRATEGY_MAPPINGS_FILE`).
Helpers.mock_registry_file = Helpers.testdata_dir
  .. '/opencode_strategy_mappings.json'

-- Mock replacement for the READ-ONLY plugin port mappings
-- (`config.OPENCODE_PLUGIN_MAPPINGS_FILE`). Content `{"<port>"; {...}}` --
-- entries mark ports as alive ("the plugin knows about them").
Helpers.mock_plugin_mappings_file = Helpers.testdata_dir
  .. '/opencode_port_mappings.json'

--- Reset the mock file to an empty state (fresh default in every case).
Helpers.reset_mock_config_file = function()
  local f = io.open(Helpers.mock_config_file, 'w')
  f:write('')
  f:close()
end

--- Redirect the production config module (inside the child process) at the
--- mock location and FAIL FAST (inside the child, before any assertion) if
--- the override did not take effect - otherwise a broken redirect would
--- silently test against the user's real persistent file.
---@param child (table)
Helpers.redirect_config_file = function(child)
  child.lua(string.format(
    [[
    local config = require('ds_omega.modules.opencode_launcher.config')
    config.CONFIG_FILE = %q

    assert(
      config.CONFIG_FILE == %q,
      'Launch config mock was not applied, got ' .. vim.inspect(config.CONFIG_FILE)
    )
  ]],
    Helpers.mock_config_file,
    Helpers.mock_config_file
  ))
end

--- Reset all registry-related mock files to pristine content ({}: empty
--- registry; empty plugin port mappings: no ports known to the plugin).
Helpers.reset_mock_registry_files = function()
  vim.fn.mkdir(Helpers.testdata_dir, 'p')

  local f1 = io.open(Helpers.mock_registry_file, 'w')
  f1:write('{}')
  f1:close()

  local f2 = io.open(Helpers.mock_plugin_mappings_file, 'w')
  f2:write('{}')
  f2:close()
end

--- Redirect both registry-related config fields at mock locations (fail fast
--- inside the child, same rationale as `redirect_config_file`). Optionally
--- point the plugin mappings at a nonexistent path to simulate "the plugin
--- never ran".
---@param child (table)
---@param opts? ({ plugin_file_missing: boolean }|nil)
Helpers.redirect_registry_files = function(child, opts)
  local plugin_path = opts
      and opts.plugin_file_missing
      and '/nonexistent_dir_xyz/opencode_port_mappings.json'
    or Helpers.mock_plugin_mappings_file

  child.lua(
    string.format(
      [[
    local config = require('ds_omega.modules.opencode_launcher.config')
    config.STRATEGY_MAPPINGS_FILE = %q
    config.OPENCODE_PLUGIN_MAPPINGS_FILE = %q

    assert(
      config.STRATEGY_MAPPINGS_FILE == %q and config.OPENCODE_PLUGIN_MAPPINGS_FILE == %q,
      'Registry mocks were not applied, got ' .. vim.inspect(config)
    )
  ]],
      Helpers.mock_registry_file,
      plugin_path,
      Helpers.mock_registry_file,
      plugin_path
    )
  )
end

-- Mock replacement for the runtime-home-bridge catalog artifact (normally at
-- `/zsalt/var-/<systemBaseName>@<systemName>/share/runtime-home-bridge/catalog.json`,
-- which does not exist in the test environment).
Helpers.mock_home_bridge_catalog_file = Helpers.testdata_dir
  .. '/home_bridge_catalog.json'

--- Ensure the testdata directory exists (mock files are recreated freely).
Helpers.ensure_testdata_dir = function()
  vim.fn.mkdir(Helpers.testdata_dir, 'p')
end

--- Redirect `config.get_home_bridge_catalog_path` (inside the child) at the
--- mock catalog location, fail-fast like the other redirects.
---@param child (table)
Helpers.redirect_home_bridge_catalog = function(child)
  child.lua(
    string.format(
      [[
    local config = require('ds_omega.modules.opencode_launcher.config')
    config.get_home_bridge_catalog_path = function()
      return %q
    end

    assert(
      config.get_home_bridge_catalog_path('whatever') == %q,
      'Home-bridge catalog mock was not applied'
    )
  ]],
      Helpers.mock_home_bridge_catalog_file,
      Helpers.mock_home_bridge_catalog_file
    )
  )
end

Helpers.generic = generic

return Helpers
