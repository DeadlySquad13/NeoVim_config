local logging = require('ds_omega.modules.opencode_launcher.logging')
local matches = require('ds_omega.modules.opencode_launcher.strategies.matches')
local paths = require('ds_omega.modules.opencode_launcher.strategies.paths')
local M = {}

M.logger = get_logger('OpencodeLanuncher__Strategies')
M.strategies = {}

--- Base-strategy safe cwd: container-home `.bookmarks` first, then the home,
--- then the namespace root, then `/tmp`/`/` (ADR 0002).
---@param catalog_info (OpencodeCatalogInfo|nil)
---@return (string) safe_cwd
local function provider_safe_cwd(catalog_info)
    return paths.safe_cwd_for(catalog_info)
end

---
---@param name (string)
---@return string, number
M.sanitize_container_name = function(name)
    return (string.gsub(name, "[^%w_.-]", ""))
end

--- 
---@return (string)
M.get_container_suffix = function()
    local cwd = vim.fn.getcwd()
    local dir_name = string.lower(vim.fn.fnamemodify(cwd, ":t"))
    local suffix = string.format('NeoVim-%s', dir_name)

    local sanitized_suffix, _ = M.sanitize_container_name(suffix)
    return sanitized_suffix
end

--- TODO: Move to invoke. Suffix should stay here but container name logic is
--- duplicated.
---@param system_name (string)
---@param container_suffix (string)
---@return (string)
M.get_container_name = function(system_name, container_suffix)
    local container_name = string.format("AiAssistance__%s__%s", system_name, container_suffix)

    local sanitized_name, _ = M.sanitize_container_name(container_name)
    return sanitized_name
end

-- llm.py sets CONTAINER_TASK_SUFFIX="Opencode-{container_suffix}", and the
-- launcher names the container "${CONTAINER_NAME}__${CONTAINER_TASK_SUFFIX}".
-- Keep in sync with `run_conv_plat_prov_opencode` in _scripts/llm.py.
M.TASK_SUFFIX_PREFIX = 'Opencode-'

M.get_task_container_name = function(system_name, container_suffix)
    return M.get_container_name(system_name, M.TASK_SUFFIX_PREFIX .. container_suffix)
end

---
---@param container_name (string)
---@param opts? ({ sudo: boolean }|nil)
---@return
M.check_container_exists = function(container_name, opts)
    local check_cmd = string.format('docker ps --filter "name=^%s$" --format "{{.Names}}"', container_name)
    if opts and opts.sudo then
        check_cmd = string.format(
            'SUDO_ASKPASS="%s/sudo-askpass.sh" sudo -A %s',
            require('ds_omega.constants.env').SHARED_SCRIPTS,
            check_cmd
        )
    end

    local handle = io.popen(check_cmd)
    local result = handle:read("*a")
    handle:close()

    local container_exists = result and string.match(result, vim.pesc(container_name))

    return container_exists, result
end

---
---@param container_name (string)
---@param opts? ({ sudo: boolean }|nil)
---@return
M.stop_container = function(container_name, opts)
    local stop_cmd = string.format('docker stop "%s" 2>/dev/null || true', container_name)
    if opts and opts.sudo then
        stop_cmd = string.format(
            'SUDO_ASKPASS="%s/sudo-askpass.sh" sudo -A %s',
            require('ds_omega.constants.env').SHARED_SCRIPTS,
            stop_cmd
        )
    end

    return os.execute(stop_cmd)
end

---
---@param container_name (string)
---@param opts? ({ sudo: boolean }|nil)
---@return
M.remove_container = function(container_name, opts)
    local remove_cmd = string.format('docker rm --force "%s" 2>/dev/null || true', container_name)
    if opts and opts.sudo then
        remove_cmd = string.format(
            'SUDO_ASKPASS="%s/sudo-askpass.sh" sudo -A %s',
            require('ds_omega.constants.env').SHARED_SCRIPTS,
            remove_cmd
        )
    end

    return os.execute(remove_cmd)
end

-- Readiness helpers for containerized launches. `opencode.util` is
-- deliberately not required here: the plugin may not be on the minimal test
-- runtimepath, so normalize the URL locally.
local function normalize_url(url)
    if url:match('^https?://') then return url end
    return 'http://' .. url
end

--- Single readiness probe. Overridable in tests.
M.probe_server = function(url)
    vim.fn.system({ 'curl', '-sf', '--max-time', '2', url })
    return vim.v.shell_error == 0
end

