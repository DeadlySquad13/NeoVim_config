# AGENTS.md

Personal Neovim dotfiles (`init.vim` + Lua). Two languages dominate:

- **Vimscript** — root-level `init.vim`, `abbreviations.vim`, `after/ftplugin/`.
- **Lua** — the real config under `lua/`. Everything live lives in the `ds_omega` namespace.

There is no build system or CI in this repo. Quality gates are: StyLua formatting
conformance, the mini.test-based test suite (see "Automated tests" below), and manual
smoke-testing inside nvim.

## Automated tests (mini.test)

Test runner is 'mini.test' (standalone `echasnovski/mini.test` repo, same as other
mini.* specs). All test-related Lua lives under `tests/`; test naming is one dotted
suffix per category (**only for files containing test cases** — the suffix is what makes
them un-`require`able so they can never shadow production modules):

- **Unit** — colocated with the tested module (`lua/**/*.test.lua`, e.g.
  `opencode_launcher/persistence.test.lua`).
- **Integration** — `tests/integration/*.int.lua` + `tests/integration/helpers/`.
- **E2E** — `tests/e2e/*.e2e.lua` (**planned**, folder not populated yet; will contain
  real-config tests + the full-config smoke test currently done manually with
  `nvim --headless "+qa"`).

 Helpers are NOT suffixed and ARE loadable like any other Lua file — the dotted-suffix
rule applies to test-case files only, never to helpers. They live in `tests/helpers/`,
are repo-root-anchored (via `vim.fs.root` of the helpers file itself) and are loaded by
explicit path (`dofile('<root>/tests/helpers/...')`), so they work with any cwd:
`tests/helpers/init.lua` (generic child-process machinery + test file discovery + run),
`tests/helpers/opencode_launcher.lua` (module-specific mocks, see below).
Per-category refinement of shared machinery goes into `tests/<category>/helpers/`.
Do NOT put test infrastructure under `lua/` — production code must never import it.

Mocks for files that production modules persist under `stdpath('data')` live in
`tests/testdata/` — tests never touch the user's real files; the production module is
redirected to the mock location (with fail-fast verification, see
`tests/helpers/opencode_launcher.lua:redirect_config_file`).

Both `scripts/minimal_init.lua` (headless) and the lazy spec
`config/NeovimDevelopment/mini_test/` wire `mini.test` to the same discovery. The spec
is a directory module (`init.lua` + `keymappings.lua` in which-key format) and loads
only for `ft = 'lua'` buffers.

