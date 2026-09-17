---
name: unit-tests
description: This skill should be used when creating or changing colocated unit tests (files named *.test.lua, e.g. persistence.test.lua) for Lua modules under lua/ of this Neovim config. It covers mini.test test sets, child-process testing with tests/helpers, mock redirection of stdpath files via tests/testdata, channel quirks of mini.test's child (lua_get return prefix, NUL-producing writefile), and the test-as-is (no production refactors) policy.
---

# Unit Tests (colocated with the tested module)

Unit tests for `lua/ds_omega/modules/**` live **beside the tested file** with the dotted
suffix `*.test.lua` (e.g. `opencode_launcher/persistence.lua` →
`persistence.test.lua`). Dotted filenames are un-`require`able, so tests can never
shadow production code. Only test-CASE files carry a suffix; helpers (under
`tests/helpers/`) are plain loadable Lua and must not be suffixed.

## Read conventions first

Read `.agents/AGENTS.md` ("Automated tests" section), the module under test, and its
existing `*.test.lua` siblings before writing tests.

## Skeleton

```lua
-- Colocated unit tests for `persistence.lua`. Run via `make test` /
-- `make test_file FILE=<this file>` from the repo root (needs
-- `nix-shell shell/shell.nix`).
local launcher_helpers = dofile('tests/helpers/opencode_launcher.lua')
local helpers = launcher_helpers.generic

local eq = MiniTest.expect.equality
local child = helpers.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup() -- restarts the child with scripts/minimal_init.lua
    end,
    post_once = child.stop,
  },
})

T['function under test'] = MiniTest.new_set()

T['function under test']['describes behavior'] = function()
  -- Prefer asserting INSIDE the child (immune to marshalling quirks):
  child.lua([[
    local result = ...
    assert(result == expected, 'got ' .. tostring(result))
  ]])
end

return T
```

- Sub-sets group related cases; `parametrize = { { args... }, ... }` for repeated cases.
- Production modules run **AS-IS** — never refactor production code for testability.

## Child process is the workhorse

- Test production modules in the child produced by `helpers.new_child_neovim()`, never in
  the parent mini.test process.
- `child.setup()` restarts the child in the `pre_case`, so every case starts with a fresh
  module cache.
- Load modules with `helpers.load_module(child, 'ds_omega.modules.<name>')`; query with
  `child.lua_get(...)`.
- **`child.lua_get` prepends `return `** — chunks passed to it must be expressions. For
  multi-statement chunks wrap in `(function() ... end)()`.
- `vim.fn.writefile` mangles embedded `\n` into `\0` when called from Lua — prepare file
  contents with `io.open`/`f:write` (what production code uses anyway).

## Redirecting persisted state (e.g. CONFIG_FILE)

Production modules persist daily-usage state under `stdpath('data')`. Tests must never
touch the user's real files. Use `tests/testdata/` mocks:

- `tests/helpers/<module>.lua` provides `reset_mock_config_file()` (empty file ⇒ default
  state) and `redirect_config_file(child)` — the latter mutates the cached module table
  inside the child **and asserts inside the child that the override took effect** (so a
  broken redirect fails fast instead of silently testing against the user's real file).
- Prefer these dedicated helpers over raw `helpers.set_module_field` (which is silent on
  failure) unless the scenario fundamentally needs a different value (e.g. an unreachable
  path to test error handling).

## Stub external commands

Before exercising dispatch code, stub real-world targets inside the child, e.g.
`child.cmd('command! -nargs=* Opencode echo "stub"')`. Never let a test start real
containers/processes; assert dispatch wiring, not side effects.

## Naming & BUG documentation

- Case names describe behavior (`'strips whitespace and newlines'`), not implementation.
- If a test documents a production defect (test-as-is), mark it:
  a header `BUG (test-as-is) note` + an inline `BUG (found by tests): ...` comment
  describing the current broken state and what the test should become once fixed.

## Verify

From the repo root in the test shell (`nix-shell shell/shell.nix`):

```bash
make test_unit                                # all colocated unit tests
make test_file FILE=lua/.../persistence.test.lua  # one file
```

Then lint the touched files: `make stylua_check` (and `luac -p` for a fast syntax
check). Before finishing: no production module was modified, the mock state under
`tests/testdata/` is reset (empty files), and the suite above is green.
