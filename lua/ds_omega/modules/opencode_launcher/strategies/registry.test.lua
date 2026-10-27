-- Colocated unit tests for `strategies/registry.lua` (per-session strategy
-- registry, see docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md).
--
-- Both state files are redirected at mock locations under tests/testdata:
-- the launcher-owned registry AND the plugin's opencode_port_mappings.json
-- (read-only in production) - tests must never touch the real files.
local launcher_helpers = dofile('tests/helpers/opencode_launcher.lua')
local helpers = launcher_helpers.generic

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local registry = 'ds_omega.modules.opencode_launcher.strategies.registry'
local base = 'ds_omega.modules.opencode_launcher.strategies.base'

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
      launcher_helpers.reset_mock_registry_files()
      launcher_helpers.redirect_registry_files(child)
    end,
    post_once = child.stop,
  },
})

-- Prepare a JSON file via `io` (NOT `vim.fn.writefile`, which mangles
-- content in this Neovim build when called from Lua).
local write_json = function(path, content)
  child.lua(string.format(
    [[
    local f = io.open(%q, 'w')
    f:write([==[%s]==])
    f:close()
  ]],
    path,
    content
  ))
end

local load_registry = function()
  return child.lua_get(string.format([[require(%q).load()]], registry))
end

T['register() / get_mode_for_port()'] = MiniTest.new_set()

T['register() / get_mode_for_port()']['roundtrips a registered port'] = function()
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream-green', '/sess/dir')]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format([[require(%q).get_mode_for_port(16045)]], registry)
    ),
    'darkGreen-tangerineDream-green'
  )
end

T['register() / get_mode_for_port()']['returns nil for an unregistered port'] = function()
  eq(
    child.lua_get(
      string.format([[require(%q).get_mode_for_port(424242)]], registry)
    ),
    vim.NIL
  )
end

T['register() / get_mode_for_port()']['overwrites an existing entry for the same port'] = function()
  child.lua(string.format(
    [[
    local r = require(%q)
    r.register(16045, 'os', '/first')
    r.register(16045, 'docker', '/second')
  ]],
    registry
  ))

  local entry = load_registry()['16045']
  eq(entry.mode, 'docker')
  eq(entry.directory, '/second')
end

T['get_entry_for_path()'] = MiniTest.new_set()

T['get_entry_for_path()']['matches a file under a registered directory'] = function()
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream-green', '/sess/dir')]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path('/sess/dir/lua/init.lua').mode]],
        registry
      )
    ),
    'darkGreen-tangerineDream-green'
  )
end

T['get_entry_for_path()']['picks the longest registered prefix'] = function()
  child.lua(string.format(
    [[
    local r = require(%q)
    r.register(1, 'os', '/sess')
    r.register(2, 'docker', '/sess/sub')
  ]],
    registry
  ))

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path('/sess/sub/file.lua').mode]],
        registry
      )
    ),
    'docker'
  )
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path('/sess/other.lua').mode]],
        registry
      )
    ),
    'os'
  )
end

T['get_entry_for_path()']['does not match sibling directories (prefix boundary)'] = function()
  child.lua(
    string.format(
      [[require(%q).register(16045, 'docker', '/sess/sub')]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path('/sess/subdir/file.lua')]],
        registry
      )
    ),
    vim.NIL
  )
end

T['get_entry_for_path()']['matches the registered directory itself'] = function()
  -- Regression: `path_map` is called for the session directory (cwd) itself,
  -- not only for files below it. Missing this made cwd fall through to the
  -- `-green` cwd->/app heuristic.
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream', '/sess/dir')]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path('/sess/dir').mode]],
        registry
      )
    ),
    'darkGreen-tangerineDream'
  )
end

T['prune()'] = MiniTest.new_set()

