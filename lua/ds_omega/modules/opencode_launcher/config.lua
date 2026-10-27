local M = {}

M.CONFIG_FILE = vim.fn.stdpath("data") .. "/opencode_launch_mode"

-- Launcher-owned per-session strategy registry (see
-- docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md).
M.STRATEGY_MAPPINGS_FILE = vim.fn.stdpath("data") .. "/opencode_strategy_mappings.json"

-- The plugin's own registry - used READ-ONLY (for pruning stale entries).
M.OPENCODE_PLUGIN_MAPPINGS_FILE = vim.fn.stdpath("data") .. "/opencode_port_mappings.json"

-- Grace period (seconds) before a registry entry missing from the plugin's
-- port mappings file is pruned; protects against racing with the plugin's
-- own registration which happens right after our `spawn_command`.
M.REGISTRY_TTL = 300

-- Path of the runtime-home-bridge catalog artifact emitted by the dockered
-- system and exposed to the host through a compose volume (see
-- docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md, §4).
-- Prefix rules per user spec:
--   <systemBaseName> = strategy name WITHOUT the `darkGreen-` prefix,
--   <systemName>     = full strategy name.
M.get_home_bridge_catalog_path = function(strategy_name)
    local system_base_name = strategy_name:gsub("^darkGreen%-", "")

    return string.format(
        "/zsalt/var-/%s@%s/share/runtime-home-bridge/catalog.json",
        system_base_name,
        strategy_name
    )
end

M.DEFAULT_LAUNCH_MODE = "docker"

return M

