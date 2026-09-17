-- Init script used by the test suite (headless runs AND mini.test child
-- processes). Run it from the repo root (cwd == repo root), e.g.:
--
--   nvim --headless --noplugin -u ./scripts/minimal_init.lua \
--     -c "lua require('mini.test').setup()" -c "lua MiniTest.run()"
--
-- It deliberately does NOT load 'plugins' or the full user config: tests must
-- run against minimal vanilla Neovim. Integration/e2e tests restart their own
-- child processes with different init scripts when they need the real config.
--
-- Make mini.nvim available. Prefer the local checkout provided by
-- shell/shell.nix (MINI_NVIM_RTP); fall back to the lazy-managed copy.
local mini_rtp = vim.env.MINI_NVIM_RTP
  or vim.fn.stdpath('data') .. '/lazy/mini.nvim'

if vim.uv.fs_stat(mini_rtp) then
  vim.opt.rtp:prepend(mini_rtp)
else
  error(
    'mini.nvim not found for tests. Either enter `nix-shell shell/shell.nix` '
      .. 'or install mini.nvim with `:Lazy install mini.nvim`.'
  )
end

-- Add repo root to 'runtimepath' and 'package.path' so that 'lua/' modules
-- (production modules and ds_omega.testing) can be `require`d.
vim.cmd([[let &rtp.=','.getcwd()]])
local cwd = vim.fn.getcwd()
package.path = cwd .. '/lua/?.lua;' .. cwd .. '/lua/?/init.lua;' .. package.path

-- Load the globals production modules rely on at load time (log, notify,
-- notify_once, notify_throttled, get_logger, prequire, ...). See
-- lua/ds_omega/utils/global.lua.
require('ds_omega.utils.global')

-- # Test-environment compatibility shims (do NOT belong in production) -------

-- The production `prequire` notifies loudly for every missing module (e.g.
-- 'debuglog', which is lazy-installed in the real config but absent here).
-- Silence it for the minimal test environment, otherwise every module load
-- pollutes `v:errmsg` and test output.
_G.prequire = function(module_name)
  local ok, module = pcall(require, module_name)
  if not ok then
    return false, nil
  end

  return true, module
end

_G.test_prequire = function(module_name)
  local ok = pcall(require, module_name)

  return ok
end

-- BUG (found by tests): `lua/ds_omega/utils/init.lua`'s `compose()` uses
-- `table.unpack`, which LuaJIT/Lua 5.1 (bare Neovim) does not have. This
-- affects the user's real config the same way (verified headless), so e.g.
-- `:OpencodeDsOmega <Tab>` completion errors there too. The shim below is a
-- *test-only* compatibility workaround so that the completion-graph logic can
-- be tested as-is; keep it until `compose()` is fixed to use `unpack`.
table.unpack = table.unpack or unpack

-- Set up mini.test only when headless (interactive usage is handled by the
-- lazy spec in lua/ds_omega/config/NeovimDevelopment/mini_test.lua).
if #vim.api.nvim_list_uis() == 0 then
  require('mini.test').setup({
    collect = { find_files = require('ds_omega.testing').find_test_files },
  })
end
