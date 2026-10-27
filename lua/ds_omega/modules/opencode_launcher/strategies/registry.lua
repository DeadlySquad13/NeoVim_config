-- Per-session strategy registry for concurrent opencode servers.
--
-- The opencode.nvim plugin exposes `path_map`/`kill_command` callbacks with
-- no per-server context, and the last-written global launch mode used to be
-- re-resolved on every call - so a second server with another strategy
-- silently hijacked the first server's mapping (see
-- docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md).
--
-- This module keeps launcher-owned state at
-- `stdpath('data')/opencode_strategy_mappings.json`, keyed by port:
--
--   { "16045": { "mode": "darkGreen-tangerineDream-green",
--                "directory": "/path/of/session", "ts": 1700000000 } }
--
-- It is written by the launcher's `spawn_command` wrapper (which is the only
-- place where port, mode and session directory are known simultaneously) and
-- resolved by `kill_command` (exact, by port) and `path_map` (by session-
-- directory prefix match).
--
-- The plugin's own `opencode_port_mappings.json` is used READ-ONLY for stale
-- entry pruning: the plugin already removes dead instances there, so an entry
-- missing (for longer than the grace period) from that file means its server
-- is gone. If that file is unreadable, pruning is skipped (harmless).
local paths = require('ds_omega.modules.opencode_launcher.strategies.paths')

local M = {}

---@class OpencodeRegistryEntry
---@field mode string Strategy name
---@field directory string Session directory (logical host spelling)
---@field directory_real string|nil Canonical (`realpath`) session directory
---@field ts number|nil `os.time()` at registration (may be absent in
---   hand-edited registry files; treated as stale-eligible only via grace).

---@alias OpencodePortMappings table<string, OpencodeRegistryEntry>

---@class OpencodePathPair
---@field host (fun(): string)|string Host-side prefix
---@field container string|fun(): string Container-side prefix
---@field host_aliases string[]|nil Canonical aliases of the host prefix

---@class OpencodeCatalogInfo
---@field strategy_name string Catalog owner
---@field homeDirectory string|nil Container-side home
---@field namespaceRoot string|nil Container-side namespace root
---@field zNamespaceRoot string|nil Container-side z-namespace root
---@field pairs OpencodePathPair[] Volume pairs (aliases attached)
---@field has_bookmarks boolean Catalog proves `homeDirectory/.bookmarks`
---@field safe_cwd string|nil Session fallback resolved from this catalog

---@class OpencodeHomeBridgeMapping
---@field zSource string|nil
---@field source string|nil
---@field target string|nil Volume target relative to the (container) home

---@class OpencodeHomeBridgeCatalog
---@field version number
---@field homeDirectory string|nil Container-side home (mirrors nvim layouts)
---@field namespaceRoot string|nil
---@field zNamespaceRoot string|nil
---@field resolutions table<string, string>|nil Pre-resolved host->container map
---@field variants table<string, OpencodeHomeBridgeMapping[]>|nil

---@return (table) config
local function launcher_config()
    return require('ds_omega.modules.opencode_launcher.config')
end

-- # File IO -------------------------------------------------------------------

---@return (string) path
local function registry_file()
    return launcher_config().STRATEGY_MAPPINGS_FILE
end

---@return (OpencodePortMappings) mappings
function M.load()
    local f = io.open(registry_file(), 'r')
    if not f then
        return {}
    end
    local content = f:read('*a')
    f:close()

    local ok, data = pcall(vim.json.decode, content or '')
    if ok and type(data) == 'table' then
        return data
    end
    return {}
end

---@param mappings (table) Registry-compatible mapping table
---@return (boolean) success
function M.save(mappings)
    local f = io.open(registry_file(), 'w')
    if not f then
        require('ds_omega.modules.opencode_launcher.logging').notify_once(
            'Failed to open strategy registry file for writing', vim.log.levels.ERROR
        )
        return false
    end
    f:write(vim.json.encode(mappings))
    f:close()
    return true
end

-- # Pruning -------------------------------------------------------------------

--- Read the plugin's port mappings (READ-ONLY, untouched). The file may be
--- absent (plugin never ran) - that is not an error.
---@return table<string, any>|nil plugin_mappings
function M.load_plugin_port_mappings()
    local f = io.open(launcher_config().OPENCODE_PLUGIN_MAPPINGS_FILE, 'r')
    if not f then
        return nil
    end
    local content = f:read('*a')
    f:close()

    local ok, data = pcall(vim.json.decode, content or '')
    if ok and type(data) == 'table' then
        return data
    end
    return nil
end

