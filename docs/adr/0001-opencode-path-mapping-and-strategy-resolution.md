# ADR 0001: Opencode server path-mapping and strategy resolution for concurrent sessions

- **Status:** Accepted
- **Date:** 2026-09-17
- **Amended by:** ADR 0002 (session-directory safety)
- **Context:** `ds_omega.modules.opencode_launcher`, opencode.nvim integration

## Context

The launcher provides multiple strategies (variants of opencode servers:
`os`, `docker`, `darkGreen-tangerineDream-green`, `darkGreen-tangerineDream`).
The opencode.nvim plugin's global `config.server` exposes `path_map`,
`spawn_command` and `kill_command` callbacks with **no per-server context**:

- `spawn_command(port, url)` — port is known.
- `kill_command(port, url)` — port is known.
- `path_map(host_path)` — nothing but the path itself.

The launch strategy was resolved lazily on every callback by re-reading a
single global file (`stdpath('data')/opencode_launch_mode`). When two servers
with different strategies run concurrently (two Neovim instances, or several
directory-locked sessions in one instance), the second launch overwrites the
file and the first server's `path_map`/`kill_command` silently switch to the
wrong strategy. Symptom: windows of the first server stop showing model
thought-process updates because mapped paths no longer resolve inside the
correct container.

Relevant facts constraining the design:

- opencode.nvim keeps its own map `opencode_port_mappings.json` keyed by port
  (entries: `directory`, `nvim_pids`, `url`, ...). We must not write to it,
  but reading it is safe and it already prunes dead instances.
- With `lock_session_to_directory = true`, each session has a distinct
  directory and port — directory is the natural strategy key.
- The container volume layout for `darkGreen-tangerineDream` is defined in
  `Unix_dotfiles/lib/runtime-home-bridge` — a Nix catalog of
  host↔container path pairs, materialized per container at runtime.

## Decision

### 1. Strategy resolution is layered, most-precise-first

`path_map(host_path)` / `kill_command(port, url)` resolve the strategy
through a launcher-owned registry at
`stdpath('data')/opencode_strategy_mappings.json`:

```json
{
  "16045": {
    "mode": "darkGreen-tangerineDream-green",
    "directory": "/shared/archive-resources-/Shared/Configs/NeoVim_config"
  }
}
```

written by `spawn_command` (port, mode, cwd are all known at spawn time) and
pruned by dropping entries whose port no longer appears in the plugin's
`opencode_port_mappings.json` (read-only dependency; entries are kept if that
file is unreadable, as what maps is harmless).

Resolution order (most-precise-first; registry/catalog outrank heuristics):

1. **`kill_command`**: registry `port → mode` (exact).
2. **`path_map`**:
   a. **session-directory prefix match** on registry `directory` values
      (longest prefix; matches the session directory itself *and* files below
      it; ties broken by the most recent `ts`),
   b. **runtime-home-bridge catalog ownership** — the catalog emitted from
      each system's compose file during container bootstrap (see §4); the
      catalog whose host prefix covers the path (longest prefix wins) owns it,
   c. strategy-owned **`matches(host_path)` predicates** of strategies in
      registration order (built from `strategies/matches.lua` batteries:
      `under`, `not_under`, `any`; e.g. `-green` claims the session
      directory, `darkGreen-tangerineDream` claims the HOME tree) — **legacy
      heuristic fallback only**,
   d. **launch-mode file fallback** (`read_launch_config()` — preserves
      single-server behaviour),
   e. `DEFAULT_LAUNCH_MODE`.
3. Launch via explicit mode (`OpencodeDsOmega ... <strategy>`) resets the
   in-memory cache so the *next* launch picks the new mode; running servers
   are unaffected.

The predicate layer is deliberately last: the predicates are broad (`-green`
matches the whole cwd tree before `darkGreen-tangerineDream` is reached), so
consulting them first let a base-spawned session inherit the `-green`
`cwd → /app` mapping and send `directory=/app` to a container that never
mounted it. The registry and the bootstrap catalog are the accurate signals;
predicates exist only for paths neither of them knows about.

### 2. Per-strategy predicates are functions, composed from batteries

Strategy definitions stay declarative-function based — no global heuristic
hardcoded in the resolver. The launcher ships composable, "batteries-included"
predicates/helpers under `strategies/`, and strategies compose them:

- `matches.host_prefix(prefix)` — path under a fixed host root.
- `matches.home(path)` (home heuristic) — path under the strategy's homes;
  composable with exclusions (`not_under`, `any` combinators).
- `mapper.from_pairs(pairs)` — ordered `{ host, container }` pair table with
  longest-prefix-wins substitution, for `path_map` implementations.
- Derived table from the runtime-home-bridge catalog (see §4).

Example (target shape for `darkGreen-tangerineDream`):

```lua
matches = compose.any(
  matches.home_prefix(require('ds_omega.constants.env').HOME .. '/.bookmarks'),
  matches.home_prefix(function() return vim.fn.getcwd() end)
)
```

An optional `priority` field breaks ties when several predicates match
(lower wins); without it, recency decides.

### 3. Path mapping as a declarative pair table

