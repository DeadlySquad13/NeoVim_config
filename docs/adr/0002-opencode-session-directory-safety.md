# ADR 0002: Opencode session-directory safety

- **Status:** Accepted
- **Date:** 2026-10-26
- **Amends:** ADR 0001 (path mapping and strategy resolution)
- **Context:** `ds_omega.modules.opencode_launcher`, opencode.nvim integration

## Context

ADR 0001 resolved the correct strategy per session: the per-session registry
outranks the runtime-home-bridge catalog, which outranks heuristic predicates
and the launch-mode fallback. It did not guarantee that the resulting path is
visible inside the container.

A real failure exposed that gap. A session directory was stored as
`/home/ds13/Projects/--personal/AiAssistance__`. Neovim's `getcwd()` resolved
the symlink `~/.bookmarks/projects` to the physical `~/Projects`, while the
catalog keys use the logical bookmark spelling. The physical path matched no
pair, `from_pairs` returned it unchanged, the container had no `/home/ds13`,
and the shell failed at spawn with `ENOENT` from `posix_spawn`.

The host-home mismatch hypothesis was false: `env.HOME` is host-derived
(`vim.fn.getenv('HOME')`). Both homes may legitimately differ and neither may
be hardcoded.

Plugin semantics constrain the fix:

- The session directory is `path_map(current_cwd or vim.fn.getcwd())`.
- `spawn_command(port, url)` cannot set or override that directory.
- `apply_path_map` wraps `path_map` in `pcall` and falls back to the original
  host path on error/nil, so "fail fast" inside `path_map` is impossible.
- `lock_session_to_directory` only controls following `DirChanged`; it stays
  `true`.

## Decision

### 1. Mapped-or-safe contract

For every `host_path`, the resolved strategy applies these steps in order:

1. **Verified mount** — a catalog pair (logical host prefix or alias) covers
   the path; longest prefix wins and the container suffix is preserved.
2. **Exact session directory** — if the path is the current session directory
   and no verified mapping exists, return the strategy's `safe_cwd`.
3. **Directory-shape safety net** — if an unmapped path is an existing host
   directory, return `safe_cwd` (debug log only).
4. **Otherwise unchanged** — notably unmapped files keep their host path, so
   they fail with a predictable `ENOENT` instead of being redirected to an
   unrelated directory.

The safe-cwd warnings for step 2 are emitted once per `(strategy, path)` pair.

### 2. Safe-cwd order

`safe_cwd` is a container-side path. It must not be host-`fs_stat`ed: the
nvim client can run on a different host (`HOME=/home/ds13`) than the
container (`homeDirectory=/home/tangerineDream`).

The order is:

1. `container_home/.bookmarks` (`container_home` = catalog `homeDirectory`)
   **only when the catalog proves it** with a container-side `resolutions`
   key under that directory;
2. `catalog.homeDirectory`;
3. `catalog.namespaceRoot`;
4. `/tmp`;
5. `/`.

`/tmp` and `/` are the only unconditional finals. With no catalog info the
result is `/tmp`, then `/`.

Strategies may declare `safe_cwd` as a string or as a function of the catalog
info; custom strategies preserve the field unchanged.

- Base `darkGreen-tangerineDream` uses the provider above.
- `darkGreen-tangerineDream-green` and `docker` declare `/app`.
- `os` has no container fallback (`safe_cwd = nil`).

### 3. Symlink-alias-aware catalog pairs

When catalog pairs are built, each pair gets `host_aliases` containing
`realpath(host_prefix)`. Aliases are fields on the existing pair, not extra
pairs, so pair counts and container mappings stay stable. Resolution checks
the logical prefix and every alias, with longest-prefix-wins and boundary-safe
matching. This maps both `~/.bookmarks/projects/...` and `~/Projects/...` to
the same container target.

Registry entries likewise store `directory_real` next to `directory`.
`get_entry_for_path` matches either spelling, so a session launched from a
symlink remains resolvable from its canonical path and vice versa.

### 4. No per-call container execution

All decisions are lexical or host filesystem metadata (`fs_stat`,
`fs_realpath`, memoized per session). `path_map` never spawns `docker exec`,
`realpath` inside the container, or any other process. A fresh bootstrap
still resets the caches through `reset_catalog_cache()`.

## Preserved behaviour

- Green keeps `cwd -> /app` as its first rule, then the catalog, then the
  session fallback. Its cwd rule now checks the canonical spelling too.
- Base keeps the catalog first; the static
  `HOME -> /home/tangerineDream` rewrite remains an "assumed" fallback for
  non-session paths only.
- Docker keeps its existing `cwd -> /app` mapping and gains only the
  `safe_cwd` metadata.
- `os` remains an identity mapping.
- ADR 0001 precedence is unchanged: registry, catalog, predicates, launch
  mode. ADR 0002 only makes the selected strategy's mapping safe.

## Consequences

- A session directory can no longer be mapped to a path the container cannot
  see merely because the host spelling differs.
- Unmapped files remain inaccessible (unchanged host path). This is
  intentional: silently redirecting files to `safe_cwd` would hide bugs and
  make `ENOENT` unpredictable.
- The directory-shape net may redirect an unmapped existing directory that
  the user expected to pass through. It is debug-logged and limited to
  directories.
- Safe-cwd candidates are never host-`fs_stat`ed. Catalog roots are
  container-side existence proofs; `.bookmarks` additionally requires a
  container-side resolution key under it. Strategy-declared values such as
  `/app` are likewise accepted without a host check.
- Alias attachment costs one memoized `fs_realpath` per catalog prefix, not
  per `path_map` call.
- Option B (executing a mapping probe inside the container) was not
  implemented; it would add per-call process cost and still could not fix
  `spawn_command`'s inability to override the session directory.

## Related

- `docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md`
- `lua/ds_omega/modules/opencode_launcher/strategies/paths.lua`
- `lua/ds_omega/modules/opencode_launcher/strategies/registry.lua`
- `lua/ds_omega/modules/opencode_launcher/strategies/config.lua`
- `lua/ds_omega/config/AiAssistance/opencode/settings.lua`
