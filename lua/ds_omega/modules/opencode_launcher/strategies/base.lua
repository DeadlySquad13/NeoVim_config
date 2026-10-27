local logging = require('ds_omega.modules.opencode_launcher.logging')
local paths = require('ds_omega.modules.opencode_launcher.strategies.paths')

local M = {}

M.DEFAULT_PATH_MAP = function(self, host_path)
    return host_path
end

M.DEFAULT_SPAWN_COMMAND = function(self, port, url)
    return true
end

M.DEFAULT_KILL_COMMAND = function(self, env_name)
    return true
end

---@class OpencodeOpenStrategyConfig
---@field name string
---@field path_map function
---@field spawn_command function
---@field kill_command function
---@field safe_cwd (string|fun(catalog_info: OpencodeCatalogInfo|nil): string|nil)|nil

---@class OpencodeOpenStrategy
---@field name string
---@field path_map function
---@field spawn_command function
---@field kill_command function
---@field safe_cwd (string|fun(catalog_info: OpencodeCatalogInfo|nil): string|nil)|nil

---
---@param config (OpencodeOpenStrategyConfig)
---@return (boolean) result Has validation passed
local function validate_config(config)
    local is_function = require('ds_omega.utils').is_function
    if not config then
        logging.notify("No strategy config provided", vim.log.levels.ERROR)
        return false
    end

    if type(config) ~= "table" then
        logging.notify("Strategy config must be a table", vim.log.levels.ERROR)
        return false
    end

    if not config.spawn_command or not is_function(config.spawn_command) then
        logging.notify("spawn_command must be a function", vim.log.levels.ERROR)
        config.spawn_command = M.DEFAULT_SPAWN_COMMAND
    end

    if not config.path_map or not is_function(config.path_map) then
        logging.notify("path_map must be a function", vim.log.levels.ERROR)
        config.path_map = M.DEFAULT_PATH_MAP
    end

    if not config.kill_command or not is_function(config.kill_command) then
        logging.notify("kill_command must be a function", vim.log.levels.ERROR)
        config.kill_command = M.DEFAULT_KILL_COMMAND
    end

    if config.name then
        logging.notify(string.format("Custom strategy using environment: %s", config.name))
    else
        logging.notify("Custom strategy without specific environment name")
    end

    return true
end

---
---@param config (OpencodeOpenStrategyConfig)
---@return (OpencodeOpenStrategy) strategy
M.create_custom_strategy = function(config)
    validate_config(config)
    local name = config.name or "custom"
    logging.log(string.format("Creating custom strategy: %s", name))

    return setmetatable({
        name = name,
        spawn_command = config.spawn_command or M.DEFAULT_SPAWN_COMMAND,
        path_map = config.path_map or M.DEFAULT_PATH_MAP,
        kill_command = config.kill_command or M.DEFAULT_KILL_COMMAND,
        -- Preserve optional extra fields (e.g. `matches` predicates and
        -- `safe_cwd` fallbacks) instead of hardcoding only the original core
        -- quartet.
        matches = config.matches,
        safe_cwd = config.safe_cwd
    }, {
        __index = function(t, k)
            if k == "path_map" then
                return t.path_map
            elseif k == "spawn_command" then
                logging.notify(string.format("Starting OpenCode strategy: %s", name))
                return t.spawn_command
            elseif k == "kill_command" then
                local name = name
                logging.notify(string.format("Stopping OpenCode strategy: %s", name))
                return t.kill_command(name)
            end
        end
    })
end

---
---@param mode string
---@return (OpencodeOpenStrategy) strategy
M.find_best_strategy = function(mode)
    logging.notify_once("Searching for best strategy...", vim.log.levels.DEBUG)
    local strategies_index = require('ds_omega.utils').IndexBy(
        'name',
        require('ds_omega.modules.opencode_launcher.strategies.config').strategies
    )

    local strategy_for_current_mode = strategies_index[mode]

    if strategy_for_current_mode then
        logging.notify_once("Found strategy", vim.log.levels.INFO)
        return strategy_for_current_mode
    end

    logging.notify_once("Haven't found strategy from list of available", vim.log.levels.WARN)
    return M.create_custom_strategy {
        name = require('ds_omega.modules.opencode_launcher.config').DEFAULT_LAUNCH_MODE,
        spawn_command = M.DEFAULT_SPAWN_COMMAND,
        path_map = M.DEFAULT_PATH_MAP,
        kill_command = M.DEFAULT_KILL_COMMAND
    }
end

M.get_strategy = function()
    local mode = require('ds_omega.modules.opencode_launcher.persistence').read_launch_config()
    logging.log(string.format("Looking for strategy corresponding to selected mode: %s", mode))

    return M.find_best_strategy(mode)
end