--- Drop our entries whose port does not appear in the plugin's mappings file
--- anymore (i.e. the plugin has already pruned that dead server) and which
--- are older than the grace period. The grace period prevents racing with the
--- plugin's own registration, which happens right after (not before) our
--- `spawn_command`. When the plugin file is unreadable, pruning is skipped.
function M.prune()
    local now = os.time()
    local ttl = launcher_config().REGISTRY_TTL

    local plugin_mappings = M.load_plugin_port_mappings()
    if not plugin_mappings then
        return
    end

    local mappings = M.load()
    local changed = false

    for port_key, entry in pairs(mappings) do
        local is_stale = plugin_mappings[port_key] == nil
            and (entry.ts or 0) <= now - ttl

        if is_stale then
            mappings[port_key] = nil
            changed = true
        end
    end

    if changed then
        M.save(mappings)
    end
end

-- # Registry operations --------------------------------------------------------

--- Called from the launcher's `spawn_command` wrapper (port, mode and the
--- session directory are all known there). Overwrites any entry for the port.
---@param port (number)
---@param mode (string) Strategy name
---@param directory (string) Session directory (cwd at spawn time)
---@param directory_real (string|nil) Canonical spelling of `directory`
function M.register(port, mode, directory, directory_real)
    M.prune()

    local mappings = M.load()
    mappings[tostring(port)] = {
        mode = mode,
        directory = directory,
        directory_real = directory_real or paths.realpath(directory),
        ts = os.time(),
    }
    M.save(mappings)
end

--- Exact resolution for `kill_command(port, url)`.
---@param port (number)
---@return (string|nil) mode
function M.get_mode_for_port(port)
    local entry = M.load()[tostring(port)]
    return entry and entry.mode or nil
end