T['prune()']['drops stale entries absent from the plugin file, keeps fresh ones'] = function()
  -- Prepare registry content directly: port 1 is stale (old `ts`), port 2 is
  -- fresh; neither is in the plugin mappings file, so only 1 must die.
  local now = child.lua_get('os.time()')
  local registry_mock = launcher_helpers.mock_registry_file
  write_json(
    registry_mock,
    string.format(
      '{"1": {"mode": "os", "directory": "/a", "ts": %d},'
        .. '"2": {"mode": "docker", "directory": "/b", "ts": %d}}',
      now - 3600,
      now
    )
  )

  child.lua(string.format([[require(%q).prune()]], registry))

  local mappings = load_registry()
  -- Stale entry `1` is gone (removed keys marshal as nil, so assert via
  -- count rather than `vim.NIL`).
  eq(vim.tbl_count(mappings), 1)
  eq(mappings['2'].mode, 'docker')
end

T['prune()']['keeps everything when the plugin file is unreadable'] = function()
  -- Simulate "the plugin never ran" by pointing the plugin file at a
  -- nonexistent path.
  launcher_helpers.redirect_registry_files(
    child,
    { plugin_file_missing = true }
  )

  local now = child.lua_get('os.time()')
  write_json(
    launcher_helpers.mock_registry_file,
    string.format(
      '{"1": {"mode": "os", "directory": "/a", "ts": %d}}',
      now - 3600
    )
  )

  child.lua(string.format([[require(%q).prune()]], registry))

  eq(load_registry()['1'].mode, 'os')
end

-- # Context-aware resolution (base) -------------------------------------------

T['base.get_strategy_for_port()'] = MiniTest.new_set()

T['base.get_strategy_for_port()']['resolves exactly by registered port'] = function()
  child.lua(
    string.format([[require(%q).register(16045, 'os', '/sess')]], registry)
  )

  eq(
    child.lua_get(
      string.format([[require(%q).get_strategy_for_port(16045).name]], base)
    ),
    'os'
  )
end

T['base.get_strategy_for_port()']['falls back to launch mode for unregistered port'] = function()
  -- Launch file mock is empty ("not configured") -> DEFAULT_LAUNCH_MODE.
  launcher_helpers.reset_mock_config_file()
  launcher_helpers.redirect_config_file(child)

  child.lua(
    string.format([[require(%q).register(16045, 'os', '/sess')]], registry)
  )

  eq(
    child.lua_get(
      string.format([[require(%q).get_strategy_for_port(424242).name]], base)
    ),
    'docker'
  )
end

T['base.get_strategy_for_path()'] = MiniTest.new_set()

T['base.get_strategy_for_path()']['uses a strategy predicate when no registry or catalog data exists'] = function()
  -- Child cwd is the repo root; with an empty registry and no catalog mock,
  -- the `-green` predicate is the last-resort fallback.
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path(vim.fn.getcwd() .. '/lua/x.lua').name]],
        base
      )
    ),
    'darkGreen-tangerineDream-green'
  )
end

T['base.get_strategy_for_path()']['HOME dotfiles resolve to the HOME-mapped strategy'] = function()
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path(require('ds_omega.constants.env').HOME .. '/.config/opencode/foo').name]],
        base
      )
    ),
    'darkGreen-tangerineDream'
  )
end

T['base.get_strategy_for_path()']['falls back to session-directory prefix match'] = function()
  -- Register a session outside cwd/HOME claims: its strategy can be found
  -- only via the registered directory prefix.
  child.lua(string.format(
    [[
    local r = require(%q)
    r.register(16045, 'os', '/opt/session')
  ]],
    registry
  ))

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path('/opt/session/file.lua').name]],
        base
      )
    ),
    'os'
  )
end

T['base.get_strategy_for_path()']['falls back to launch mode for unmatched paths'] = function()
  launcher_helpers.reset_mock_config_file()
  launcher_helpers.redirect_config_file(child)

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path('/tmp/completely/unmatched.lua').name]],
        base
      )
    ),
    'docker'
  )
end

T['base.get_strategy_for_path()']['registry entry outranks a matching predicate'] = function()
  -- Regression for the reported bug: a *base*-spawned session rooted at the
  -- cwd also matches the `-green` predicate (which would map cwd -> /app).
  -- The registry records the server that was actually spawned, so it must win.
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream', vim.fn.getcwd())]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path(vim.fn.getcwd() .. '/lua/x.lua').name]],
        base
      )
    ),
    'darkGreen-tangerineDream'
  )
end

