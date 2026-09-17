-- Colocated unit tests for `persistence.lua`. Run from the repo root via
-- `make test` / `make test_file FILE=<this file>` or interactively with
-- `MiniTest.run_file()`.
--
-- Tests run the production module as-is. `CONFIG_FILE` (hardcoded to
-- `stdpath('data')` in config.lua, i.e. the file the user's day-to-day
-- config really uses) is redirected to the mock location under
-- tests/testdata, which never touches the real file.
local launcher_helpers = dofile('tests/helpers/opencode_launcher.lua')
local helpers = launcher_helpers.generic

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

--- Redirect CONFIG_FILE of the child to the mock location (fails fast if
--- the override did not take effect inside the child).
local redirect_config_file = function()
  launcher_helpers.reset_mock_config_file()
  launcher_helpers.redirect_config_file(child)
end

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
      -- Redirect CONFIG_FILE before any read/write in the case.
      redirect_config_file()
    end,
    post_once = child.stop,
  },
})

T['read_launch_config()'] = MiniTest.new_set()

T['read_launch_config()']['returns default mode when file is missing'] = function()
  eq(
    child.lua_get(
      [[require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()]]
    ),
    'docker'
  )
end

T['read_launch_config()']['returns written mode'] = function()
  child.lua(
    [[require('ds_omega.modules.opencode_launcher.persistence').write_launch_config('os')]]
  )

  eq(
    child.lua_get(
      [[require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()]]
    ),
    'os'
  )
end

T['read_launch_config()']['returns default mode for empty file'] = function()
  child.lua(
    [[require('ds_omega.modules.opencode_launcher.persistence').write_launch_config('')]]
  )

  eq(
    child.lua_get(
      [[require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()]]
    ),
    'docker'
  )
end

T['read_launch_config()']['strips whitespace and newlines'] = function()
  -- Write via `io` (same mechanism as production's `write_launch_config`):
  -- `vim.fn.writefile` mangles embedded '\n' into '\0' when called from Lua
  -- in this Neovim build, so it must not be used to prepare file content.
  child.lua([[
    local path = require('ds_omega.modules.opencode_launcher.config').CONFIG_FILE
    local f = io.open(path, 'w')
    f:write('  ')
    f:write('os')
    f:write(string.char(10))
    f:close()
  ]])

  eq(
    child.lua_get(
      [[require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()]]
    ),
    'os'
  )
end

T['write_launch_config()'] = MiniTest.new_set()

T['write_launch_config()']['is a no-op (no error) for unwritable path'] = function()
  -- Redirect into a non-existent directory: `io.open(_, 'w')` fails and the
  -- module only notifies, so this must not throw.
  helpers.set_module_field(
    child,
    'ds_omega.modules.opencode_launcher.config',
    'CONFIG_FILE',
    '/nonexistent_dir_xyz/opencode_launch_mode'
  )

  -- Same process as production: calling the wrapped function must not throw.
  child.lua(
    [[require('ds_omega.modules.opencode_launcher.persistence').write_launch_config('os')]]
  )

  -- The file must not have been created.
  eq(child.fn.filereadable('/nonexistent_dir_xyz/opencode_launch_mode'), 0)
end

return T