M.health_url = function(port, url)
    return string.format('%s:%d/global/health', normalize_url(url), port)
end

--- Block until the server answers or the budget expires. `vim.wait`
--- processes events, so notifications render and the UI stays responsive.
M.wait_for_server = function(port, url, timeout_ms)
    local cfg = require('ds_omega.modules.opencode_launcher.config')
    local uv = vim.uv or vim.loop
    local health = M.health_url(port, url)
    local deadline = uv.now() + (timeout_ms or cfg.READY_TIMEOUT_MS)
    while true do
        if M.probe_server(health) then return true end
        if uv.now() >= deadline then return false end
        vim.wait(cfg.READY_POLL_INTERVAL_MS)
    end
end

M.spawn_log_path = function(container_name)
    local cfg = require('ds_omega.modules.opencode_launcher.config')
    vim.fn.mkdir(cfg.LOG_DIR, 'p')
    return string.format('%s/%s.log', cfg.LOG_DIR, container_name)
end

---
---@param config (OpencodeOpenStrategyConfig)
---@return (OpencodeOpenStrategy) strategy
M.register_strategy = function(config)
    local strategy = require('ds_omega.modules.opencode_launcher.strategies.base').create_custom_strategy(config)

    table.insert(M.strategies, strategy)

    return strategy
end

M.OsStrategy = M.register_strategy({
    name = "os",
    path_map = require('ds_omega.modules.opencode_launcher.strategies.base').DEFAULT_PATH_MAP,
    spawn_command = function(self, port, url)
        logging.notify("Starting opencode locally")
        return os.execute(string.format("opencode serve --port %d --hostname '%s' &", port, url))
    end,
    kill_command = function(self, port)
        logging.notify(string.format("Stopping local opencode on port %d", port))
        local serve_command = "opencode serve.*--port " .. port
        -- STYLE: Log command to some file.
        return os.execute(string.format("pkill --full '%s' 2>/dev/null", serve_command))
    end
})

M.DockerStrategy = M.register_strategy({
    name = "docker",
    safe_cwd = '/app',
    path_map = function(self, host_path)
        local cwd = vim.fn.getcwd()
        return string.gsub(host_path, vim.pesc(cwd), '/app')
    end,
    spawn_command = function(self, port, url)
        local cwd = vim.fn.getcwd()
        local dir_name = string.lower(vim.fn.fnamemodify(cwd, ":t"))
        local container_name = string.format('opencode-%s', dir_name)

        logging.log(string.format("Checking if container '%s' already exists", container_name))
        local container_exists, _ = M.check_container_exists(container_name)

        if container_exists then
            logging.notify(string.format("Container %s is already running, skipping start", container_name))
            return true
        end

        vim.notify(string.format("Restarting container %s ...", container_name))
        logging.log(string.format("Stopping previous container: %s", container_name))
        M.stop_container(container_name)

        logging.log(string.format("Starting container: %s on port %d", container_name, port))
        -- Reference: https://github.com/pilinux/opencode-docker/blob/main/Dockerfile
        -- - 'node' is a user with UID matching to current user of the system.
        -- It can leverage volumes properly. There's also 'opencode' user - but
        -- it's hard to use volumes with it - it's mostly for one-shot work
        -- that doesn't need persistent storage (so we usually use 'node's
        -- files).
        -- - `/app` is for agent work. Everything is writable.
        -- - `/home/node` is for 'node' user dotfiles. Everything is writable for node user.
        --   - we mount our configs to it's home. Because UIDs match
        --   - everything works nicely. The only thing we take care of is
        --   making `.config/opencode` readonly so that agent doesn't change
        --   it's own configuration and permissions.
        -- - `/home/opencode` is for 'opencode' user dotfiles. Everything is writable for opencode user.
        -- FIX: Note that state and history is still shared between agents!
        -- WARN: We use `--user root` because we have rootless docker and all
        -- volumes are mounted with 0:0 permissions. On a system that runs
        -- Docker via root, it may pose security problems.
        local cmd = string.format([[
docker run -d --rm \
--name %s \
-p %d:4096 \
-v ~/.local/state/opencode:/root/.local/state/opencode \
-v ~/.local/share/opencode:/root/.local/share/opencode \
-v ~/.config/opencode:/root/.config/opencode:ro \
-v "%s":/app \
--user root \
ghcr.io/pilinux/opencode:latest opencode serve --port 4096 --hostname '0.0.0.0']],
            container_name,
            port,
            cwd
        )

        logging.notify("Starting opencode")
        logging.notify(string.format("Starting OpenCode container: %s on port %d", container_name, port))

        return os.execute(cmd)
    end,
    kill_command = function(self)
        local dir_name = string.lower(vim.fn.fnamemodify(vim.fn.getcwd(), ":t"))
        local container_name = string.format('opencode-%s', dir_name)
        logging.notify(string.format("Stopping OpenCode container: %s", container_name))
        return os.execute(string.format('docker stop %s 2>/dev/null', container_name))
    end
})


