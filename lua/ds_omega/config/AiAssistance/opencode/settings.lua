return function()
    local opencode_launcher = require('ds_omega.modules.opencode_launcher.strategies')
    local strategy_registry = require('ds_omega.modules.opencode_launcher.strategies.registry')
    local strategy_paths = require('ds_omega.modules.opencode_launcher.strategies.paths')

    ---@module 'opencode'
    ---@type OpencodeConfig
    return {
        lock_session_to_directory = true,

        server = {
            url = 'localhost',
            port = 'auto',

            -- Dispatch is context-aware (see
            -- docs/adr/0001-opencode-path-mapping-and-strategy-resolution.md):
            -- servers are resolved per session instead of re-reading the
            -- global launch mode, so concurrent servers with different
            -- strategies don't hijack each other.

            ---@param port number
            ---@param url string
            ---@return any
            spawn_command = function(port, url)
                local strategy = opencode_launcher.get_strategy()
                -- Port + resolved mode + session directory are simultaneously
                -- known only here - record them for later exact resolution.
                -- Both spellings are stored: the logical cwd and its canonical
                -- realpath, so a symlinked bookmark root still matches.
                local cwd = vim.fn.getcwd()
                strategy_registry.register(
                    port,
                    strategy.name,
                    cwd,
                    strategy_paths.realpath(cwd)
                )
                -- The catalog is (re)written by the runtime-home-bridge during
                -- container bootstrap. Drop any cached (possibly negative)
                -- catalog state so the next `path_map` reads the fresh
                -- bootstrap-accurate mappings.
                strategy_registry.reset_catalog_cache()

                return strategy:spawn_command(port, url)
            end,
            ---@param port number
            ---@param url string
            ---@return any
            kill_command = function(port, url)
                local strategy = opencode_launcher.get_strategy_for_port(port)
                return strategy:kill_command(port, url)
            end,
            ---@param host_path string
            ---@return string
            path_map = function(host_path)
                local strategy, context = opencode_launcher.get_path_context(host_path)
                return strategy:path_map(host_path, context)
            end,

            auto_kill = true,
        },
    }
end
