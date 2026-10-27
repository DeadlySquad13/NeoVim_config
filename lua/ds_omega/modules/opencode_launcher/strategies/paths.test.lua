-- Colocated unit tests for `strategies/paths.lua` (symlink-aware mapping and
-- the ADR 0002 session-directory fallback contract).
--
-- Every fixture lives under a fresh `vim.fn.tempname()` directory, so the
-- tests never depend on (or touch) the real HOME layout.
local helpers = dofile('tests/helpers/init.lua')

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local paths = 'ds_omega.modules.opencode_launcher.strategies.paths'

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
    end,
    post_once = child.stop,
  },
})

-- Create a disposable fixture:
--   root/home/.bookmarks        (host home)
--   root/real/project           (physical project root)
--   root/link -> root/real      (symlinked bookmark-style root)
--   root/file.txt               (a regular file)
--   root/safe                   (a safe-cwd candidate)
local make_fixture = function()
  return child.lua_get([[(function()
    local uv = vim.uv or vim.loop
    local root = vim.fn.tempname()

    vim.fn.mkdir(root .. '/home/.bookmarks', 'p')
    vim.fn.mkdir(root .. '/real/project', 'p')
    vim.fn.mkdir(root .. '/safe', 'p')

    local f = io.open(root .. '/file.txt', 'w')
    f:write('fixture')
    f:close()

    uv.fs_symlink(root .. '/real', root .. '/link')
    return root
  end)()]])
end

T['host_home()'] = MiniTest.new_set()

T['host_home()']['uses the nvim HOME, not the catalog home'] = function()
  local root = make_fixture()

  child.lua(string.format(
    [[
    vim.fn.setenv('HOME', %q)
    local paths = require(%q)
    paths.reset_cache()

    _G.__home = {
      host = paths.host_home(),
      env = vim.fn.getenv('HOME'),
      catalog = %q,
    }
  ]],
    root .. '/home',
    paths,
    root .. '/container-home'
  ))

  local home = child.lua_get('_G.__home')
  eq(home.host, root .. '/home')
  eq(home.host, home.env)
  eq(home.host ~= home.catalog, true)
end

T['same_path() / attach_aliases()'] = MiniTest.new_set()

T['same_path() / attach_aliases()']['maps canonical and symlinked spellings both ways'] = function()
  local root = make_fixture()

  child.lua(
    string.format(
      [[
    local paths = require(%q)
    paths.reset_cache()

    local pair = {
      host = function() return %q end,
      container = '/container/project',
    }
    paths.attach_aliases({ pair })

    local logical = %q .. '/a.lua'
    local physical = %q .. '/a.lua'

    _G.__symlink = {
      aliases = pair.host_aliases,
      logical = (paths.resolve_pairs({ pair }, logical)),
      physical = (paths.resolve_pairs({ pair }, physical)),
      same_forward = paths.same_path(%q, %q),
      same_backward = paths.same_path(%q, %q),
    }
  ]],
      paths,
      root .. '/link/project',
      root .. '/link/project',
      root .. '/real/project',
      root .. '/link/project',
      root .. '/real/project',
      root .. '/real/project',
      root .. '/link/project'
    )
  )

  local result = child.lua_get('_G.__symlink')
  eq(result.aliases, { root .. '/real/project' })
  eq(result.logical, '/container/project/a.lua')
  eq(result.physical, '/container/project/a.lua')
  eq(result.same_forward, true)
  eq(result.same_backward, true)
end

T['is_under()'] = MiniTest.new_set()

T['is_under()']['is boundary-safe and treats exact paths as covered'] = function()
  local result = child.lua_get(string.format(
    [[(function()
    local p = require(%q)
    return {
      exact = p.is_under('/a/b', '/a/b'),
      child = p.is_under('/a/b/c', '/a/b'),
      sibling = p.is_under('/a/bc', '/a/b'),
      root = p.is_under('/anything', '/'),
      empty = p.is_under('/a', ''),
      trailing = p.is_under('/a/b/', '/a/b/'),
    }
  end)()]],
    paths
  ))

  eq(result, {
    exact = true,
    child = true,
    sibling = false,
    root = true,
    empty = false,
    trailing = true,
  })
end

T['resolve_pairs()'] = MiniTest.new_set()

T['resolve_pairs()']['picks the longest prefix'] = function()
  local root = make_fixture()

  local result = child.lua_get(
    string.format(
      [[(function()
    local p = require(%q)
    local pairs_table = {
      { host = %q, container = '/short' },
      { host = %q, container = '/long' },
    }
    return {
      deep = (p.resolve_pairs(pairs_table, %q)),
      shallow = (p.resolve_pairs(pairs_table, %q)),
    }
  end)()]],
      paths,
      root .. '/real',
      root .. '/real/project',
      root .. '/real/project/x.lua',
      root .. '/real/other.lua'
    )
  )

  eq(result.deep, '/long/x.lua')
  eq(result.shallow, '/short/other.lua')
