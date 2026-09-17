-- Helpers specific to integration tests (tests/integration/*.int.lua).
-- Generic child-process machinery lives in tests/helpers/init.lua.
local IntegrationHelpers = {}

local generic = dofile('tests/helpers/init.lua')

--- Create a child process prepared for launcher integration tests: the
--- `OpencodeDsOmega` user command registered and the real `:Opencode`
--- command stubbed out (so the fallback dispatch never reaches
--- opencode.nvim / docker).
IntegrationHelpers.new_launcher_child = function()
  local child = generic.new_child_neovim()

  child.setup_launcher = function()
    child.setup()

    -- Stub the wrapper's fallback target.
    child.cmd('command! -nargs=* Opencode echo "stub"')

    child.lua(
      [[require('ds_omega.modules.opencode_launcher.commands').create_user_command()]]
    )
  end

  return child
end

IntegrationHelpers.generic = generic

return IntegrationHelpers
