-- Colocated unit tests for `strategies/config.lua` and `strategies/base.lua`.
-- Run from the repo root; see persistence.test.lua for the general setup.
--
-- NOTE: never invoke real strategy commands (docker/invoke/os) here - only
-- name formatting and fallback logic.
--
-- NOTE: `child.lua_get` prepends `return `, so all chunks below are wrapped
-- in `(function() ... end)()` to allow local declarations inside.
local helpers = dofile('tests/helpers/init.lua')

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
    end,
    post_once = child.stop,
  },
})

T['config.sanitize_container_name()'] = MiniTest.new_set({
  parametrize = { { 'a@#b' }, { '@#@@' }, { 'clean-name' } },
})

T['config.sanitize_container_name()']['strips @ and #'] = function(name)
  -- Wrap in parentheses to truncate the second `gsub` return value.
  eq(
    child.lua_get(string.format(
      [[(function()
  local r = require('ds_omega.modules.opencode_launcher.strategies.config').sanitize_container_name('%s')

  return (r)
end)()]],
      name
    )),
    (name:gsub('[@#]', ''))
  )
end

T['config.get_container_name()'] = MiniTest.new_set()

T['config.get_container_name()']['formats and sanitizes'] = function()
  eq(
    child.lua_get(
      [[(function() local r = require('ds_omega.modules.opencode_launcher.strategies.config').get_container_name('a@#', 'x#'); return (r) end)()]]
    ),
    'AiAssistance__a__x'
  )
end

T['config.get_container_suffix()'] = MiniTest.new_set()

T['config.get_container_suffix()']['uses lowercased current dir basename'] = function()
  -- '/tmp' has a trivial basename in any environment.
  child.cmd('cd /tmp')

  eq(
    child.lua_get(
      [[(function() local r = require('ds_omega.modules.opencode_launcher.strategies.config').get_container_suffix(); return (r) end)()]]
    ),
    'NeoVim-tmp'
  )
end

T['base.get_available_strategies()'] = MiniTest.new_set()

T['base.get_available_strategies()']['returns all registered strategy names'] = function()
  eq(
    child.lua_get(
      [[require('ds_omega.modules.opencode_launcher.strategies').get_available_strategies()]]
    ),
    {
      'os',
      'docker',
      'darkGreen-tangerineDream-green',
      'darkGreen-tangerineDream',
    }
  )
end

T['base.find_best_strategy()'] = MiniTest.new_set()

T['base.find_best_strategy()']['falls back to a custom strategy for unknown mode'] = function()
  local fallback = child.lua_get([[(function()
    local strategies_base = require('ds_omega.modules.opencode_launcher.strategies.base')
    local s = strategies_base.find_best_strategy('nonexistent-mode')

    return {
      name = s.name,
      path_map_is_default = s.path_map == strategies_base.DEFAULT_PATH_MAP,
    }
  end)()]])

  eq(fallback.name, 'docker') -- DEFAULT_LAUNCH_MODE from config.lua
  eq(fallback.path_map_is_default, true)
end

T['base.find_best_strategy()']['returns registered strategy for known mode'] = function()
  local name = child.lua_get(
    [[(function() return require('ds_omega.modules.opencode_launcher.strategies.base').find_best_strategy('os').name end)()]]
  )

  eq(name, 'os')
end

T['base.create_custom_strategy()'] = MiniTest.new_set()

T['base.create_custom_strategy()']['fills DEFAULT_* fields for empty config'] = function()
  local result = child.lua_get([[(function()
    local strategies_base = require('ds_omega.modules.opencode_launcher.strategies.base')
    local s = strategies_base.create_custom_strategy({})

    return {
      name = s.name,
      path_map = s.path_map == strategies_base.DEFAULT_PATH_MAP,
    }
  end)()]])

  eq(result.name, 'custom')
  eq(result.path_map, true)
end

T['base.DEFAULT_PATH_MAP()'] = MiniTest.new_set()

T['base.DEFAULT_PATH_MAP()']['is an identity mapping'] = function()
  eq(
    child.lua_get(
      [[(function() local r = require('ds_omega.modules.opencode_launcher.strategies.base').DEFAULT_PATH_MAP(nil, '/a/b'); return (r) end)()]]
    ),
    '/a/b'
  )
end

return T
