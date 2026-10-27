-- Host/container path primitives for opencode strategies.
--
-- The plugin calls `path_map` with host paths, while the server lives inside
-- a container (or on the host itself). This module owns the safe, reusable
-- pieces of that translation:
--
-- - lexical normalization and boundary-safe prefix checks,
-- - memoized `realpath`, so symlinked bookmark roots resolve to the same
--   catalog volume as their logical spelling,
-- - catalog pair resolution with symlink aliases,
-- - the session-directory fallback contract from ADR 0002 (mapped or safe,
--   never a silently impossible container path).
--
-- No function here executes a container process: all decisions are lexical or
-- filesystem metadata (`fs_stat`) checks on the host.
local logging = require('ds_omega.modules.opencode_launcher.logging')

local M = {}

-- # Small predicates -----------------------------------------------------------

---@param value (any)
---@return (boolean) present
local function is_nonempty_string(value)
  return type(value) == 'string' and #value > 0
end

---@return (table) uv
local function uv()
  return vim.uv or vim.loop
end

-- # Host home ------------------------------------------------------------------

--- The NVIM host's HOME. Always derived from the live environment (never from
--- a catalog's `homeDirectory`, which is container-side): the two may differ,
--- e.g. `/home/ds13` on the host vs `/home/tangerineDream-green` in a
--- container.
---@return (string) home
function M.host_home()
  local home = vim.fn.getenv('HOME')
  if is_nonempty_string(home) and home ~= vim.NIL then
    return M.normalize(home)
  end

  local expanded = vim.fn.expand('~')
  if is_nonempty_string(expanded) and expanded ~= '~' then
    return M.normalize(expanded)
  end

  return M.normalize(require('ds_omega.constants.env').HOME)
end

-- # Normalization / realpath ---------------------------------------------------

--- Normalize a host path for comparisons: no trailing slash (except root) and
--- forward slashes. This is deliberately lexical: it never touches the
--- filesystem and never resolves symlinks (see `realpath`).
---@param path (string|nil)
---@return (string) normalized Empty string for nil/invalid input
function M.normalize(path)
  if type(path) ~= 'string' or #path == 0 then
    return ''
  end

  local normalized = path:gsub('\\', '/')
  normalized = normalized:gsub('/+$', '')
  if normalized == '' then
    return '/'
  end
  return normalized
end

-- Positive results and known misses are both memoized (`false` = missing), so
-- per-`path_map` calls do not stat the same prefix repeatedly.
local _realpath_cache = {}

--- Memoized `fs_realpath`. Returns nil for missing/invalid paths (including
--- paths whose parent does not exist), which callers treat as "no alias".
---@param path (string|nil)
---@return (string|nil) resolved
function M.realpath(path)
  local key = M.normalize(path)
  if key == '' then
    return nil
  end

  local cached = _realpath_cache[key]
  if cached ~= nil then
    return cached or nil
  end

  local ok, resolved = pcall(uv().fs_realpath, key)
  if not ok or not is_nonempty_string(resolved) then
    _realpath_cache[key] = false
    return nil
  end

  resolved = M.normalize(resolved)
  _realpath_cache[key] = resolved
  return resolved
end

--- Compare two paths, following symlinks when the lexical spellings differ.
---@param first (string|nil)
---@param second (string|nil)
---@return (boolean) same
function M.same_path(first, second)
  local a = M.normalize(first)
  local b = M.normalize(second)
  if a == '' or b == '' then
    return false
  end
  if a == b then
    return true
  end

  local real_a = M.realpath(a)
  if not real_a then
    return false
  end
  return real_a == M.realpath(b)
end

-- # Prefix matching ------------------------------------------------------------