--- Best registry entry covering `host_path`, considering both the logical
--- `directory` and its canonical `directory_real` spelling. Exact-directory
--- matches count (the plugin calls `path_map` for cwd itself), the longest
--- prefix wins and ties are broken by the newest `ts`.
---@param host_path (string)
---@param mappings (OpencodePortMappings|nil) Defaults to the loaded file
---@return (OpencodeRegistryEntry|nil) entry
function M.find_entry(host_path, mappings)
    local best, best_len

    for _, entry in pairs(mappings or M.load()) do
        local entry_len

        for _, directory in ipairs({ entry.directory, entry.directory_real }) do
            local prefix = paths.normalize(directory)
            if prefix ~= '' and paths.is_under(host_path, prefix) then
                entry_len = math.max(entry_len or 0, #prefix)
            end
        end

        local is_better = entry_len ~= nil
            and (not best_len
                or entry_len > best_len
                or (entry_len == best_len
                    and (entry.ts or 0) > (best.ts or 0)))

        if is_better then
            best, best_len = entry, entry_len
        end
    end
    return best
end

--- Longest session-directory prefix match for `path_map(host_path)`. Matches
--- the session directory itself AND files inside it; `nil` otherwise. Ties on
--- the same directory are broken by the most recent registration (`ts`), so a
--- freshly launched session outranks a stale entry for the same directory.
---@param host_path (string)
---@return (OpencodeRegistryEntry|nil) entry
function M.get_entry_for_path(host_path)
    return M.find_entry(host_path)
end

--- Exact session-directory lookup (not a prefix match), considering both the
--- logical and canonical spellings. Used to label a path as the session
--- directory itself.
---@param directory (string|nil)
---@return (OpencodeRegistryEntry|nil) entry
function M.get_exact_entry_for_directory(directory)
    local best
    for _, entry in pairs(M.load()) do
        local is_exact = paths.same_path(directory, entry.directory)
            or paths.same_path(directory, entry.directory_real)
        if is_exact and (not best or (entry.ts or 0) > (best.ts or 0)) then
            best = entry
        end
    end
    return best
end

-- # Home-bridge catalog --------------------------------------------------------

-- Per-strategy cache for catalog info (path_map runs per path, so the file is
-- read at most once per nvim session). `false` marks a known-unavailable
-- catalog ("loaded but nil").
M._catalog_cache = {}

--- Forget all cached catalog state (used between test cases and after a
--- container bootstrap rewrites the artifact). Also clears the path module's
--- memoized `realpath` results, because a freshly mounted volume can create
--- aliases that did not exist before.
function M.reset_catalog_cache()
    M._catalog_cache = {}
    paths.reset_cache()
end

--- Host-side prefix base: paths arriving at `path_map` live under the NVIM
--- host's HOME, while the catalog's `homeDirectory` is the CONTAINER-side
--- home (which mirrors the nvim host layout under a possibly different
--- name, e.g. `/home/tangerineDream-green`). The loader therefore rebases
--- catalog keys onto the nvim HOME.
---@return (string) home
local function nvim_home()
    return paths.host_home()
end

-- Atomically validate and wrap a single catalog entry into a pair. Returns
-- nil for malformed entries (wrong types, empty strings) instead of nesting
-- further guards.
---@param nvim_home (string) Host side base for path rebasing
---@param host_target (string) Remainder under the (container) home root,
---   e.g. '/.bookmarks/shared-configs' (leading '/' kept by the caller).
---@param container (string|nil) Resolved container-side path
---@return (OpencodePathPair|nil) pair
local function make_pair(nvim_home, host_target, container)
    if type(host_target) ~= 'string' or #host_target == 0 then
        return nil
    end
    if type(container) ~= 'string' or #container == 0 then
        return nil
    end
    return {
        host = function() return nvim_home .. host_target end,
        container = container,
    }
end

-- Preferred source: pre-resolved `resolutions` (exactly what the bridge lib
-- computed, including `zSource -> source -> target` chains).
---@param catalog (OpencodeHomeBridgeCatalog|table)
---@param nvim_home (string)
---@return (OpencodePathPair[]) pairs Maybe empty
local function collect_resolutions(catalog, nvim_home)
    local pairs_table = {}
    if type(catalog.resolutions) ~= 'table' then
        return pairs_table
    end

    local home_directory = catalog.homeDirectory
    if type(home_directory) ~= 'string' or #home_directory == 0 then
        return pairs_table
    end

    local normalized_home = paths.normalize(home_directory)
    for host_key, container in pairs(catalog.resolutions) do
        -- Keys are container-home-rooted; only entries under `homeDirectory`
        -- describe volume targets (skips foreign/garbage keys).
        if paths.is_under(host_key, normalized_home) then
            -- Key remainder keeps its leading '/', so plain concatenation
            -- onto nvim_home keeps a single separator. Note nvim host paths
            -- are rooted at the nvim HOME (layouts mirror, homes may differ
            -- by name, e.g. `/home/tangerineDream-green`).
            local remainder = paths.normalize(host_key):sub(#normalized_home + 1)
            local pair = make_pair(nvim_home, remainder, container)
            if pair then
                table.insert(pairs_table, pair)
            end
        end
    end
    return pairs_table
end

-- Fallback: derive the same pairs from the variant mappings (`zSource ->
-- source -> target` chain terminators).
---@param catalog (OpencodeHomeBridgeCatalog|table)
---@param nvim_home (string)
---@return (OpencodePathPair[]) pairs Maybe empty
local function collect_variants(catalog, nvim_home)
    local pairs_table = {}
    for _, variant_mappings in pairs(catalog.variants or {}) do
        for _, mapping in ipairs(variant_mappings or {}) do
            local target = mapping.target
            local source = mapping.zSource or mapping.source
            local root = mapping.zSource and catalog.zNamespaceRoot
                or catalog.namespaceRoot

            -- Explicit guards: (`root .. '/' .. source`) must not run for
            -- non-string/empty roots (would otherwise concatenate indices).
            if type(target) == 'string' and #target > 0
                and type(source) == 'string' and type(root) == 'string'
                and #root > 0 then
                local pair = make_pair(nvim_home, '/' .. target, root .. '/' .. source)
                if pair then
                    table.insert(pairs_table, pair)
                end
            end
        end
    end
    return pairs_table
end

--- Read one artifact and build the complete catalog info (uncached; see
--- `M.get_catalog_info` for the caching wrapper). The paths module attaches
--- `realpath(host_prefix)` aliases to each pair so logical bookmark roots and
--- their canonical symlink targets resolve identically.
---@param strategy_name (string)
---@return (OpencodeCatalogInfo|nil) info
local function load_catalog_info(strategy_name)
    local path = launcher_config().get_home_bridge_catalog_path(strategy_name)

    local f = io.open(path, 'r')
    if not f then
        return nil
    end
    local content = f:read('*a')
    f:close()

    local ok, catalog = pcall(vim.json.decode, content or '')
    if not ok or type(catalog) ~= 'table' then
        return nil
    end

    local host_home = nvim_home()
    if type(host_home) ~= 'string' or #host_home == 0 then
        return nil
    end

    local pairs_table = collect_resolutions(catalog, host_home)
    if #pairs_table == 0 then
        pairs_table = collect_variants(catalog, host_home)
    end
    paths.attach_aliases(pairs_table)

    local has_home = type(catalog.homeDirectory) == 'string'
        and #catalog.homeDirectory > 0
    local has_namespace = type(catalog.namespaceRoot) == 'string'
        and #catalog.namespaceRoot > 0
    if #pairs_table == 0 and not has_home and not has_namespace then
        return nil
    end

    -- Container-side existence proof for `<home>/.bookmarks`: the catalog has
    -- at least one resolution key under it. Never host-stat container paths.
    local has_bookmarks = false
    if has_home and type(catalog.resolutions) == 'table' then
        local bookmarks_root = paths.normalize(catalog.homeDirectory)
            .. '/.bookmarks'
        for host_key in pairs(catalog.resolutions) do
            if paths.is_under(host_key, bookmarks_root) then
                has_bookmarks = true
                break
            end
        end
    end

    local info = {
        strategy_name = strategy_name,
        homeDirectory = catalog.homeDirectory,
        namespaceRoot = catalog.namespaceRoot,
        zNamespaceRoot = catalog.zNamespaceRoot,
        pairs = pairs_table,
        has_bookmarks = has_bookmarks,
    }
    info.safe_cwd = paths.safe_cwd_for(info)
    return info
end

-- Expose for testability (uncached raw loader).
M._load_catalog_info = load_catalog_info

--- Cached catalog info (pairs with symlink aliases attached, plus safe-cwd
--- metadata). Returns nil when the artifact is missing/corrupt.
---@param strategy_name (string)
---@return (OpencodeCatalogInfo|nil) info
function M.get_catalog_info(strategy_name)
    local cached = M._catalog_cache[strategy_name]
    if cached ~= nil then
        return cached == false and nil or cached
    end

    local info = load_catalog_info(strategy_name)
    M._catalog_cache[strategy_name] = info or false
    return info
end

--- Compatibility wrapper: the catalog pair table (or nil when no usable
--- mappings exist).
---@param strategy_name (string)
---@return (OpencodePathPair[]|nil) pairs_table
function M.get_catalog_mappings(strategy_name)
    local info = M.get_catalog_info(strategy_name)
    if not info or #info.pairs == 0 then
        return nil
    end
    return info.pairs
end

-- Expose the uncached pair-table loader for caching symmetry with older tests.
---@param strategy_name (string)
---@return (OpencodePathPair[]|nil) pairs_table
M._load_catalog_mappings = function(strategy_name)
    local info = load_catalog_info(strategy_name)
    if not info or #info.pairs == 0 then
        return nil
    end
    return info.pairs
end

--- Resolve a container path through a pair table. Returns nil when no
--- verified mount covers the path (unlike `paths.resolve_pairs`, which can
--- apply the session fallback).
---@param host_path (string)
---@param pairs_table (OpencodePathPair[]|nil)
---@return (string|nil) container_path
function M.resolve_container_path(host_path, pairs_table)
    local mapped, matched = paths.resolve_pairs(pairs_table, host_path)
    if not matched then
        return nil
    end
    return mapped
end

--- Resolve the strategy that owns `host_path` from the runtime-home-bridge
--- catalogs (bootstrap-accurate volume map; see ADR 0001 §4).
---
--- Each system emits its catalog from its compose file during container
--- bootstrap, so the catalog whose host-side prefix covers `host_path`
--- (longest prefix wins) is the authoritative owner of that path. This is the
--- primary strategy signal for `path_map`; strategies without a catalog
--- (`os`, `docker`) simply contribute nothing because the file is absent.
---
--- Uses the cached pair tables (`get_catalog_mappings`), so after the first
--- call this is pure string comparison.
---@param host_path (string)
---@param strategy_names (string[])
---@param preferred_name (string|nil) Strategy to prefer when several catalogs
---   cover the path with an equally long host prefix (base and green mount
---   many of the same host roots into different namespaces). Callers pass the
---   mode of the currently registered session.
---@return (string|nil) strategy_name
---@return (number|nil) matched_prefix_len
function M.get_catalog_strategy_for_path(host_path, strategy_names, preferred_name)
    local best_name, best_len
    for _, name in ipairs(strategy_names or {}) do
        local pairs_table = M.get_catalog_mappings(name)
        if pairs_table then
            for _, pair in ipairs(pairs_table) do
                for _, host_prefix in ipairs(paths.pair_hosts(pair)) do
                    if paths.is_under(host_path, host_prefix) then
                        local longer = best_len == nil or #host_prefix > best_len
                        local preferred_tie = best_len ~= nil
                            and #host_prefix == best_len
                            and name == preferred_name

                        if longer or preferred_tie then
                            best_name, best_len = name, #host_prefix
                        end
                    end
                end
            end
        end
    end
    return best_name, best_len
end

return M
