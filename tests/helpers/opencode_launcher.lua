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

Helpers.generic = generic

return Helpers
