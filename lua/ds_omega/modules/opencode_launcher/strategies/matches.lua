-- "Batteries-included" predicate/mapper helpers for opencode strategies.
--
-- ADR 0001 keeps the actual path ownership decisions inside strategy
-- definitions (functions, composable), while this module supplies the common
-- building blocks so strategies don't re-implement them:
--
--   matches = require('ds_omega.modules.opencode_launcher.strategies.matches')
--
--   -- Predicate combinators (`matches` field on a strategy):
--   matches = matches_mod.any(
--     matches_mod.under(function() return HOME end),
--     matches_mod.not_under(matches_mod.under(function() return other_root end))
--   )
--
-- Predicates must stay CHEAP: they run on every `path_map` call, so plain
-- string comparisons only (no io, no spawning processes).
local paths = require('ds_omega.modules.opencode_launcher.strategies.paths')

local M = {}

---@alias OpencodePathPredicate fun(host_path: string): boolean
---@alias OpencodePathMapper fun(host_path: string): string
---@alias OpencodeHostPrefix fun(): string -- lazy, may depend on session state

-- (#classes `OpencodePathPair` is declared in `strategies/registry.lua`.)

-- # Predicates ----------------------------------------------------------------

--- Path-under-root predicate. `prefix_fn` is evaluated lazily on every call
--- (it may depend on session state like `vim.fn.getcwd()`).
---@param prefix_fn (OpencodeHostPrefix)
---@return (OpencodePathPredicate)
M.under = function(prefix_fn)
    return function(host_path)
        return paths.is_under(host_path, prefix_fn())
    end
end

--- Negation combinator.
---@param predicate (OpencodePathPredicate)
---@return (OpencodePathPredicate)
M.not_under = function(predicate)
    return function(host_path)
        return not predicate(host_path)
    end
end

--- Matching any of the given predicates wins.
---@vararg OpencodePathPredicate
---@return (OpencodePathPredicate)
M.any = function(...)
    local predicates = { ... }
    return function(host_path)
        for _, predicate in ipairs(predicates) do
            if predicate(host_path) then
                return true
            end
        end
        return false
    end
end

-- # Mappers -------------------------------------------------------------------

--- Build a `path_map` function from an ordered `{ host, container }` pair
--- table with longest-prefix-wins substitution (pairs later in the list win
--- over earlier ones only by being longer). Paths that don't start with any
--- host prefix are returned unchanged (the server will see the host path).
---
--- Example:
---   path_map = mapper.from_pairs({
---     { host = function() return vim.fn.getcwd() end, container = '/app' },
---   })
---@param pairs_table (OpencodePathPair[])
---@return (OpencodePathMapper)
M.from_pairs = function(pairs_table, opts)
    return function(host_path)
        return (paths.resolve_pairs(pairs_table, host_path, opts))
    end
end

--- Compose a `path_map` from the runtime-home-bridge catalog artifact of a
--- strategy (see ADR 0001 §4). Returns nil when the catalog is unavailable
--- (callers keep their static `path_map` fallback in that case).
---@param strategy_name (string)
---@return (OpencodePathMapper|nil)
M.from_home_bridge_catalog = function(strategy_name, opts)
    local registry = require('ds_omega.modules.opencode_launcher.strategies.registry')

    local pairs_table = registry.get_catalog_mappings(strategy_name)
    if not pairs_table then
        return nil
    end
    return M.from_pairs(pairs_table, opts)
end

return M