M.DarkGreenTangerineDreamGreenStrategy = M.register_strategy({
    name = "darkGreen-tangerineDream-green",
    -- This strategy serves paths under the current session directory
    -- (cwd is bind-mounted at `/app` inside the container).
    --
    -- FALLBACK ONLY: the launcher resolves `path_map` from the per-session
    -- registry and the bootstrap runtime-home-bridge catalog first. This broad
    -- `cwd` predicate is consulted only when neither has an answer, so it can
    -- no longer shadow a base-spawned session (which has no `/app` mount).
    matches = matches.under(function()
        return vim.fn.getcwd()
    end),
    safe_cwd = '/app',
    path_map = function(self, host_path, context)
        context = context or {}

        -- Session files: the cwd is bind-mounted at `/app`. The paths helper
        -- also checks the canonical spelling, so a symlinked cwd and its
        -- realpath map identically.
        local mapped = paths.map_mount(host_path, paths.current_session_directory(), '/app')
        if mapped then
            return mapped
        end

        -- Paths outside the session (bookmark roots, opencode state) resolve
        -- via the runtime-home-bridge catalog (doc/adr/0001-*.md, §4).
        local registry = require('ds_omega.modules.opencode_launcher.strategies.registry')
        local catalog_info = context.catalog_info
        if catalog_info == nil then
            catalog_info = registry.get_catalog_info(self.name)
        end
        if catalog_info then
            local catalog_path, matched = paths.resolve_pairs(catalog_info.pairs, host_path)
            if matched then
                return catalog_path
            end
        end

        -- No verified mount: use the ADR 0002 session/directory fallback
        -- (`/app` for this strategy) instead of an impossible host path.
        local safe_cwd = context.safe_cwd
            or paths.strategy_safe_cwd(self, catalog_info)
        return paths.with_session_fallback(host_path, {
            safe_cwd = safe_cwd,
            strategy_name = self.name,
            is_session_directory = context.is_session_directory,
        })
    end,
    spawn_command = function(self, port, url)
        local notifier = M.logger:get_notifier({ title = self.name })
        local cfg = require('ds_omega.modules.opencode_launcher.config')

        local cwd = vim.fn.getcwd()
        local container_suffix = M.get_container_suffix()
        local system_name = self.name
        local container_name = M.get_task_container_name(system_name, container_suffix)
        local log_path = M.spawn_log_path(container_name)

        -- Recreate on every launch (this fulfils the old "add a restart"
        -- TODO): the readiness wait below needs a fresh `docker compose run`,
        -- and a stale task container would otherwise block the next launch
        -- with a name conflict.
        notifier:info(string.format("Recreating container %s ...", container_name))
        notifier:debug(string.format("Removing previous container: %s", container_name))
        M.remove_container(container_name, { sudo = true })

        logging.notify(string.format("Starting OpenCode container: %s on port %d", container_name, port))
        -- INFO: Order of params is important.
        local cmd = string.format([[
invoke llm.run-conv-plat-prov-opencode \
--system-name="%s" \
--container-suffix="%s" \
--mount="%s" \
--port=%d \
> '%s' 2>&1 &
            ]],
            system_name,
            container_suffix,
            cwd,
            port,
            log_path
        )

        os.execute(cmd)

        local timeout_seconds = math.floor(cfg.READY_TIMEOUT_MS / 1000)
        notifier:info(string.format(
            "Waiting for OpenCode server on port %d (up to %ds, log: %s) ...",
            port,
            timeout_seconds,
            log_path
        ))

        local ok, ready = pcall(M.wait_for_server, port, url)
        if not ok then
            notifier:error(string.format("Readiness wait failed: %s (log: %s)", ready, log_path))
            return false
        end
        if not ready then
            notifier:error(string.format(
                "OpenCode server didn't become ready in %ds; see %s",
                timeout_seconds,
                log_path
            ))
            return false
        end

        notifier:info(string.format("OpenCode container %s is ready on port %d", container_name, port))
        return true
    end,
    kill_command = function(self)
        local container_name = M.get_task_container_name(self.name, M.get_container_suffix())

        logging.notify(string.format("Stopping OpenCode container: %s", container_name))
        return M.stop_container(container_name, { sudo = true })
    end
})