Testing environment: `nix-shell shell/shell.nix` provides nvim (>= 0.10), make, stylua,
luac and exports `MINI_NVIM_RTP=/home/tangerineDream/.bookmarks/shared-projects/interim-/mini.nvim`
(local mini.nvim checkout, so tests don't depend on lazy installing mini.nvim).

Run tests from the repo root:

- `make test` — all categories. `make test_unit` / `make test_integration` / `make test_e2e`.
- `make test_file FILE=lua/ds_omega/modules/.../persistence.test.lua` — single file.
- `make stylua_check` / `make stylua_format` — only the test-owned files (whole repo is
  not stylua-clean yet).
- Interactive inside nvim (Lua buffers): `<Leader>mt` runs all test files,
  `<Leader>ml` runs the test at cursor; or `:lua MiniTest.run_file('<path>')`.

Conventions for test code:

- Tests run production modules AS-IS (no refactors for testability). Module state (like
  `CONFIG_FILE`) is redirected by mutating cached module tables inside the child process.
  Prefer the dedicated `tests/helpers/<module>.lua` redirect helpers (they reset the mock
  file and fail fast inside the child when the override doesn't take effect) over raw
  `set_module_field`, which is silent on failure.
- `scripts/minimal_init.lua` loads `ds_omega.utils.global` and contains test-only
  compatibility shims (silent `_G.prequire`, `table.unpack = table.unpack or unpack`);
  both have BUG-related comments — do not copy them into production code.
- Known channel quirks: `child.lua_get` prepends `return ` (chunks must be
  expressions); `vim.fn.writefile` from Lua mangles embedded `\n` into `\0` — write
  file contents with `io.open` (like production code does).


## Architecture — where things live

Bootstrapping: `init.vim` requires `lua/init.lua`, which (1) adds the `after/` dir to
`package.path`, (2) loads `ds_omega.utils.global` (defines the globals below), (3) loads
`general_settings` (`vim.opt` as tables), (4) sets up `restore_view`, (5) loads `plugins`
(lazy.nvim bootstrap + setup), then plugin-dependent modules.

- `lua/ds_omega/config/<Layer>/<plugin>.lua` — one lazy.nvim spec per plugin. Files return a
  `---@type LazySpec` table directly.
- `lua/layers_specification.lua` — **outdated** (packer era). Superseded by meta-layers +
  lazy mechanism. Still useful as documentation of how layers were originally grouped by
  purpose (see each layer's one-line comment).
- `lua/ds_omega/meta_layers/ds_omega_specs/Full/full.lua` — import list of top-level layers.
- `lua/ds_omega/autocommands/<name>.lua` + registration in `autocommands/init.lua`
  (`AUTOCOMMANDS` list).
- `lua/ds_omega/commands/<name>.lua` + registration in `commands/init.lua`.
- `lua/ds_omega/constants/` — `env`, `buftypes`, `filetypes`, `events`; aggregated by `init.lua`.
- `lua/ds_omega/modules/` — plugin-izable features; `lua/ds_omega/ds_omega_utils/` shared helpers.
- `testing/` — scratch files for manual e2e smoke checks (open them in nvim). Not a test suite.

### Adding a new feature

1. Add `lua/ds_omega/config/<Layer>/<plugin>.lua` returning a `LazySpec`.
2. Register the layer import in `lua/ds_omega/meta_layers/ds_omega_specs/Full/full.lua`
   (or `FirenvimCoding` if the layer is for browser mode).
3. Any new autocommand/command module must also be added to the corresponding aggregator list
   in `autocommands/init.lua` / `commands/init.lua`.
4. If the feature lives in `lua/ds_omega/modules/`, add a colocated `*.test.lua` (see
   "Automated tests" above).

## Commands

- **Run automated tests:** `nix-shell shell/shell.nix --run 'make test'` (from repo root;
  see "Automated tests" above).

- **Format Lua (whole repo):** `stylua lua/ after/` (config: `stylua.toml`).
- **Verify formatting (lint-style):** `stylua --check lua/ after/`.
- **Syntax-check one file:** `luac -p lua/ds_omega/config/Workspace/lualine.lua` (fast parse check).
- **Load one module in isolation (="single test"):** run this from the repo root with nvim on PATH:

  ```
  nvim --headless -u NONE \
    "+lua vim.opt.rtp:prepend(vim.fn.getcwd())" \
    "+lua package.path = vim.fn.getcwd()..'/lua/?.lua;'..vim.fn.getcwd()..'/lua/?/init.lua;'..package.path" \
    "+lua local ok, _ = pcall(require, 'ds_omega.config.tinykeymap'); assert(ok, 'module failed to load')" \
    "+qa"
  ```

  Replace the module path with the file you are working on. Any `require` of a plugin that
  isn't actually loaded in this minimal session will fail loudly via `prequire`'s error
  handler — that's expected; it just means you need to run the full config instead.

- **Full config smoke test:** `nvim --headless "+qa"` with this config active
  (respects `$NVIM_APPNAME`). Requires plugins installed; lazy.nvim clones itself into
  `stdpath('data')`. Watch stderr for errors.
- **Deps:** `:Lazy` (UI) and `:Lazy update`. `lazy-lock.json` is the lock file;
  `packer-lock.json` is a legacy packer artifact — don't touch it.
- **Regenerate cross-references in READMEs:** `lua gen_readmes.lua` (dry-run) or
  `lua gen_readmes.lua --write` to apply. No external deps (just POSIX shell).

## Shared utilities — reuse these before writing your own

Everything below already exists. Prefer it over re-implementing, and add new generic helpers
to `lua/ds_omega/utils/` instead of inlining them.

### Globals (defined in `lua/ds_omega/utils/global.lua`, loaded very early)

- `prequire(module)` → `(boolean), (module|nil)` — `xpcall`-wrapped `require`. **Always** use
  this for plugins/optional deps, never a bare `require`.
- `test_prequire(module)` → `boolean`.
- `P(...)` — debug print that returns the value (see `logging.P`).
- `log` → `require('ds_omega.utils.logging').log`; `get_logger` → `logging.get_logger`.
- `notify`, `notify_once`, `notify_throttled` — from `logging`.
- `to_lazy_keys(table)` — convert a mapping table into lazy keys.
- `prequire_plugin(name)` — `prequire` wrapper for plugin modules.

### `ds_omega.utils.os` — OS detection

```lua
local os_utils = require('ds_omega.utils.os')
os_utils.system_name() -- 'Linux' | 'Windows_NT' | 'Darwin' (SystemName)
os_utils.is('Windows_NT') -- boolean
```

Use `require('ds_omega.utils.os').is('<SystemName>')` for **all** platform branches. Do not
guess platform via `vim.fn.has('win32')`, raw `package.config`, or home-path heuristics. The
`SystemName` alias lives in `os.lua`; `constants/env.lua` also keys its `references` tables by
`SystemName`. (`general_settings.lua` uses `vim.fn.executable('pwsh.exe')` to pick the shell —
that's a capability check, the one legit exception.)

### `ds_omega.utils.logging` — log + notify

```lua
local logger = require('ds_omega.utils.logging').get_logger('Logseq')
logger:set_log_into({ file = true, messages = true, notify = false })
logger:info('msg', some_data)        -- :debug :warning :error
local notifier = logger:get_notifier({ title = '...' }) -- inherits logger name as title
notifier:error('Authorization error %s', user, { extra = response.error }, response)
notifier:info_once('One-shot msg')   -- shows only once
notifier:warning_throttled('...')    -- leading-edge throttle, 5s window
```

- Notifier methods: `debug/info/warning/error` + `_once` + `_throttled`. Payload can be a
  string or a table `{ msg = ..., title = ..., skip_log = true, ...notify opts }`; any extra
  args are logged.
- `logging.P(data)` — prints and returns unchanged (handy in pipelines / tests).
- `logging.log(name, hl, opts)` — low-level logger factory; prefer `get_logger`.

### Other `lua/ds_omega/utils/` modules

- `setters.init` — `set_settings(table)` (vim.opt apply), `set_global_variables(table)`
  (vim.g apply). Used to apply option tables; see `autocommands/filetype_sets.lua`.
- `set` — `Set`, `SetIntersection` indexable sets.
- Collection helpers in `utils.init.lua`: `IndexedSet(list)`, `IndexBy(iteratee, list)`,
  `list_deep_extend`, `tbl_map_keys`, `tbl_map_values`, `tbl_remove_key`.
- FP helpers: `apply_all(...)` (run several fns), `compose(...)`, `fp = fancyparams`.
- `create_augroup` / `create_autocmd` — re-exported `vim.api.nvim_create_augroup` /
  `nvim_create_autocmd` (require `ds_omega.utils` for these).
- `exec` (shell), `defer` (incl. `throttle_leading`), `git`, `file`, `rename`,
  `quickfix_list`, `luasnip`, `dlog`, `commands.lua`.

## Code style

### Lua modules

- Export style depends on module type:
  - Aggregator/util modules: `local M = {}` … `return M`.
  - Plugin specs / constants: bare `return { ... }` (with `---@type LazySpec` for configs).
- Document public functions with LuaCATS annotations: `---@param`, `---@return`,
  `---@generic`, `---@field`, `---@alias`, `---@type`, `---@class`, `---@deprecated`,
  `---@usage`. Types are written in parens, e.g. `---@param name (string)`.
- Every config plugin file starts with `---@type LazySpec` above the returned table.
- Comment sections use the `--` hierarchy: `-- # Section`, `-- * Sub-topic`,
  `-- - bullet`, `--   continuation`. Keep the annotative markers you find in the code:
  `TODO:`, `FIX:`, `REFACTOR:`, `INFO:`, `NOTE:`, `HELP:`, `BUG:`.

### Naming

- Modules/functions/files: `snake_case` (module names == file paths).
- Constants: `SCREAMING_SNAKE_CASE` (`ENV`, `NVIM_DATA`, `LOG_INTO`, `FILETYPE_SETS`, `KEY`).
- Collection/functional helpers: `PascalCase` (`IndexedSet`, `IndexBy`, `Set`, `SetIntersection`).
- Local data tables for plugins: `snake_case` (`navigation_mappings`).
- `require` style: `local KEY = require('ds_omega.config.keymappings._common.constants').KEY`;
  destructure pairs with comma: `local set, set_global = a.set, a.set_global`.

### Formatting

- **Trust `stylua.toml`**: indent 2 spaces, `column_width = 80`, Unix line endings,
  single quotes (`AutoPreferSingle`), call parentheses always.
- `lua.editorconfig` (EmmyLuaCodeStyle, used by the in-editor formatter) is deliberately
  stricter/different: 4-space, double quotes, 120 columns. It conflicts with StyLua — when in
  doubt, use StyLua. Older files were written with 4-space indent; match surrounding
  indentation when editing, run StyLua for new code.
- Align `=` in table assignments, trailing commas on multi-line table entries, each entry on
  its own line.
- Prefer single-quoted strings; use double quotes for vim `<Cmd>…<Cr>` patterns and for the
  literal strings passed to `vim.tbl_extend("force"/"error"/"keep", ...)`.

### Atomicity (helpers & early returns)

- **No deep nesting.** Decompose control flow into small single-purpose helper
  functions. Rule of thumb: if you need more than 2 nesting levels, or a
  function validates/constructs/iterates more than one notion at a time,
  extract a helper.
- **Early returns / guard clauses** over chained `if`s: validate one notion
  per block (`…type not correct → return nil`), avoid `and … and … and`
  pyramids spanning several concerns — split them or extract.
- **Builders with an explicit nil contract**: wrap data construction in a
  helper that returns `nil` per malformed entry instead of throwing, silently
  nesting guards, or partially building (see `strategies/registry.lua`
  `make_pair`).
- Prefer linear reading flow: each extracted helper describes one atomic step
  at the call site (e.g. `collect_resolutions → make_pair`).

### Typing (LuaCATS)

- **Every function is annotated** — public AND local helpers: `---@param` for
  each parameter, `---@return` for every possible outcome, including the nil
  variant of a result (e.g. `---@return (PathPair[]|nil) pairs_table`).
- **Structured data gets a named type, never a bare `(table)`**: declare the
  shape once with `---@class` (+ `---@field` list) or `---@alias` and reuse it
  in every signature it appears in (see `strategies/registry.lua`
  `OpencodeRegistryEntry`, `OpencodePathPair`, `OpencodeHomeBridgeCatalog`,
  and `strategies/matches.lua` aliases `OpencodePathPredicate`,
  `OpencodePathMapper`).
- Types are written in parens: `---@param name (string)`; nullable as
  `(string|nil)`; arrays as `(Thing[])`; maps as `table<string, Thing>`.
  Function types inline as `(fun(arg: string): boolean)` or via a named alias
  when reused/composed.
- Keep annotations correct when mutating code: they are part of the review
  surface (LSP relies on them; a stale `@return` is a bug of the same kind as
  a wrong return value).

### Error handling

- Use `prequire` for any module that may be absent (or not yet loaded):
  `local ok, mod = prequire('x'); if not ok then return end`.
- lazy config functions: `config = function(_, opts) local ok, p = prequire('plugin'); if not ok then return end; p.setup(opts) end`.
- Merge tables with `vim.tbl_extend("<mode>", ...)`: `"force"` to make a value authoritative
  (intentional override), `"error"` when a mismatch should throw. Prefer `"force"` for
  deliberate last-wins overrides.
- Return `nil` early on unavailable plugins rather than silently continuing broken setup.

### Keymappings (which-key tables)

- Format: `{ key = { action, 'Description', …opts }, … }` with `name = '…'` for groups.
  `action` is a function, a string command (`':Cmd<cr>'`), or a special key. Extra opts like
  `expr = true`, `silent = false` are appended as extra tuple entries.
- Special keys come from `ds_omega.config.keymappings._common.constants` (`KEY.forward_slash`,
  `KEY.<S-t>`, etc.) or quoted: `['<S-t>']`.
- To make a mapping authoritative, re-merge with `vim.tbl_extend("force", base, override)`.
- **Plugin keymappings placement (established convention):** every plugin that has
  keymappings keeps them in a **separate `keymappings.lua` beside the plugin spec** (a
  directory module: `<plugin>/init.lua` + `<plugin>/keymappings.lua`, e.g.
  `config/Editing/auto_save/` or `config/NeovimDevelopment/mini_test/`). The keymappings
  file returns a which-key-format table keyed by mode; there is **never** an inline
  `keys = {...}` table in the spec. Spec wiring: expose `M.keymappings` in `init.lua`, use
  `keys = to_lazy_keys(M.keymappings)` in the spec (gate per-key load conditions via lazy
  key opts, e.g. `ft`), and register the which-key view in `config` via
  `require('ds_omega.ds_omega_utils').apply_plugin_keymappings(M.keymappings)`.
  Actions inside the file use the `cmd '...'` helper from
  `config.keymappings._common.utils` for command strings.

### Autocommands

- Use `utils.create_augroup` / `utils.create_autocmd` (`utils = require('ds_omega.utils')`).
  Always pass `desc` and `clear = true` in the group opts. Keep one concern per module.

### Vimscript (`init.vim`, `after/ftplugin`, `abbreviations.vim`)

- 2-space indent, section comments `-- #`/`-- *`, `let g:...` for globals. Wrap autocmds in
  `augroup … autocmd! … augroup END`. Prefer `noremap`/`nnoremap`. New abbreviations can be
  appended to `abbreviations.vim`.

### Environment & portability

- All machine-specific paths come from `lua/ds_omega/constants/env.lua` (hardcoded personal
  paths: `~/.bookmarks`, `InfoField__References`, Windows drive letters). Never inline new
  absolute paths in modules — add them to `env.lua`.
- All OS branches go through `require('ds_omega.utils.os').is('<SystemName>')` /
  `.system_name()`. No ad-hoc platform checks.
