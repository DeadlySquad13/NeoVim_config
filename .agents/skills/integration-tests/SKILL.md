---
name: integration-tests
description: This skill should be used when creating or changing integration tests under tests/integration (files named *.int.lua) of this Neovim config. It covers wiring several production modules together in a child process (as the real config would), stubbing external commands, redirecting persisted state to tests/testdata mock locations, and running via make test_integration.
---

# Integration Tests

Integration tests wire several production modules together the way the real config does
(e.g. `persistence` + `strategies` + `commands` of `opencode_launcher`), running in a
mini.test **child process** started with `scripts/minimal_init.lua`. Files live in
`tests/integration/` with the dotted suffix `*.int.lua` (un-`require`able by
construction). Only test-CASE files carry the suffix; helper files are plain loadable
Lua.

## Read conventions first

Read `.agents/AGENTS.md` ("Automated tests" section), `.agents/skills/unit-tests/SKILL.md`
(shared child/marshalling mechanics apply here too), the integration helpers, and
existing `*.int.lua` tests.

## Setup pattern

Per-module preparation lives in `tests/integration/helpers/` and is exposed as methods
on the child object so the test files stay thin:

```lua
local helpers = dofile('tests/integration/helpers/init.lua')

local eq = MiniTest.expect.equality
local child = helpers.new_launcher_child()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.setup_launcher() -- fresh child + mocks + wiring, in the right order
    end,
    post_once = child.stop,
  },
})

T['full module chain']['describes cross-module behavior'] = function()
  ...
  eq(result, expected)
end

return T
```

Rules for a `setup_<domain>` child method (see
`tests/integration/helpers/init.lua:new_launcher_child`):

1. `child.setup()` — restart with the minimal init.
2. Redirect persisted state to the mock location **before any module is loaded** (fail
   fast inside the child; see `tests/helpers/<module>.lua`).
3. Stub external commands (`command! -nargs=* Opencode echo "stub"`, etc.).
4. Perform the wiring the real config performs (e.g.
   `create_user_command()`), so the test exercises the same assembly path.

## What to assert

- Cross-module data flow: output of one module consumed by another (persisted mode →
  strategy lookup), not internal details.
- That completion/dispatch surfaces exposed by the wiring exist and behave
  (`vim.api.nvim_get_commands`, `child.fn.getcompletion(...)`, `'cmdline'`).
- That real-world targets were NOT reached: assertions against stubbed commands, mock
  file contents, absence of side effects.

When a cross-module path documents a production defect, follow the unit-test skill's
`BUG (test-as-is)` convention.

## Placement and reuse

- Reusable per-domain mock/redirect helpers go to `tests/helpers/<module>.lua` (shared
  with colocated unit tests); only integration-specific refinements go to
  `tests/integration/helpers/`.
- Cover the module chain with as few files as there are meaningful domains
  (`opencode_launcher.int.lua` covers the whole launcher chain).

## Verify

From the repo root in the test shell (`nix-shell shell/shell.nix`):

```bash
make test_integration                                        # all integration tests
make test_file FILE=tests/integration/opencode_launcher.int.lua  # one file
```

Before finishing: production modules untouched, mocks under `tests/testdata/` reset,
`make stylua_check` clean for touched files, suite above green.