end

T['session detection'] = MiniTest.new_set()

T['session detection']['is exact-only and symlink-aware'] = function()
  local root = make_fixture()

  local result = child.lua_get(
    string.format(
      [[(function()
    local p = require(%q)
    p.reset_cache()
    vim.cmd('cd ' .. vim.fn.fnameescape(%q))

    return {
      logical = p.is_session_directory(%q),
      physical = p.is_session_directory(%q),
      child = p.is_session_directory(%q),
    }
  end)()]],
      paths,
      root .. '/link',
      root .. '/link',
      root .. '/real',
      root .. '/real/project'
    )
  )

  eq(result, {
    logical = true,
    physical = true,
    child = false,
  })
end

T['safe_cwd_for()'] = MiniTest.new_set()

T['safe_cwd_for()']['uses catalog evidence, not host existence'] = function()
  local result = child.lua_get(string.format(
    [[(function()
    local p = require(%q)
    assert(
      vim.uv.fs_stat('/h/containerHome') == nil,
      'test must use container paths that do not exist on the host'
    )

    return {
      proven_bookmarks = p.safe_cwd_for({
        homeDirectory = '/h/containerHome',
        namespaceRoot = '/h/ns',
        has_bookmarks = true,
      }),
      no_bookmarks = p.safe_cwd_for({
        homeDirectory = '/h/containerHome',
        namespaceRoot = '/h/ns',
        has_bookmarks = false,
      }),
      metadata_only = p.safe_cwd_for({
        homeDirectory = '/h/containerHome',
        namespaceRoot = '/h/ns',
      }),
      namespace_only = p.safe_cwd_for({
        namespaceRoot = '/h/ns',
      }),
      no_catalog = p.safe_cwd_for(nil),
    }
  end)()]],
    paths
  ))

  eq(result, {
    proven_bookmarks = '/h/containerHome/.bookmarks',
    no_bookmarks = '/h/containerHome',
    metadata_only = '/h/containerHome',
    namespace_only = '/h/ns',
    no_catalog = '/tmp',
  })
end

T['with_session_fallback()'] = MiniTest.new_set()

T['with_session_fallback()']['keeps unmapped files unchanged'] = function()
  local root = make_fixture()

  eq(
    child.lua_get(
      string.format(
        [[require(%q).with_session_fallback(%q, { safe_cwd = %q })]],
        paths,
        root .. '/file.txt',
        root .. '/safe'
      )
    ),
    root .. '/file.txt'
  )
end

T['with_session_fallback()']['redirects unmapped existing directories to safe cwd'] = function()
  local root = make_fixture()

  eq(
    child.lua_get(
      string.format(
        [[require(%q).with_session_fallback(%q, { safe_cwd = %q })]],
        paths,
        root .. '/real',
        root .. '/safe'
      )
    ),
    root .. '/safe'
  )
end

T['with_session_fallback()']['uses safe cwd for the exact session directory'] = function()
  local root = make_fixture()

  local result = child.lua_get(string.format(
    [[(function()
    local p = require(%q)
    p.reset_cache()
    vim.cmd('cd ' .. vim.fn.fnameescape(%q))
    return p.with_session_fallback(%q, {
      safe_cwd = %q,
      strategy_name = 'test-strategy',
      is_session_directory = true,
    })
  end)()]],
    paths,
    root .. '/link',
    root .. '/link',
    root .. '/safe'
  ))

  eq(result, root .. '/safe')
end

T['notify_unmapped_session_directory()'] = MiniTest.new_set()

T['notify_unmapped_session_directory()']['warns once per strategy and path'] = function()
  local root = make_fixture()

  local result = child.lua_get(string.format(
    [[(function()
    local logging = require('ds_omega.modules.opencode_launcher.logging')
    logging.notify = function() end

    local p = require(%q)
    local path = %q .. '/one'
    return {
      first = p.notify_unmapped_session_directory('s1', path),
      repeat_same = p.notify_unmapped_session_directory('s1', path),
      other_strategy = p.notify_unmapped_session_directory('s2', path),
      other_path = p.notify_unmapped_session_directory('s1', path .. 'x'),
    }
  end)()]],
    paths,
    root
  ))

  eq(result, {
    first = true,
    repeat_same = false,
    other_strategy = true,
    other_path = true,
  })
end

return T
