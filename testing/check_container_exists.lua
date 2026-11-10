local M = {}

---
---@param container_name (string)
---@param opts? ({ sudo: boolean }|nil)
---@return
M.check_container_exists = function(container_name, opts)
    P("check")
    local check_cmd = string.format('docker ps --filter "name=^%s$" --format "{{.Names}}"', container_name)
    if opts and opts.sudo then
        check_cmd = string.format(
            'SUDO_ASKPASS="%s/sudo-askpass.sh" sudo -A %s',
            require('ds_omega.constants.env').SHARED_SCRIPTS,
            check_cmd
        )
    end
    P(check_cmd)

    local handle = io.popen(check_cmd)
    P(handle)
    local result = handle:read("*a")
    P('result')
    P(result)
    handle:close()

    local container_exists = result and string.match(result, vim.pesc(container_name))

    P('container_exists')
    print(container_exists)
    P(result)
    return container_exists, result
end

M.check_container_exists("ChronoIndex__Solr", { sudo = true })