T['base.get_strategy_for_path()']['registered session directory itself resolves to its mode'] = function()
  -- `path_map(cwd)` (exact directory, no trailing path) must resolve through
  -- the registry too, not the predicate.
  child.lua(
    string.format(
      [[require(%q).register(16045, 'darkGreen-tangerineDream', vim.fn.getcwd())]],
      registry
    )
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_strategy_for_path(vim.fn.getcwd()).name]],
        base
      )
    ),
    'darkGreen-tangerineDream'
  )
end

-- # Home-bridge catalog loader -------------------------------------------------

local config = 'ds_omega.modules.opencode_launcher.config'
local matches = 'ds_omega.modules.opencode_launcher.strategies.matches'

T['get_home_bridge_catalog_path()'] = MiniTest.new_set()

T['get_home_bridge_catalog_path()']['honors the prefix rules per strategy'] = function()
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_home_bridge_catalog_path('darkGreen-tangerineDream')]],
        config
      )
    ),
    '/zsalt/var-/tangerineDream@darkGreen-tangerineDream/share/runtime-home-bridge/catalog.json'
  )
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_home_bridge_catalog_path('darkGreen-tangerineDream-green')]],
        config
      )
    ),
    '/zsalt/var-/tangerineDream-green@darkGreen-tangerineDream-green/share/runtime-home-bridge/catalog.json'
  )
end

T['get_catalog_mappings()'] = MiniTest.new_set()

-- Redirect the catalog path at the mock file inside the child (fail fast)
-- and reset the per-strategy catalog cache (not just the registry files).
local redirect_catalog = function()
  launcher_helpers.redirect_home_bridge_catalog(child)
  child.lua(string.format([[require(%q).reset_catalog_cache()]], registry))
end

-- REAL artifact shapes (captured from the actual deployed bridges; the test
-- environment has no /zsalt, so we redirect the loader at these mocks).
-- darkGreen-tangerineDream: homeDirectory == nvim HOST home here, but the
-- loader never assumes that catalog-side and never reads it as host root --
-- it always rebases onto the nvim HOME.
local real_green_catalog_json = [[{
  "version": 1,
  "resolutions": {
    "/home/tangerineDream-green/.bookmarks/projects/--personal/AiAssistance__": "/ztangerineDream-green/shared-/@salt/Projects/--personal/AiAssistance__",
    "/home/tangerineDream-green/.bookmarks/shared-configs": "/usr/local/darkGreen-/tangerineDream-green/_configs",
    "/home/tangerineDream-green/.bookmarks/shared-scripts": "/usr/local/darkGreen-/tangerineDream-green/_scripts",
    "/home/tangerineDream-green/.cache/opencode": "/usr/local/darkGreen-/tangerineDream-green/_cache/opencode",
    "/home/tangerineDream-green/.config/opencode/node_modules": "/usr/local/darkGreen-/tangerineDream-green/_cache/opencode__node_modules",
    "/home/tangerineDream-green/.local/share/opencode": "/usr/local/darkGreen-/tangerineDream-green/_share/opencode",
    "/home/tangerineDream-green/.local/state/opencode": "/usr/local/darkGreen-/tangerineDream-green/_state/opencode",
    "capacity/for/this/key/is/out": "of scope"
  },
  "variants": {
    "base": [
      {"source": "_cache/opencode", "target": ".cache/opencode", "zSource": null},
      {"source": "_cache/opencode__node_modules", "target": ".config/opencode/node_modules", "zSource": null},
      {"source": "_state/opencode", "target": ".local/state/opencode", "zSource": null},
      {"source": "_share/opencode", "target": ".local/share/opencode", "zSource": null}
    ],
    "green": [
      {"source": "_configs", "target": ".bookmarks/shared-configs", "zSource": null},
      {"source": "_scripts", "target": ".bookmarks/shared-scripts", "zSource": null},
      {"source": "Projects/--personal/AiAssistance__", "target": ".bookmarks/projects/--personal/AiAssistance__", "zSource": "shared-/@salt/Projects/--personal/AiAssistance__"},
      {"source": "_cache/opencode", "target": ".cache/opencode", "zSource": null},
      {"source": "_cache/opencode__node_modules", "target": ".config/opencode/node_modules", "zSource": null},
      {"source": "_state/opencode", "target": ".local/state/opencode", "zSource": null},
      {"source": "_share/opencode", "target": ".local/share/opencode", "zSource": null}
    ]
  },
  "homeDirectory": "/home/tangerineDream-green",
  "namespaceRoot": "/usr/local/darkGreen-/tangerineDream-green",
  "zNamespaceRoot": "/ztangerineDream-green",
  "broken_entry": {"no": "mappings"}
}]]
-- NOTE: `capacity/for/this/key/is out` is a deliberately non-home-rooted key;
-- the loader must skip it (it is not under `homeDirectory`).

