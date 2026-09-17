local M = {}

-- Test file naming conventions (one suffix per category):
-- - unit:        colocated `*.test.lua` next to tested modules under 'lua/'
-- - integration: 'tests/integration/*.int.lua'
-- - e2e:         'tests/e2e/*.e2e.lua' (planned, populate later)
--
-- All suffixes are dotted, so no test file can ever be `require`d as a Lua
-- module or shadow production code.

---@return table<string> paths
M.find_unit_test_files = function()
  -- NOTE: `vim.fn.globpath` (not `vim.fs.find`, which stops at the first
  -- match): we need ALL colocated test files.
  return vim.fn.globpath('lua', '**/*.test.lua', true, true)
end

---@return table<string> paths
M.find_integration_test_files = function()
  return vim.fn.globpath('tests/integration', '*.int.lua', true, true)
end

---@return table<string> paths
M.find_e2e_test_files = function()
  return vim.fn.globpath('tests/e2e', '*.e2e.lua', true, true)
end

--- All test files: union of the three categories.
---@return table<string> paths
M.find_test_files = function()
  local paths = M.find_unit_test_files()

  vim.list_extend(paths, M.find_integration_test_files())
  vim.list_extend(paths, M.find_e2e_test_files())

  return paths
end

--- Run a set of test files with mini.test. Defaults to all of them.
---@param paths (table<string>|nil)
M.run_test_files = function(paths)
  paths = paths or M.find_test_files()

  require('mini.test').run({
    collect = {
      find_files = function()
        return paths
      end,
    },
  })
end

return M