M.DarkGreenTangerineDreamStrategy = M.register_strategy({
    name = "darkGreen-tangerineDream",
    -- This strategy maps the home tree (bookmark roots are bind-mounted via
    -- the runtime-home-bridge; see docs/adr/0001-*.md). It claims most paths
    -- under HOME, including dotfiles outside any session directory.
    matches = matches.under(function()
        return require('ds_omega.constants.env').HOME
    end),
    safe_cwd = provider_safe_cwd,
    path_map = function(self, host_path, context)
        context = context or {}

        local registry = require('ds_omega.modules.opencode_launcher.strategies.registry')
        local catalog_info = context.catalog_info
        if catalog_info == nil then
            catalog_info = registry.get_catalog_info(self.name)
        end

        -- Preferred: volume-exact mapping from the runtime-home-bridge
        -- catalog artifact (doc/adr/0001-*.md, §4; loader rebases the
        -- container home onto the nvim HOST home).
        if catalog_info then
            local catalog_path, matched = paths.resolve_pairs(catalog_info.pairs, host_path)
            if matched then
                return catalog_path
            end
        end

        local safe_cwd = context.safe_cwd
            or paths.strategy_safe_cwd(self, catalog_info)

        -- Unmapped session directories / host directories go to safe_cwd
        -- instead of an impossible host path (ADR 0002).
        local fallback = paths.with_session_fallback(host_path, {
            safe_cwd = safe_cwd,
            strategy_name = self.name,
            is_session_directory = context.is_session_directory,
        })
        if fallback ~= host_path then
            return fallback
        end

        -- Static "assumed" fallback: substituting our user name because
        -- filesystem structures mostly mirror. It is deliberately applied
        -- only after the safe-cwd checks, so a session cwd never becomes a
        -- guessed container path.
        local assumed = paths.map_mount(
            host_path,
            paths.host_home(),
            '/home/tangerineDream'
        )
        if assumed then
            return assumed
        end
        return host_path
    end,
    spawn_command = function(self, port, url)
        local notifier = M.logger:get_notifier({ title = self.name })

        -- local dir_name = string.lower(vim.fn.fnamemodify(vim.fn.getcwd(), ":t"))
        -- local cwd = vim.fn.getcwd()
        local container_name = "AiAssistance__darkGreen-tangerineDream"

        notifier:debug(string.format("Checking if container '%s' already exists", container_name))
        local container_exists, _ = M.check_container_exists(container_name, { sudo = true })

        local system_name = self.name

        -- TODO: Add aditional check: server may already exist.
        -- Similar to kill but `pgrep -f`.
        -- return os.execute(string.format("invoke llm.kill-conv-plat-prov-opencode --port '%d' > /dev/null", port))
        -- INFO: pgrep filter is not 100% technically correct as
        -- may match opencode servers started in system strategy. But still
        -- valid in many cases, especially if only NeoVim is responsible for creating servers.
        -- Potentially it can be solved by also grepping by hostname. But I'm
        -- not sure about implications.

        if not container_exists then
            notifier:warning(string.format("Container '%s' doesn't exist", container_name))

            notifier:info(string.format("Starting '%s' container, may take some time...", container_name))
            -- STYLE: Log command to some file.
            os.execute(
                string.format([[invoke llm.start-conv-plat-prov-container --system-name="%s" > /dev/null]],
                    system_name)
            )
        end

        notifier:info(string.format("Container %s is running, progressing...", container_name))

        logging.notify(string.format("Starting OpenCode in container: %s on port %d", container_name, port))

        -- STYLE: Log command to some file.
        -- INFO: By design doesn't mount current directory as volume. This
        -- allows reusing single container indefinitely aka vm.
        return os.execute(string.format(
            "invoke llm.serve-conv-plat-prov-opencode --system-name='%s' --port %d >/dev/null &",
            self.name,
            port
        )
        )
    end,
    kill_command = function(self, port)
        local container_name = "AiAssistance__darkGreen-tangerineDream"

        logging.notify(string.format("Stopping OpenCode server on port %d in container: %s", port, container_name))
        -- STYLE: Log command to some file.
        return os.execute(string.format("invoke llm.kill-conv-plat-prov-opencode --port '%d' > /dev/null", port))
    end
})

return M
