-- Colocated unit tests for `strategies/config.lua` and `strategies/base.lua`.
-- Run from the repo root; see persistence.test.lua for the general setup.
--
-- NOTE: never invoke real strategy commands (docker/invoke/os) here - only
-- name formatting and fallback logic.
--
-- NOTE: `child.lua_get` prepends `return `, so all chunks below are wrapped
-- in `(function() ... end)()` to allow local declarations inside.
local launcher_helpers = dofile('tests/helpers/opencode_launcher.lua')
local helpers = launcher_helpers.generic

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
      launcher_helpers.reset_mock_config_file()
      launcher_helpers.redirect_config_file(child)
      launcher_helpers.reset_mock_registry_files()
      launcher_helpers.redirect_registry_files(child)
      launcher_helpers.ensure_testdata_dir()
      pcall(os.remove, launcher_helpers.mock_home_bridge_catalog_file)
      launcher_helpers.redirect_home_bridge_catalog(child)
      child.lua(
        [[require('ds_omega.modules.opencode_launcher.strategies.registry').reset_catalog_cache()]]
      )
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

T['base.get_path_context()'] = MiniTest.new_set()

T['base.get_path_context()']['labels only the exact session directory'] = function()
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream', vim.fn.getcwd())]],
      'ds_omega.modules.opencode_launcher.strategies.registry'
    )
  )

  local result = child.lua_get([[(function()
    local base = require('ds_omega.modules.opencode_launcher.strategies.base')
    local cwd = vim.fn.getcwd()
    local strategy, context = base.get_path_context(cwd)
    local child_strategy, child_context = base.get_path_context(cwd .. '/lua/x.lua')
    return {
      exact_session = context.is_session_directory,
      child_session = child_context.is_session_directory,
      exact_strategy = strategy.name,
      child_strategy = child_strategy.name,
      delegated = base.get_strategy_for_path(cwd).name,
    }
  end)()]])

  eq(result.exact_session, true)
  eq(result.child_session, false)
  eq(result.exact_strategy, 'darkGreen-tangerineDream')
  eq(result.child_strategy, 'darkGreen-tangerineDream')
  eq(result.delegated, 'darkGreen-tangerineDream')
end

T['base.create_custom_strategy()']['preserves safe_cwd'] = function()
  local result = child.lua_get([[(function()
    local base = require('ds_omega.modules.opencode_launcher.strategies.base')
    local string_strategy = base.create_custom_strategy({
      name = 'custom-string',
      safe_cwd = '/custom-safe',
    })
    local provider = function() return '/provider-safe' end
    local function_strategy = base.create_custom_strategy({
      name = 'custom-function',
      safe_cwd = provider,
    })
    return {
      string_value = string_strategy.safe_cwd,
      function_preserved = function_strategy.safe_cwd == provider,
      function_value = function_strategy.safe_cwd(),
    }
  end)()]])

  eq(result.string_value, '/custom-safe')
  eq(result.function_preserved, true)
  eq(result.function_value, '/provider-safe')
end

T['strategy path_map'] = MiniTest.new_set()

local write_catalog = function(content)
  launcher_helpers.ensure_testdata_dir()
  local f = io.open(launcher_helpers.mock_home_bridge_catalog_file, 'w')
  f:write(content)
  f:close()
  launcher_helpers.redirect_home_bridge_catalog(child)
  child.lua(
    [[require('ds_omega.modules.opencode_launcher.strategies.registry').reset_catalog_cache()]]
  )
end

T['strategy path_map']['base maps a mounted project path'] = function()
  write_catalog([[{
    "version": 1,
    "homeDirectory": "/container-home",
    "namespaceRoot": "/container-ns",
    "resolutions": {
      "/container-home/.bookmarks/shared-configs": "/usr/local/ns/_configs"
    }
  }]])

  local result = child.lua_get([[(function()
    local home = require('ds_omega.constants.env').HOME
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'darkGreen-tangerineDream' then
        return strategy:path_map(
          home .. '/.bookmarks/shared-configs/NeoVim_config/init.lua'
        )
      end
    end
  end)()]])

  eq(result, '/usr/local/ns/_configs/NeoVim_config/init.lua')
end

T['strategy path_map']['base maps an unmapped cwd to container_home/.bookmarks'] = function()
  local root = child.lua_get('vim.fn.tempname()')

  write_catalog(
    string.format(
      [[{
      "version": 1,
      "homeDirectory": %q,
      "namespaceRoot": %q,
      "resolutions": {
        "%s/.bookmarks/__safe_cwd_probe__": "/h/probe"
      }
    }]],
      root .. '/container-home',
      root .. '/container-ns',
      root .. '/container-home'
    )
  )

  local result = child.lua_get([[(function()
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'darkGreen-tangerineDream' then
        return strategy:path_map(vim.fn.getcwd(), {
          is_session_directory = true,
        })
      end
    end
  end)()]])

  eq(result, root .. '/container-home/.bookmarks')
end

T['strategy path_map']['base leaves an unmapped file unchanged'] = function()
  write_catalog([[{
    "version": 1,
    "homeDirectory": "/container-home",
    "namespaceRoot": "/container-ns",
    "resolutions": {
      "/container-home/.bookmarks/shared-configs": "/usr/local/ns/_configs"
    }
  }]])

  local result = child.lua_get([[(function()
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'darkGreen-tangerineDream' then
        return strategy:path_map('/tmp/opencode-unmapped-file.lua')
      end
    end
  end)()]])

  eq(result, '/tmp/opencode-unmapped-file.lua')
end

T['strategy path_map']['green maps cwd to /app and declares /app safe cwd'] = function()
  local result = child.lua_get([[(function()
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'darkGreen-tangerineDream-green' then
        return {
          mapped = strategy:path_map(vim.fn.getcwd() .. '/lua/x.lua'),
          safe_cwd = strategy.safe_cwd,
        }
      end
    end
  end)()]])

  eq(result.mapped, '/app/lua/x.lua')
  eq(result.safe_cwd, '/app')
end

T['strategy path_map']['docker maps cwd to /app and declares /app safe cwd'] = function()
  local result = child.lua_get([[(function()
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'docker' then
        return {
          mapped = strategy:path_map(vim.fn.getcwd() .. '/lua/x.lua'),
          safe_cwd = strategy.safe_cwd,
        }
      end
    end
  end)()]])

  eq(result.mapped, '/app/lua/x.lua')
  eq(result.safe_cwd, '/app')
end

T['strategy path_map']['os is an identity mapping without a container safe cwd'] = function()
  local result = child.lua_get([[(function()
    local config = require('ds_omega.modules.opencode_launcher.strategies.config')
    for _, strategy in ipairs(config.strategies) do
      if strategy.name == 'os' then
        return {
          mapped = strategy:path_map('/a/b'),
          safe_cwd = strategy.safe_cwd,
        }
      end
    end
  end)()]])

  eq(result.mapped, '/a/b')
  eq(result.safe_cwd, nil)
end

return T