local variants_only_catalog_json = [[{
  "version": 1,
  "homeDirectory": "/h/testHome",
  "namespaceRoot": "/usr/local/ns",
  "zNamespaceRoot": "/ztest",
  "variants": {
    "full": [
      {"source": "_configs", "target": ".bookmarks/shared-configs"},
      {"zSource": "shared-/@salt/shared-/Projects", "source": "shared-Projects", "target": ".bookmarks/shared-projects"},
      {"target": ".broken"},
      {"source": "_empty_target", "target": ""}
    ]
  }
}]]

T['get_catalog_mappings()']['variants-only catalog: exact pairs (inside child)'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    variants_only_catalog_json
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    local pairs_table = require(%q).get_catalog_mappings('darkGreen-tangerineDream')
    assert(#pairs_table == 2, 'expected 2 pairs, got ' .. #pairs_table)

    local home = require('ds_omega.constants.env').HOME
    local seen = {}
    for _, pair in ipairs(pairs_table) do
      seen[pair.container] = pair.host()
    end
    -- Plain `source` mapping: container prefix is namespaceRoot-based.
    assert(
      seen['/usr/local/ns/_configs'] == home .. '/.bookmarks/shared-configs',
      'plain source pair mismatch: ' .. vim.inspect(seen)
    )
    -- `zSource` mapping wins for the container prefix (chain terminator).
    assert(
      seen['/ztest/shared-/@salt/shared-/Projects'] == home .. '/.bookmarks/shared-projects',
      'zSource pair mismatch: ' .. vim.inspect(seen)
    )
    _G.__variants_catalog_ok = true
  ]],
    registry
  ))

  eq(child.lua_get('_G.__variants_catalog_ok'), true)
end

T['get_catalog_mappings()']['real green artifact: resolutions preferred, rebased onto nvim HOME'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    real_green_catalog_json
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    local pairs_table = require(%q).get_catalog_mappings('darkGreen-tangerineDream-green')
    -- 7 usable resolutions (all keys under homeDirectory) + 1 skipped
    -- non-home-rooted key.
    assert(#pairs_table == 7, 'expected 7 pairs, got ' .. #pairs_table)

    local home = require('ds_omega.constants.env').HOME
    local seen = {}
    for _, pair in ipairs(pairs_table) do
      seen[pair.container] = pair.host()
    end

    -- zSource chain, resolved in the artifact and rebased for the host:
    assert(
      seen['/ztangerineDream-green/shared-/@salt/Projects/--personal/AiAssistance__']
        == home .. '/.bookmarks/projects/--personal/AiAssistance__',
      'AiAssistance pair mismatch: ' .. vim.inspect(seen)
    )
    -- Plain volume:
    assert(
      seen['/usr/local/darkGreen-/tangerineDream-green/_configs']
        == home .. '/.bookmarks/shared-configs',
      'shared-configs pair mismatch: ' .. vim.inspect(seen)
    )
    -- Opencode state:
    assert(
      seen['/usr/local/darkGreen-/tangerineDream-green/_state/opencode']
        == home .. '/.local/state/opencode',
      'state pair mismatch: ' .. vim.inspect(seen)
    )
    _G.__real_green_ok = true
  ]],
    registry
  ))

  eq(child.lua_get('_G.__real_green_ok'), true)
end

