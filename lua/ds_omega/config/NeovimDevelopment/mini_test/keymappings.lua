local cmd = require('ds_omega.config.keymappings._common.utils').cmd

-- Dofile path of the generic test helpers, anchored at the repo root via
-- this file's own location, so keymappings work with any cwd (e.g. when a
-- Lua file of another project is opened).
local repo_root = vim.fs.root(debug.getinfo(1, 'S').source:sub(2), { '.git' })

local run_all_tests_cmd = cmd(
  ('lua dofile(%q).run_test_files()'):format(
    repo_root .. '/tests/helpers/init.lua'
  )
)

return {
  n = {
    ['<Leader>m'] = {
      name = 'MiniTest',
      t = { run_all_tests_cmd, 'Run all test files' },
      l = {
        cmd('lua MiniTest.run_at_location()'),
        'Run test at cursor location',
      },
    },
  },
}
