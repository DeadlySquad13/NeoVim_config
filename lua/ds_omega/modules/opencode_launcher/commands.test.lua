-- Colocated unit tests for `commands.lua` (OpencodeDsOmega user command).
-- Run from the repo root; see persistence.test.lua for the general setup.
--
-- The actual `:Opencode` command (from opencode.nvim) is stubbed inside the
-- child process so that the wrapper's fallback dispatch can't start real
-- containers/processes.
--
-- BUG (test-as-is note): the `open` branch of the command calls the missing
-- `M.write_launch_config` (should be `persistence.write_launch_config`), so
-- the "open with mode" path errors. Until fixed, only the working paths are
-- asserted here; see 'BUG' comments in commands.lua.
local launcher_helpers = dofile('tests/helpers/opencode_launcher.lua')
local helpers = launcher_helpers.generic

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup()
      -- Redirect the launch config at the mock location BEFORE anything can
      -- read the user's real persistent file (applies to every case, so
      -- safety does not depend on per-case discipline).
      launcher_helpers.reset_mock_config_file()
      launcher_helpers.redirect_config_file(child)
      -- Stub the real target command of the wrapper's fallback.
      child.cmd('command! -nargs=* Opencode echo "stub"')
      -- Load the module (registers the user command).
      child.lua(
        [[require('ds_omega.modules.opencode_launcher.commands').create_user_command()]]
      )
    end,
    post_once = child.stop,
  },
})

T['registering'] = MiniTest.new_set()

T['registering']['creates OpencodeDsOmega user command'] = function()
  local cmd = child.lua_get([[(function()
    local cmd = vim.api.nvim_get_commands({})

    return cmd['OpencodeDsOmega'] ~= nil
  end)()]])

  eq(cmd, true)
end

T['completion'] = MiniTest.new_set()

-- Helper: assertion-safe completion via the real cmdline machinery
-- (invokes the command's `complete` function as-is).
local complete_variants = function(cmdline)
  local res = child.fn.getcompletion(cmdline, 'cmdline')
  table.sort(res)
  return res
end

T['completion']['lists first-level commands for empty args'] = function()
  eq(
    complete_variants('OpencodeDsOmega '),
    { 'open', 'open_input', 'open_input_new_session', 'open_output' }
  )
end

T['completion']['lists strategies for open_input'] = function()
  eq(complete_variants('OpencodeDsOmega open_input '), {
    'darkGreen-tangerineDream',
    'darkGreen-tangerineDream-green',
    'docker',
    'os',
  })
end

T['completion']['filters variants by arg_lead'] = function()
  eq(complete_variants('OpencodeDsOmega open_input dock'), { 'docker' })
end

T['completion']['errors for unknown first arg (BUG, test-as-is)'] = function()
  -- BUG (found by tests): with an unknown first argument the completion
  -- graph resolves to `nil` and `get_completion_variants` crashes with
  -- `vim.tbl_keys(nil)`. This documents the current broken state; once
  -- fixed, this test should become "returns {}".
  local result = child.lua_get([[(function()
    local ok, err = pcall(vim.fn.getcompletion, 'OpencodeDsOmega unknown ', 'cmdline')

    return { ok = ok, mentions_tbl_keys = (err or ''):find('tbl_keys') ~= nil }
  end)()]])

  eq(result.ok, false)
  eq(result.mentions_tbl_keys, true)
end

-- # Arg dispatch -------------------------------------------------------------

T['dispatch'] = MiniTest.new_set()

T['dispatch']['open_input with mode writes launch config'] = function()
  child.cmd('OpencodeDsOmega open_input docker')

  child.lua([[
    local mode = require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()
    assert(mode == 'docker', 'launch mode must be written, got ' .. vim.inspect(mode))
  ]])
end

T['dispatch']['open_input without mode keeps previous config'] = function()
  child.lua(
    string.format(
      [[require('ds_omega.modules.opencode_launcher.persistence').write_launch_config('os')]]
    )
  )

  child.cmd('OpencodeDsOmega open_input')

  child.lua([[
    local mode = require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()
    assert(mode == 'os', 'previous config must be kept, got ' .. vim.inspect(mode))
  ]])
end

T['dispatch']['unknown first arg falls back without writing config'] = function()
  -- First arg != known commands → plain fallback path. Must not throw.
  child.cmd('OpencodeDsOmega whatever-arg')

  child.lua([[
    local mode = require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()
    assert(mode == 'docker', 'nothing must be written, got ' .. vim.inspect(mode))
  ]])
end

T['dispatch']['`open` with fewer than 3 args falls back without error'] = function()
  -- Fallback branch: no write attempted. (The 3+ args path is affected by
  -- the BUG note in the file header, so it is not asserted here.)
  child.cmd('OpencodeDsOmega open docker')

  child.lua([[
    local mode = require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()
    assert(mode == 'docker', 'nothing must be written, got ' .. vim.inspect(mode))
  ]])
end

return T
