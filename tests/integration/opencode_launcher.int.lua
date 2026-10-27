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

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      -- setup_launcher resets the mock config file, redirects the production
      -- config at it (fail-fast) and registers the user command.
      child.setup_launcher()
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

T['settings path_map'] = MiniTest.new_set()

local settings_module = 'ds_omega.config.AiAssistance.opencode.settings'
local registry_module = 'ds_omega.modules.opencode_launcher.strategies.registry'
local launcher = helpers.launcher

local write_catalog = function(content)
  launcher.ensure_testdata_dir()
  local f = io.open(launcher.mock_home_bridge_catalog_file, 'w')
  f:write(content)
  f:close()
  launcher.redirect_home_bridge_catalog(child)
  child.lua(
    string.format([[require(%q).reset_catalog_cache()]], registry_module)
  )
end

T['settings path_map']['returns a container safe cwd for an unmapped cwd'] = function()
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

  child.lua(string.format(
    [[
    local cwd = vim.fn.getcwd()
    require(%q).register(
      16045,
      'darkGreen-tangerineDream',
      cwd,
      require('ds_omega.modules.opencode_launcher.strategies.paths').realpath(cwd)
    )
  ]],
    registry_module
  ))

  local result = child.lua_get(string.format(
    [[(function()
    local settings = require(%q)()
    local mapped = settings.server.path_map(vim.fn.getcwd())
    return { mapped = mapped, is_dir = vim.fn.isdirectory(mapped) }
  end)()]],
    settings_module
  ))

  eq(result.mapped, root .. '/container-home/.bookmarks')
  -- The container path is deliberately absent on the host: safe-cwd is
  -- catalog-driven, not host-`fs_stat`-driven.
  eq(result.is_dir, 0)
end

T['settings path_map']['maps a mounted project file through the catalog'] = function()
  write_catalog([[{
    "version": 1,
    "homeDirectory": "/container-home",
    "namespaceRoot": "/container-ns",
    "resolutions": {
      "/container-home/.bookmarks/shared-configs": "/usr/local/ns/_configs"
    }
  }]])

  -- The catalog mock is shared by every strategy name, so register the
  -- session as the base strategy to make it the tie-break winner.
  child.lua(string.format(
    [[
    local cwd = vim.fn.getcwd()
    require(%q).register(
      16045,
      'darkGreen-tangerineDream',
      cwd,
      require('ds_omega.modules.opencode_launcher.strategies.paths').realpath(cwd)
    )
  ]],
    registry_module
  ))

  local result = child.lua_get(string.format(
    [[(function()
    local settings = require(%q)()
    local home = require('ds_omega.constants.env').HOME
    return settings.server.path_map(
      home .. '/.bookmarks/shared-configs/NeoVim_config/init.lua'
    )
  end)()]],
    settings_module
  ))

  eq(result, '/usr/local/ns/_configs/NeoVim_config/init.lua')
end

T['settings path_map']['leaves unmapped files unchanged'] = function()
  write_catalog([[{
    "version": 1,
    "homeDirectory": "/container-home",
    "namespaceRoot": "/container-ns",
    "resolutions": {
      "/container-home/.bookmarks/shared-configs": "/usr/local/ns/_configs"
    }
  }]])

  local result = child.lua_get(string.format(
    [[(function()
    local settings = require(%q)()
    return settings.server.path_map('/tmp/opencode-int-unmapped.lua')
  end)()]],
    settings_module
  ))

  eq(result, '/tmp/opencode-int-unmapped.lua')
end

T['settings path_map']['maps canonical and symlinked cwd identically'] = function()
  local root = child.lua_get([[(function()
    local uv = vim.uv or vim.loop
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/real', 'p')
    uv.fs_symlink(root .. '/real', root .. '/link')
    return root
  end)()]])

  local result = child.lua_get(
    string.format(
      [[(function()
    local paths = require('ds_omega.modules.opencode_launcher.strategies.paths')
    vim.cmd('cd ' .. vim.fn.fnameescape(%q))

    require(%q).register(
      16045,
      'darkGreen-tangerineDream',
      %q,
      %q
    )

    local settings = require(%q)()
    return {
      logical = settings.server.path_map(%q),
      physical = settings.server.path_map(%q),
    }
  end)()]],
      root .. '/link',
      registry_module,
      root .. '/link',
      root .. '/real',
      settings_module,
      root .. '/link',
      root .. '/real'
    )
  )

  eq(result.logical, '/tmp')
  eq(result.physical, '/tmp')
  eq(result.logical, result.physical)
end

T['settings spawn_command'] = MiniTest.new_set()

T['settings spawn_command']['registers directory_real and resets catalog caches'] = function()
  local root = child.lua_get([[(function()
    local uv = vim.uv or vim.loop
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/real', 'p')
    uv.fs_symlink(root .. '/real', root .. '/link')
    return root
  end)()]])

  child.lua(string.format(
    [[
    vim.cmd('cd ' .. vim.fn.fnameescape(%q))

    -- Neovim may canonicalize getcwd(); force the logical spelling so the
    -- test proves directory_real is stored alongside it.
    local logical_cwd = %q
    local original_getcwd = vim.fn.getcwd
    vim.fn.getcwd = function() return logical_cwd end

    local registry = require(%q)
    registry._catalog_cache = { sentinel = true }

    local strategies = require('ds_omega.modules.opencode_launcher.strategies')
    strategies.get_strategy = function()
      return {
        name = 'docker',
        spawn_command = function() return true end,
      }
    end

    local settings = require(%q)()
    settings.server.spawn_command(16045, 'localhost')
    vim.fn.getcwd = original_getcwd
  ]],
    root .. '/link',
    root .. '/link',
    registry_module,
    settings_module
  ))

  local entry = child.lua_get(
    string.format(
      [[(function() return require(%q).load()[tostring(16045)] end)()]],
      registry_module
    )
  )

  eq(entry.mode, 'docker')
  eq(entry.directory, root .. '/link')
  eq(entry.directory_real, root .. '/real')
  eq(
    child.lua_get(
      string.format(
        [[next(require(%q)._catalog_cache) == nil]],
        registry_module
      )
    ),
    true
  )
end

T['settings lock'] = MiniTest.new_set()

T['settings lock']['keeps lock_session_to_directory enabled'] = function()
  eq(
    child.lua_get(
      string.format(
        [[(require(%q)()).lock_session_to_directory]],
        settings_module
      )
    ),
    true
  )
end

return T
