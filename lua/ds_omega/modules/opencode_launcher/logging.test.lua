-- Colocated unit (smoke) tests for `logging.lua`. Run from the repo root;
-- see persistence.test.lua for the general setup.
--
-- These verify only that the module loads (it calls `log()` at load time, so
-- it requires `_G.log` from ds_omega.utils.global, provided by
-- scripts/minimal_init.lua) and that its functions are callable in a plain
-- headless Neovim without nvim-notify/debuglog (graceful fallback paths).
local helpers = dofile('tests/helpers/init.lua')

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local LOGGING_MODULE = 'ds_omega.modules.opencode_launcher.logging'

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
      helpers.load_module(child, LOGGING_MODULE)
    end,
    post_once = child.stop,
  },
})

T['loading'] = MiniTest.new_set()

T['loading']['exports required API without notification plugins'] = function()
  local fields = child.lua_get(string.format(
    [[(function()
    local m = require(%q)

    return { log = type(m.log), notify = type(m.notify), notify_once = type(m.notify_once) }
  end)()]],
    LOGGING_MODULE
  ))

  eq(
    fields,
    { log = 'function', notify = 'function', notify_once = 'function' }
  )
end

T['notify()'] = MiniTest.new_set()

T['notify()']['is callable at every level without error'] = function()
  child.lua(
    string.format(
      [[local m = require(%q); m.notify('debug'); m.notify('信息', vim.log.levels.WARN); m.notify({ a = 1 }, vim.log.levels.ERROR)]],
      LOGGING_MODULE
    )
  )

  -- Reaching this point without a throw is the assertion.
  eq(true, true)
end

T['notify_once()'] = MiniTest.new_set()

T['notify_once()']['is callable without error'] = function()
  -- The return of `vim.notify_once` varies (nil/false first time, then true
  -- plus channel marshalling quirks): assert merely that the call doesn't
  -- error and that the fallback path works in a minimal environment.
  child.lua(string.format(
    [[
    require(%q).notify_once('one-shot')
  ]],
    LOGGING_MODULE
  ))
end

return T