T['get_catalog_mappings()']['caches per strategy name until reset'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    variants_only_catalog_json
  )
  redirect_catalog()

  -- First call loads and caches.
  eq(
    child.lua_get(
      string.format([[require(%q).get_catalog_mappings('os') ~= nil]], registry)
    ),
    true
  )

  -- After removing the artifact, the cached table is still served.
  child.lua(
    string.format(
      [[os.remove(%q)]],
      launcher_helpers.mock_home_bridge_catalog_file
    )
  )
  eq(
    child.lua_get(
      string.format([[require(%q).get_catalog_mappings('os') ~= nil]], registry)
    ),
    true
  )

  -- After reset, the missing file results in nil.
  child.lua(string.format([[require(%q).reset_catalog_cache()]], registry))
  eq(
    child.lua_get(
      string.format([[require(%q).get_catalog_mappings('os')]], registry)
    ),
    vim.NIL
  )
end

T['get_catalog_mappings()']['returns nil for corrupt JSON and missing file'] = function()
  launcher_helpers.ensure_testdata_dir()
  redirect_catalog()

  write_json(launcher_helpers.mock_home_bridge_catalog_file, 'not json at all')
  eq(
    child.lua_get(
      string.format([[require(%q).get_catalog_mappings('docker')]], registry)
    ),
    vim.NIL
  )

  -- Separate strategy name -> separate cache slot; simulate "artifact
  -- absent" by pointing at a nonexistent directory.
  launcher_helpers.redirect_registry_files(child)
  launcher_helpers.redirect_home_bridge_catalog(child)
  child.lua(string.format(
    [[
    local config = require(%q)
    require(%q).reset_catalog_cache()
    config.get_home_bridge_catalog_path = function()
      return '/nonexistent_dir_xyz/home_bridge_catalog.json'
    end
  ]],
    config,
    registry
  ))
  eq(
    child.lua_get(
      string.format([[require(%q).get_catalog_mappings('docker')]], registry)
    ),
    vim.NIL
  )
end

T['get_catalog_strategy_for_path()'] = MiniTest.new_set()

-- Single-root catalog used by the ownership tests below. `homeDirectory` is
-- deliberately NOT the nvim HOME: the loader rebases every key onto the nvim
-- HOME, so the test must not depend on a particular host layout.
local shared_configs_catalog_json = [[{
  "version": 1,
  "homeDirectory": "/h/containerHome",
  "resolutions": {
    "/h/containerHome/.bookmarks/shared-configs": "/usr/local/ns/_configs"
  }
}]]

local catalog_target_path = function()
  return child.lua_get([[require('ds_omega.constants.env').HOME]])
    .. '/.bookmarks/shared-configs/NeoVim_config/init.lua'
end

local resolve_catalog_strategy = function(names, preferred)
  return child.lua_get(string.format(
    [[(function()
      local n = require(%q).get_catalog_strategy_for_path(%q, {%s}, %q)
      return n
    end)()]],
    registry,
    catalog_target_path(),
    names,
    preferred
  ))
end

T['get_catalog_strategy_for_path()']['returns the catalog that covers the path'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    shared_configs_catalog_json
  )
  redirect_catalog()

  eq(
    resolve_catalog_strategy("'darkGreen-tangerineDream'", ''),
    'darkGreen-tangerineDream'
  )
end

T['get_catalog_strategy_for_path()']['prefers the named strategy on an equal-length tie'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    shared_configs_catalog_json
  )
  redirect_catalog()

  local names = "'darkGreen-tangerineDream-green', 'darkGreen-tangerineDream'"
  -- Same host prefix, same length: the caller's preferred mode decides.
  eq(
    resolve_catalog_strategy(names, 'darkGreen-tangerineDream'),
    'darkGreen-tangerineDream'
  )
  eq(
    resolve_catalog_strategy(names, 'darkGreen-tangerineDream-green'),
    'darkGreen-tangerineDream-green'
  )
end

T['get_catalog_strategy_for_path()']['returns nil when no catalog covers the path'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    shared_configs_catalog_json
  )
  redirect_catalog()

  eq(
    child.lua_get(string.format(
      [[(function()
        local n = require(%q).get_catalog_strategy_for_path('/tmp/unmapped.lua', {'darkGreen-tangerineDream'})
        return n
      end)()]],
      registry
    )),
    vim.NIL
  )
