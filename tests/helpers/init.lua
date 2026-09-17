-- Generic test helpers shared by ALL test categories (colocated unit tests,
-- tests/integration/*.int.lua, future tests/e2e/*.e2e.lua).
--
-- Modeled after mini.nvim's own tests/helpers.lua. Load with:
--
--   local helpers = dofile('tests/helpers/init.lua')
local Helpers = {}

-- # Child process helpers ------------------------------------------------------

--- Create a child Neovim process object with convenient wrappers. The child
--- is *created* lazily; actual process is started by `child.setup()`.
Helpers.new_child_neovim = function()
  local child = MiniTest.new_child_neovim()

  local prevent_hanging = function(method)
    if not child.is_blocked() then
      return
    end

    local msg = string.format(
      'Can not use `child.%s` because child process is blocked.',
      method
    )
    error(msg)
  end

  --- Restart the child with the repo's minimal init (from repo root cwd).
  child.setup = function()
    child.restart({ '-u', 'scripts/minimal_init.lua' })
  end

  child.set_lines = function(arr, start, finish)
    prevent_hanging('set_lines')

    if type(arr) == 'string' then
      arr = vim.split(arr, '\n')
    end

    child.api.nvim_buf_set_lines(0, start or 0, finish or -1, false, arr)
  end

  child.get_lines = function(start, finish)
    prevent_hanging('get_lines')

    return child.api.nvim_buf_get_lines(0, start or 0, finish or -1, false)
  end

  child.set_cursor = function(line, column, win_id)
    prevent_hanging('set_cursor')

    child.api.nvim_win_set_cursor(win_id or 0, { line, column })
  end

  child.get_cursor = function(win_id)
    prevent_hanging('get_cursor')

    return child.api.nvim_win_get_cursor(win_id or 0)
  end

  return child
end

-- # Module helpers -------------------------------------------------------

--- Load a production module inside the child process.
---@param module_name (string) Like 'ds_omega.modules.opencode_launcher.persistence'
Helpers.load_module = function(child, module_name)
  child.lua(string.format('require(%q)', module_name))
end

--- Inject a value into the cached module table *inside the child* (useful to
--- test "as-is" modules with hardcoded settings, like `CONFIG_FILE`).
---@param module_name (string)
---@param key (string)
---@param value any Strings are sent as Lua code chunks prefixed with `return `.
Helpers.set_module_field = function(child, module_name, key, value)
  local value_code = (type(value) == 'string' and ('return %q'):format(value))
    or ('return ' .. vim.inspect(value))
  child.lua(
    ('require(%q)[%q] = (function() %s end)()'):format(
      module_name,
      key,
      value_code
    )
  )
end

return Helpers
