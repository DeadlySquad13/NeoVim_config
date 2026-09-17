local M = {}

M.keymappings =
  require('ds_omega.config.NeovimDevelopment.mini_test.keymappings')

-- Anchor the repo root by this file's own location (valid in any repository
-- the spec is loaded from) to find the test helpers.
M.repo_root = vim.fs.root(debug.getinfo(1, 'S').source:sub(2), { '.git' })

return {
  'echasnovski/mini.test', -- Standalone single-module repo, like other mini.* specs.
  version = false, -- Track 'main': test infrastructure should stay current.

  -- Test infrastructure only makes sense for Lua buffers; don't activate in
  -- any other filetype (and thus in any other repository the user opens).
  ft = 'lua',

  -- Lazy keys trigger the load; `ft` on each entry additionally keeps the
  -- keys themselves out of buffers of other filetypes.
  keys = vim.tbl_map(function(key)
    key.ft = 'lua'

    return key
  end, to_lazy_keys(M.keymappings)),

  config = function()
    local prequire = require('ds_omega.utils').prequire

    local mini_test_is_available, mini_test = prequire('mini.test')

    if not mini_test_is_available or not mini_test then
      return
    end

    local test_helpers = dofile(M.repo_root .. '/tests/helpers/init.lua')

    mini_test.setup({
      collect = { find_files = test_helpers.find_test_files },
    })

    require('ds_omega.ds_omega_utils').apply_plugin_keymappings(M.keymappings)
  end,
}