Strategies may declare `path_mappings = { { host = ..., container = ... } }`;
the launcher's default `path_map` performs longest-prefix substitution over
it. Strategies keeping custom `path_map` functions are unaffected (backwards
compatible). For `darkGreen-tangerineDream` this replaces the current blanket
`HOME → /home/tangerineDream` rewrite, which is just the degenerate single
pair of this table.

ADR 0002 extends this section with the **mapped-or-safe** contract: a session
directory must resolve either through a verified volume pair or to a safe
container directory, never to an impossible host path. The static
`HOME → /home/tangerineDream` rewrite is retained only as an "assumed"
fallback for non-session paths.

### 4. Deriving the pair table from the runtime-home-bridge (LANDING COMPLETE)

The authoritative volume map lives in
`Unix_dotfiles/lib/runtime-home-bridge/default.nix`
(`catalogs.<system>.variants`, `mkResolutions`). The deployed bridge emits a
**full catalog artifact** at
`/zsalt/var-/<systemBaseName>@<systemName>/share/runtime-home-bridge/catalog.json`
(`<systemBaseName>` = strategy name without `darkGreen-`, `<systemName>` =
full strategy name), exposed to the host via a compose bind mount
(`/z<systemBaseName>/share/runtime-home-bridge` inside the container; the
`configs/runtime-home-bridge/<variant>.json` files remain host-side
selectors `{version, variant}` for the bridge service).

Artifact shape (as emitted today):

```json
{
  "version": 1,
  "homeDirectory": "/home/tangerineDream",
  "namespaceRoot": "/usr/local/darkGreen-/tangerineDream",
  "zNamespaceRoot": "/ztangerineDream",
  "resolutions": {
    "<homeDirectory>/<target>": "<root>/<source>"
  },
  "variants": {
    "<variant>": [
      {
        "zSource": null,
        "source": "<source>",
        "target": "<target>"
      }
    ]
  }
}
```

Loader semantics (`strategies/registry.lua` `get_catalog_info` /
`get_catalog_mappings`):

- Preferred source: the artifact's pre-resolved `resolutions` map (the
  `zSource -> source -> target` chains are already resolved there; keys not
  under `homeDirectory` are skipped).
- Fallback: derive the same pairs from `variants` entries
  (`zSource ? zNamespaceRoot/zSource : namespaceRoot/source`).
- **Rebase rule**: resolution keys are container-side homes while paths
  arriving at `path_map` are nvim-HOST paths; the loader prefixes every host
  side with the nvim HOME instead of the catalog `homeDirectory`. For
  `darkGreen-tangerineDream` the homes coincide; for
  `darkGreen-tangerineDream-green` the container home differs
  (`/home/tangerineDream-green`) and the rebase is what makes host paths
  resolve.
- Results are cached per strategy name for the nvim session
  (`_catalog_cache` / `reset_catalog_cache`); `nil` results cache as a
  negative entry (no reloading per `path_map` call).
- Each pair carries `host_aliases`: the canonical `realpath(host_prefix)`.
  Aliases are fields on the existing pair, never extra pairs, so pair counts
  stay stable. Resolution checks logical and alias prefixes with
  longest-prefix-wins, which maps both `~/.bookmarks/projects/...` and its
  symlink target `~/Projects/...` to the same container path (ADR 0002).
- `path_map` wiring (per §3): strategies prefer the volume-exact pair table
  (`matches.from_home_bridge_catalog` + `from_pairs`,
  longest-prefix-wins) and keep their static mappings as fallback
  (`cwd → /app` session files for `-green`; blanket
  `HOME → /home/tangerineDream` for `darkGreen-tangerineDream`). Without
  the artifact, behavior is exactly the pre-catalog one.

## Consequences

- Concurrent servers with different strategies no longer clobber each other;
  `kill_command` and `spawn_command` become exact (port-keyed).
- `path_map` for paths outside all registered roots (stray dotfiles) resolves
  via the launch-mode fallback — identical to today's behaviour.
- Multi-strategy sessions rooted at the *same* directory remain inherently
  ambiguous: the plugin gives `path_map` no server context, so two
  *simultaneously live* servers sharing one host directory cannot be told
  apart. The registry
  (newest registration wins on ties) and the bootstrap catalog resolve every
  other case accurately; predicates are only a last-resort fallback.
- New file `opencode_strategy_mappings.json` in `stdpath('data')` — owned
  solely by the launcher.
- Costs an extra read of the plugin's mappings file per resolution (cheap,
  cached in memory per instance).
- ADR 0002 adds safety on top of these rules: catalog aliases close the
  symlink-spelling gap, registry entries store `directory_real`, and unmapped
  session directories fall back to a strategy safe cwd instead of a host path
  the container cannot see. Unmapped files still pass through unchanged, so
  they keep failing predictably with `ENOENT`.

## Related

- `.agents/AGENTS.md` — module conventions.
- `Unix_dotfiles/lib/runtime-home-bridge/default.nix` — catalog source of truth.
- opencode.nvim `lua/opencode/port_mapping.lua`, `lua/opencode/util.lua` —
  plugin-side registry and single global `path_map`.