end

T['register() directory_real'] = MiniTest.new_set()

T['register() directory_real']['matches a canonical path registered alongside a symlink'] = function()
  launcher_helpers.ensure_testdata_dir()

  local root = child.lua_get([[(function()
    local uv = vim.uv or vim.loop
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/real/project', 'p')
    uv.fs_symlink(root .. '/real', root .. '/link')
    return root
  end)()]])

  child.lua(string.format(
    [[
    local r = require(%q)
    r.register(16045, 'os', %q, %q)
  ]],
    registry,
    root .. '/link/project',
    root .. '/real/project'
  ))

  local entry = load_registry()['16045']
  eq(entry.directory, root .. '/link/project')
  eq(entry.directory_real, root .. '/real/project')
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_entry_for_path(%q).mode]],
        registry,
        root .. '/real/project/file.lua'
      )
    ),
    'os'
  )
end

T['get_exact_entry_for_directory()'] = MiniTest.new_set()

T['get_exact_entry_for_directory()']['does not match child directories'] = function()
  child.lua(
    string.format([[require(%q).register(16045, 'os', '/sess/dir')]], registry)
  )

  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_exact_entry_for_directory('/sess/dir').mode]],
        registry
      )
    ),
    'os'
  )
  eq(
    child.lua_get(
      string.format(
        [[require(%q).get_exact_entry_for_directory('/sess/dir/child')]],
        registry
      )
    ),
    vim.NIL
  )
end

T['get_catalog_info()'] = MiniTest.new_set()

T['get_catalog_info()']['exposes homeDirectory and namespaceRoot with aliases attached'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    real_green_catalog_json
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    local info = require(%q).get_catalog_info('darkGreen-tangerineDream-green')
    assert(info ~= nil, 'expected catalog info')
    assert(#info.pairs == 7, 'pair count changed: ' .. #info.pairs)
    for _, pair in ipairs(info.pairs) do
      assert(type(pair.host_aliases) == 'table', 'aliases must be attached')
    end
    _G.__catalog_info = {
      home = info.homeDirectory,
      namespace = info.namespaceRoot,
      safe_cwd = info.safe_cwd,
    }
  ]],
    registry
  ))

  local info = child.lua_get('_G.__catalog_info')
  eq(info.home, '/home/tangerineDream-green')
  eq(info.namespace, '/usr/local/darkGreen-/tangerineDream-green')
  eq(type(info.safe_cwd), 'string')
end

T['catalog .bookmarks proof'] = MiniTest.new_set()

T['catalog .bookmarks proof']['derives it from container-side resolution keys without host access'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    [[{
      "version": 1,
      "homeDirectory": "/h/containerHome",
      "namespaceRoot": "/h/ns",
      "resolutions": {
        "/h/containerHome/.bookmarks/projects": "/h/Projects"
      }
    }]]
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    assert(
      vim.uv.fs_stat('/h/containerHome') == nil,
      'test must use container paths that do not exist on the host'
    )
    local info = require(%q).get_catalog_info('docker')
    _G.__bookmarks_proof = {
      has_bookmarks = info.has_bookmarks,
      safe_cwd = info.safe_cwd,
    }
  ]],
    registry
  ))

  eq(child.lua_get('_G.__bookmarks_proof.has_bookmarks'), true)
  eq(
    child.lua_get('_G.__bookmarks_proof.safe_cwd'),
    '/h/containerHome/.bookmarks'
  )
end

T['catalog .bookmarks proof']['skips .bookmarks when no resolution proves it'] = function()
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    [[{
      "version": 1,
      "homeDirectory": "/h/containerHome",
      "namespaceRoot": "/h/ns",
      "resolutions": {
        "/h/containerHome/Projects": "/h/Projects"
      }
    }]]
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    local info = require(%q).get_catalog_info('docker')
    _G.__bookmarks_proof = {
      has_bookmarks = info.has_bookmarks,
      safe_cwd = info.safe_cwd,
    }
  ]],
    registry
  ))

  eq(child.lua_get('_G.__bookmarks_proof.has_bookmarks'), false)
  eq(child.lua_get('_G.__bookmarks_proof.safe_cwd'), '/h/containerHome')
