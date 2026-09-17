---@type LazySpec
return {
  'echasnovski/mini.nvim',
  version = false, -- Track 'main': test infrastructure should stay current.
  lazy = true,

  keys = {
    -- `config` below runs on the first load, so `MiniTest` is already set up
    -- when this mapping fires.
    {
      '<Leader>mt',
      '<Cmd>lua require("ds_omega.testing").run_test_files()<Cr>',
      desc = 'Run all test files (mini.test)',
    },
    {
      '<Leader>mT',
      '<Cmd>lua MiniTest.run_at_location()<Cr>',
      desc = 'Run test at cursor location (mini.test)',
    },
  },

  config = function()
    require('mini.test').setup({
      collect = { find_files = require('ds_omega.testing').find_test_files },
    })
  end,
}