---
--- Resolve the strategy for an already-running server (used by
--- `kill_command(port, url)`): exact, by port, through the per-session
--- registry. Falls back to the legacy launch-mode resolution if the port has
--- no registry entry (e.g. a server started before the registry existed).
---@param port (number)
---@return (OpencodeOpenStrategy) strategy
M.get_strategy_for_port = function(port)
    local registry = require('ds_omega.modules.opencode_launcher.strategies.registry')

    local mode = registry.get_mode_for_port(port)
    logging.log(string.format("Resolving strategy for port %s: %s", port, mode or 'not registered'))

    if mode then
        return M.find_best_strategy(mode)
    end
    return M.get_strategy()
end

---
--- Resolve the strategy AND its path context for a path being mapped to a
--- server (used by `path_map(host_path)`). Layered, most-precise-first
--- (ADR 0001):
---   1. session-directory prefix match through the launcher registry (the
---      server actually spawned for this session; includes the cwd itself),
---   2. runtime-home-bridge catalog ownership (bootstrap-accurate volume map;
---      longest host prefix wins, symlink aliases included),
---   3. strategy-owned `matches` predicate (legacy heuristic fallback),
---   4. legacy launch-mode resolution.
---
--- The context carries everything `path_map` needs to honour the ADR 0002
--- "mapped or safe" contract: exact-session detection, the owning catalog
--- info and the strategy's resolved safe cwd.
---@param host_path (string)
---@return (OpencodeOpenStrategy) strategy
---@return (table) context `{ host_path, is_session_directory, catalog_info, safe_cwd }`
M.get_path_context = function(host_path)
    local registry = require('ds_omega.modules.opencode_launcher.strategies.registry')
    local strategies_config = require('ds_omega.modules.opencode_launcher.strategies.config')

    local strategy

    -- 1. Exact per-session registration: the server that was actually spawned
    --    for this session directory. This is authoritative and must come
    --    before any heuristic (a base-spawned session must not inherit the
    --    `-green` cwd->/app mapping).
    local prefix_entry = registry.get_entry_for_path(host_path)
    if prefix_entry then
        logging.log(string.format(
            "Path %s matches registered session directory %s (mode %s)",
            host_path, prefix_entry.directory, prefix_entry.mode
        ))
        strategy = M.find_best_strategy(prefix_entry.mode)
    end

    if not strategy then
        -- 2. Bootstrap catalog ownership: the catalog emitted from each
        --    system's compose file during container bootstrap is the accurate
        --    volume map.
        local strategy_names = {}
        for _, registered in ipairs(strategies_config.strategies) do
            strategy_names[#strategy_names + 1] = registered.name
        end

        -- Tie-break: base and green catalogs cover overlapping host roots
        -- (same host prefix, different container namespace). Prefer the mode
        -- of the current session (registered against the cwd); otherwise the
        -- explicitly selected launch mode.
        local preferred_name
        local current_entry = registry.get_entry_for_path(
            paths.current_session_directory()
        )
        if current_entry then
            preferred_name = current_entry.mode
        else
            preferred_name = M.get_strategy().name
        end

        local catalog_name = registry.get_catalog_strategy_for_path(
            host_path, strategy_names, preferred_name
        )
        if catalog_name then
            logging.log(string.format(
                "Path %s is covered by the '%s' runtime-home-bridge catalog",
                host_path, catalog_name
            ))
            strategy = M.find_best_strategy(catalog_name)
        end
    end

    if not strategy then
        -- 3. Legacy heuristic predicates (fallback only: no registry entry
        --    and no catalog covers the path).
        for _, registered in ipairs(strategies_config.strategies) do
            if registered.matches and registered.matches(host_path) then
                logging.log(string.format(
                    "Path %s matches strategy '%s' predicate (heuristic fallback)",
                    host_path, registered.name
                ))
                strategy = registered
                break
            end
        end
    end

    if not strategy then
        -- 4. Launch-mode fallback.
        logging.log(string.format(
            "Path %s matches nothing registered, falling back to launch mode",
            host_path
        ))
        strategy = M.get_strategy()
    end

    local catalog_info = registry.get_catalog_info(strategy.name)
    local context = {
        host_path = host_path,
        is_session_directory = paths.is_session_directory(host_path),
        catalog_info = catalog_info,
        safe_cwd = paths.strategy_safe_cwd(strategy, catalog_info),
    }
    return strategy, context
end

--- Resolve the strategy for a path being mapped to a server (used by
--- `path_map(host_path)`). Delegates to `get_path_context` so the strategy
--- and its fallback context are always resolved together.
---@param host_path (string)
---@return (OpencodeOpenStrategy) strategy
M.get_strategy_for_path = function(host_path)
    return (M.get_path_context(host_path))
end

--- 
---@return (string[]) strategies Available strategies (names)
M.get_available_strategies = function()
    return vim.tbl_map(function(strategy)
        return strategy.name
    end, require('ds_omega.modules.opencode_launcher.strategies.config').strategies)
end

return M