end

T['catalog aliases'] = MiniTest.new_set()

T['catalog aliases']['map physical symlink targets and own the strategy lookup'] = function()
  launcher_helpers.ensure_testdata_dir()

  local root = child.lua_get([[(function()
    local uv = vim.uv or vim.loop
    local root = vim.fn.tempname()
    vim.fn.mkdir(root .. '/home/.bookmarks', 'p')
    vim.fn.mkdir(root .. '/real/projects', 'p')
    uv.fs_symlink(root .. '/real/projects', root .. '/home/.bookmarks/projects')
    return root
  end)()]])

  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    [[{
      "version": 1,
      "homeDirectory": "/container-home",
      "namespaceRoot": "/container-ns",
      "resolutions": {
        "/container-home/.bookmarks/projects": "/container/Projects"
      }
    }]]
  )

  child.lua(string.format([[vim.fn.setenv('HOME', %q)]], root .. '/home'))
  redirect_catalog()

  child.lua(string.format(
    [[
    local r = require(%q)
    local info = r.get_catalog_info('darkGreen-tangerineDream')
    _G.__alias_pair_count = #info.pairs
    _G.__alias_first = info.pairs[1].host_aliases[1]
    _G.__alias_strategy = r.get_catalog_strategy_for_path(
      %q,
      { 'darkGreen-tangerineDream' },
      ''
    )
  ]],
    registry,
    root .. '/real/projects/pkg/file.lua'
  ))

  eq(child.lua_get('_G.__alias_pair_count'), 1)
  eq(child.lua_get('_G.__alias_first'), root .. '/real/projects')
  eq(child.lua_get('_G.__alias_strategy'), 'darkGreen-tangerineDream')
end

T['matches.from_home_bridge_catalog()'] = MiniTest.new_set()

T['matches.from_home_bridge_catalog()']['composes a working path_map with longest-prefix pick'] = function()
  -- Fixture with two nested roots (Unix_dotfiles under shared-configs) to
  -- verify `from_pairs` picks the LONGEST host prefix.
  launcher_helpers.ensure_testdata_dir()
  write_json(
    launcher_helpers.mock_home_bridge_catalog_file,
    [[{
      "version": 1,
      "homeDirectory": "/home/tangerineDream",
      "resolutions": {
        "/home/tangerineDream/.bookmarks/shared-configs": "/usr/local/darkGreen-/tangerineDream/_configs",
        "/home/tangerineDream/.bookmarks/shared-configs/Unix_dotfiles": "/usr/local/darkGreen-/tangerineDream/_configs/Unix_dotfiles",
        "/home/tangerineDream/.bookmarks/projects": "/ztangerineDream/shared-/@salt/Projects"
      }
    }]]
  )
  redirect_catalog()

  child.lua(string.format(
    [[
    local mapper = require(%q).from_home_bridge_catalog('docker')
    assert(mapper ~= nil, 'expected mapper to be available')

    local home = require('ds_omega.constants.env').HOME
    _G.__mapper_checks = {
      -- Longest-prefix pair wins for the nested root:
      nested = mapper(home .. '/.bookmarks/shared-configs/Unix_dotfiles/lib/x.nix'),
      sibling = mapper(home .. '/.bookmarks/shared-configs/NeoVim_config/init.lua'),
      projects = mapper(home .. '/.bookmarks/projects/auto-hub/foo.lua'),
      -- Non-bookmark path returned unchanged:
      outside = mapper('/etc/passwd'),
    }
  ]],
    matches
  ))

  local checks = child.lua_get('_G.__mapper_checks')
  eq(
    checks.nested,
    '/usr/local/darkGreen-/tangerineDream/_configs/Unix_dotfiles/lib/x.nix'
  )
  eq(
    checks.sibling,
    '/usr/local/darkGreen-/tangerineDream/_configs/NeoVim_config/init.lua'
  )
  eq(
    checks.projects,
    '/ztangerineDream/shared-/@salt/Projects/auto-hub/foo.lua'
  )
  eq(checks.outside, '/etc/passwd')
end

return T
