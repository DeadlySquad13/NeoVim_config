---
name: e2e-tests
description: PLANNED, not yet populated. Use this skill when (or if) implementing e2e tests under tests/e2e (files named *.e2e.lua) of this Neovim config: tests that boot the real user config in a child process, keymappings-inclusive smoke checks, and the full-config startup smoke test that currently exists only as a manual nvim --headless +qa check. Everything here is a design contract for files that do not exist yet.
---

# E2E Tests (PLANNED)

> **Status: planned.** `tests/e2e/` contains no test files yet; `tests/e2e/helpers/` is
> reserved. Nothing below describes existing code — it is the contract for filling the
> folder, agreed during the testing design. Do not reference this skill to claim e2e
> coverage exists.

E2E tests load the **real user config** (lazy.nvim + real plugins) inside a mini.test
child process. Files live in `tests/e2e/` with the dotted suffix `*.e2e.lua`. Only
test-CASE files carry the suffix; helpers are plain loadable Lua
(`tests/e2e/helpers/`). Everything below the line is the agreed contract for populating
it.

## Design (agreed, not implemented)

- **Child with the real config.** Unlike unit/integration children (which start with
  `scripts/minimal_init.lua` and no plugins), e2e children boot the user's actual
  init (`init.vim` → full config), respecting `$NVIM_APPNAME`. `tests/e2e/helpers/` will
  expose a child wrapper for this plus a startup-error collector.
- **First candidates:**
  - `opencode_launcher.e2e.lua` — with the real config loaded: `OpencodeDsOmega` exists,
    completion works in the real session, and the dispatch path is reached end-to-end
    (guarded — assert wiring, never spawn real containers).
  - `config_smoke.e2e.lua` — full-config smoke: child boots the real config, waits for
    lazy.nvim to settle, asserts zero startup errors (empty `vim.v.errmsg`, no `Error`
    in `:messages`), then quits. This is meant to replace the manual
    `nvim --headless "+qa"` check documented in AGENTS.md.
- **Discovery**: `*.e2e.lua` is already wired into file discovery
  (see `tests/helpers/init.lua`) and the Makefile target `make test_e2e` exists.

## Constraints (decided at design time)

1. **Slower and environment-dependent.** Requires the real plugin set installed
   (`stdpath('data')`, personal paths from `constants/env.lua`). Keep every disruptive
   assertion behind stubs, same as other categories; the only "real" part is the config
   boot and plugin surface.
2. **Never mutate user state.** Even here, redirect persisted files to `tests/testdata/`
   mocks first; the real-config child must be pointed at isolated state if a test would
   write.
3. **CI boundary.** Of the three categories, only e2e depends on the fully-provisioned
   user environment; unit and integration must remain runnable in the bare
   `nix-shell shell/shell.nix` environment. Do not let e2e requirements leak into the
   lower categories.

## Verify (once implemented)

```bash
make test_e2e
```

plus the existing full smoke: `nix-shell shell/shell.nix --run 'nvim --headless "+qa"'`.
