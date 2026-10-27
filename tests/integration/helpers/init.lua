-- Helpers specific to integration tests (tests/integration/*.int.lua).
-- Generic child-process machinery lives in tests/helpers/init.lua; the
-- opencode_launcher-specific mock-location redirect lives in
-- tests/helpers/opencode_launcher.lua.
local this_dir = debug.getinfo(1, 'S').source:sub(2):match('^(.*)/')

local generic = dofile(this_dir .. '/../../helpers/init.lua')
local launcher = dofile(this_dir .. '/../../helpers/opencode_launcher.lua')

local IntegrationHelpers = {}

--- Create a child process prepared for launcher integration tests: the
--- `OpencodeDsOmega` user command registered, the real `:Opencode` command
--- stubbed out (so the fallback dispatch never reaches opencode.nvim /
--- docker) and the persistent config redirected to the mock location.
IntegrationHelpers.new_launcher_child = function()
  local child = generic.new_child_neovim()

  child.setup_launcher = function()
    child.setup()

    -- Redirect the launch config BEFORE the command (and thus any of the
    -- launcher modules) is loaded, so nothing can ever read the real file.
    launcher.reset_mock_config_file()
    launcher.redirect_config_file(child)

    -- The registry and catalog are also redirected: path_map/spawn tests must
    -- never read or write the user's real files.
    launcher.reset_mock_registry_files()
    launcher.redirect_registry_files(child)
    launcher.ensure_testdata_dir()
    pcall(os.remove, launcher.mock_home_bridge_catalog_file)
    launcher.redirect_home_bridge_catalog(child)
    child.lua(
      [[require('ds_omega.modules.opencode_launcher.strategies.registry').reset_catalog_cache()]]
    )

    -- Stub the wrapper's fallback target.
    child.cmd('command! -nargs=* Opencode echo "stub"')

    child.lua(
      [[require('ds_omega.modules.opencode_launcher.commands').create_user_command()]]
    )
  end

  return child
end

IntegrationHelpers.generic = generic
IntegrationHelpers.launcher = launcher

return IntegrationHelpers