--- Boundary-safe "is `path` under (or equal to) `prefix`". `'/a/bc'` is not
--- under `'/a/b'`.
---@param path (string|nil)
---@param prefix (string|nil)
---@return (boolean) under
function M.is_under(path, prefix)
  local normalized_path = M.normalize(path)
  local normalized_prefix = M.normalize(prefix)
  if normalized_path == '' or normalized_prefix == '' then
    return false
  end
  if normalized_path == normalized_prefix then
    return true
  end
  if normalized_prefix == '/' then
    return normalized_path:sub(1, 1) == '/'
  end
  return normalized_path:sub(1, #normalized_prefix + 1)
    == normalized_prefix .. '/'
end

--- All spellings of a prefix that should be considered during matching: the
--- logical path plus its canonical (`realpath`) form when they differ.
---@param prefix (string|nil)
---@return (string[]) variants
function M.prefix_variants(prefix)
  local normalized = M.normalize(prefix)
  if normalized == '' then
    return {}
  end

  local variants = { normalized }
  local resolved = M.realpath(normalized)
  if resolved and resolved ~= normalized then
    variants[#variants + 1] = resolved
  end
  return variants
end

--- Map `host_path` through one mount prefix, checking the logical prefix and
--- its symlink-resolved alias. Returns nil when the path is not covered.
---@param host_path (string)
---@param host_prefix (string)
---@param container_prefix (string)
---@return (string|nil) container_path
function M.map_mount(host_path, host_prefix, container_prefix)
  local normalized_host = M.normalize(host_path)
  if normalized_host == '' or not is_nonempty_string(container_prefix) then
    return nil
  end

  for _, prefix in ipairs(M.prefix_variants(host_prefix)) do
    if M.is_under(normalized_host, prefix) then
      return M.normalize(container_prefix .. normalized_host:sub(#prefix + 1))
    end
  end
  return nil
end

-- # Catalog pairs --------------------------------------------------------------

---@class OpencodePathPair
---@field host (fun(): string)|string Host-side prefix (function for lazy state)
---@field container (string|fun(): string) Container-side prefix
---@field host_aliases string[]|nil Canonical aliases for the host prefix

--- Logical host spellings declared by a pair (before aliases).
---@param pair (OpencodePathPair)
---@return (string[]) hosts
local function logical_pair_hosts(pair)
  local host = pair.host
  local value = type(host) == 'function' and host() or host
  if not is_nonempty_string(value) then
    return {}
  end
  return { M.normalize(value) }
end

--- All host prefixes for a pair: the logical host plus attached aliases.
---@param pair (OpencodePathPair)
---@return (string[]) hosts
function M.pair_hosts(pair)
  local hosts = {}
  local seen = {}

  local function add(host)
    local normalized = M.normalize(host)
    if normalized == '' or seen[normalized] then
      return
    end
    seen[normalized] = true
    hosts[#hosts + 1] = normalized
  end

  for _, host in ipairs(logical_pair_hosts(pair)) do
    add(host)
  end
  for _, alias in ipairs(pair.host_aliases or {}) do
    add(alias)
  end

  return hosts
end

--- Attach `realpath(host)` as an alias on every pair. Aliases are stored on
--- the existing pair (never appended as extra pairs), so pair counts and
--- container-side mappings stay stable.
---@param pairs_table (OpencodePathPair[]|nil)
---@return (OpencodePathPair[]) pairs_table
function M.attach_aliases(pairs_table)
  for _, pair in ipairs(pairs_table or {}) do
    pair.host_aliases = pair.host_aliases or {}

    local seen = {}
    for _, alias in ipairs(pair.host_aliases) do
      seen[M.normalize(alias)] = true
    end

    for _, host in ipairs(logical_pair_hosts(pair)) do
      local resolved = M.realpath(host)
      if resolved and resolved ~= host and not seen[resolved] then
        pair.host_aliases[#pair.host_aliases + 1] = resolved
        seen[resolved] = true
      end
    end
  end

  return pairs_table or {}
end

-- # Session-directory fallback -------------------------------------------------

--- The session directory known to this Neovim instance. The opencode plugin
--- derives its session directory from `path_map(current_cwd)`; the *host*
--- spelling is what registry entries and our exact-session check use.
---@return (string) directory
function M.current_session_directory()
  return M.normalize(vim.fn.getcwd())
end

--- Is `path` the exact current session directory (canonical or symlink
--- spelling)? Files below it are not exact-session matches.
---@param path (string|nil)
---@return (boolean) is_session_directory
function M.is_session_directory(path)
  return M.same_path(path, M.current_session_directory())
end

---@param path (string|nil)
---@return (boolean) is_directory
local function is_existing_directory(path)
  local normalized = M.normalize(path)
  if normalized == '' then
    return false
  end

  local ok, stat = pcall(uv().fs_stat, normalized)
  return ok and stat ~= nil and stat.type == 'directory'
end

--- Safe container fallbacks, in the user-approved order:
--- `container_home/.bookmarks` -> `container_home` -> `namespaceRoot` ->
--- `/tmp` -> `/`.
---
--- Catalog roots are CONTAINER-side paths and must never be host-`fs_stat`ed:
--- the nvim client may run with a different HOME than the container. The
--- `.bookmarks` candidate is only used when the catalog itself proves it, via
--- a container-side `resolutions` key under `homeDirectory/.bookmarks`.
--- `/tmp` and `/` are unconditional finals.
---@param catalog_info (OpencodeCatalogInfo|nil)
---@return (string) safe_cwd
function M.safe_cwd_for(catalog_info)
  local candidates = {}
  local seen = {}

  local function add(path)
    local normalized = M.normalize(path)
    if normalized ~= '' and not seen[normalized] then
      seen[normalized] = true
      candidates[#candidates + 1] = normalized
    end
  end

  local container_home = catalog_info and catalog_info.homeDirectory
  if is_nonempty_string(container_home) then
    if catalog_info.has_bookmarks then
      add(container_home .. '/.bookmarks')
    end
    add(container_home)
  end

  local namespace_root = catalog_info and catalog_info.namespaceRoot
  if is_nonempty_string(namespace_root) then
    add(namespace_root)
  end

  add('/tmp')
  add('/')

  return candidates[1] or '/'
end

--- Resolve a strategy's declared `safe_cwd` (string or function of catalog
--- info). Custom strategies keep whatever they declared.
---@param strategy (table|nil)
---@param catalog_info (OpencodeCatalogInfo|nil)
---@return (string|nil) safe_cwd
function M.strategy_safe_cwd(strategy, catalog_info)
  local declared = strategy and strategy.safe_cwd

  if type(declared) == 'function' then
    local ok, value = pcall(declared, catalog_info)
    if ok and is_nonempty_string(value) then
      return value
    end
    return nil
  end

  if is_nonempty_string(declared) then
    return declared
  end
  return nil
end

local _notified = {}

--- Warn once per `(strategy, path)` pair. The first call returns true so
--- tests (and future diagnostics) can assert the once-only behaviour without
--- intercepting the notification backend.
---@param strategy_name (string|nil)
---@param host_path (string)
---@return (boolean) notified
function M.notify_unmapped_session_directory(strategy_name, host_path)
  local key = tostring(strategy_name or 'unknown')
    .. '\0'
    .. M.normalize(host_path)
  if _notified[key] then
    return false
  end
  _notified[key] = true

  logging.notify(
    string.format(
      'Opencode session directory %s is unmapped for strategy %s; using safe cwd',
      host_path,
      strategy_name or 'unknown'
    ),
    vim.log.levels.WARN
  )
  return true
end

--- Apply the ADR 0002 fallback contract to an unmapped host path:
--- 1. exact session directory -> safe cwd (with a once-per-path warning),
--- 2. existing host directory -> safe cwd (debug log only),
--- 3. anything else (notably files) -> unchanged, for a predictable ENOENT.
---@param host_path (string)
---@param opts (table|nil) `{ safe_cwd?, strategy_name?, is_session_directory? }`
---@return (string) mapped_path
function M.with_session_fallback(host_path, opts)
  opts = opts or {}

  local safe_cwd = opts.safe_cwd
  if not is_nonempty_string(safe_cwd) then
    return host_path
  end

  local is_session = opts.is_session_directory
  if is_session == nil then
    is_session = M.is_session_directory(host_path)
  end

  if is_session then
    M.notify_unmapped_session_directory(opts.strategy_name, host_path)
    return safe_cwd
  end

  if is_existing_directory(host_path) then
    logging.log(
      string.format(
        'Unmapped host directory %s for strategy %s; using safe cwd %s',
        host_path,
        opts.strategy_name or 'unknown',
        safe_cwd
      )
    )
    return safe_cwd
  end

  return host_path
end

-- # Pair resolution ------------------------------------------------------------

--- Resolve an ordered catalog pair table with longest-prefix-wins over each
--- pair's logical host and aliases. Without `opts.safe_cwd`, unmatched paths
--- are returned unchanged. With it, the ADR 0002 fallback contract applies.
---
--- Returns the mapped path plus whether a verified pair matched.
---@param pairs_table (OpencodePathPair[]|nil)
---@param host_path (string)
---@param opts (table|nil) `{ safe_cwd?, strategy_name?, is_session_directory? }`
---@return (string) mapped_path
---@return (boolean) matched
function M.resolve_pairs(pairs_table, host_path, opts)
  local normalized_host = M.normalize(host_path)
  local best_prefix, best_container, best_len

  for _, pair in ipairs(pairs_table or {}) do
    for _, prefix in ipairs(M.pair_hosts(pair)) do
      if
        M.is_under(normalized_host, prefix)
        and (not best_len or #prefix > best_len)
      then
        best_prefix, best_container, best_len = prefix, pair.container, #prefix
      end
    end
  end

  if best_prefix then
    local container = type(best_container) == 'function' and best_container()
      or best_container

    if is_nonempty_string(container) then
      local suffix = normalized_host:sub(best_len + 1)
      return M.normalize(container .. suffix), true
    end
  end

  return M.with_session_fallback(host_path, opts), false
end

--- Forget memoized filesystem state. Called whenever the catalog is reloaded
--- (e.g. after a container bootstrap writes a fresh artifact). The
--- notification once-cache intentionally survives: warnings are once per
--- Neovim session, not once per catalog reload.
function M.reset_cache()
  _realpath_cache = {}
end

return M
