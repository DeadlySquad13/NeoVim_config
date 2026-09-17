-- Integration tests for the `opencode_launcher` module chain:
-- persistence + strategies + commands wired together, running inside
-- a process that mimics how the real config wires them (`create_user_command()`
-- called from `init.lua:setup()`), with `:Opencode` stubbed.
--
-- Run from the repo root (`make test_integration` or
-- `make test_file FILE=tests/integration/opencode_launcher.int.lua`).
local helpers = dofile('tests/integration/helpers/init.lua')

local eq = MiniTest.expect.equality
local child = helpers.new_launcher_child()

--- Redirect CONFIG_FILE of the child to a fresh temp path (as-is testing of
--- the hardcoded stdpath).
local redirect_config_file = function()
  helpers.generic.set_module_field(
    child,
    'ds_omega.modules.opencode_launcher.config',
    'CONFIG_FILE',
    vim.fn.tempname() .. '-opencode_launch_mode'
  )
end

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup_launcher()
      redirect_config_file()
    end,
    post_once = child.stop,
  },
})

T['full module chain'] = MiniTest.new_set()

T['full module chain']['reads default mode through the strategy resolution'] = function()
  -- No launch config file exists yet → default mode must be backed by the
  -- registered 'docker' strategy.
  -- NOTE: `child.lua_get` prepends `return `, so chunks must be expressions.
  local result = child.lua_get([[(function()
    local persistence = require('ds_omega.modules.opencode_launcher.persistence')
    local strategies = require('ds_omega.modules.opencode_launcher.strategies')
    local mode = persistence.read_launch_config()
    local strategy = strategies.get_strategy()

    return { mode = mode, strategy_name = strategy.name }
  end)()]])

  eq(result.mode, 'docker')
  eq(result.strategy_name, 'docker')
end

T['full module chain']['command completion is backed by registered strategies'] = function()
  local variants =
    child.fn.getcompletion('OpencodeDsOmega open_input ', 'cmdline')
  table.sort(variants)

  eq(variants, {
    'darkGreen-tangerineDream',
    'darkGreen-tangerineDream-green',
    'docker',
    'os',
  })
end

T['full module chain']['write via command is readable by strategy lookup'] = function()
  child.cmd('OpencodeDsOmega open_input os')

  local result = child.lua_get([[(function()
    local persistence = require('ds_omega.modules.opencode_launcher.persistence')
    local strategies_base = require('ds_omega.modules.opencode_launcher.strategies.base')
    local strategy = strategies_base.find_best_strategy(persistence.read_launch_config())

    return strategy.name
  end)()]])

  eq(result, 'os')
end

T['full module chain']['fallback dispatch reaches the stubbed Opencode command'] = function()
  -- `:OpencodeDsOmega` with no args must delegate to `:Opencode`.
  child.cmd('OpencodeDsOmega')

  -- The stub echoed 'stub'.
  eq(child.api.nvim_get_vvar('errmsg'), '')
end

return T
