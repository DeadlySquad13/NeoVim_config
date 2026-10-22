# Test runner for the mini.test-based suite. Requires the testing shell:
#   nix-shell shell/shell.nix
# (or any environment with nvim >= 0.10, make, stylua, luac and mini.nvim
# reachable either via MINI_NVIM_RTP or mini.test's own rtp path).
#
# Test categories & naming conventions (see tests/helpers/init.lua):
#   unit:        lua/**/*.test.lua (colocated with tested modules)
#   integration: tests/integration/*.int.lua
#   e2e:         tests/e2e/*.e2e.lua (planned, no files yet)

NVIM_EXEC ?= nvim

# Headless run of the given test-file finder function from tests/helpers.
define run_tests
	$(NVIM_EXEC) --headless --noplugin -u ./scripts/minimal_init.lua \
		-c "lua MiniTest.run({ collect = { find_files = function() return dofile('tests/helpers/init.lua').$(1)() end } })"
endef

all: test

# # All categories: unit + integration + e2e.
test:
	$(NVIM_EXEC) --headless --noplugin -u ./scripts/minimal_init.lua \
		-c "lua MiniTest.run()"

# # Colocated unit tests only.
test_unit:
	$(call run_tests,find_unit_test_files)

# # Integration tests only.
test_integration:
	$(call run_tests,find_integration_test_files)

# # E2E tests only (folder is planned; empty for now).
test_e2e:
	$(call run_tests,find_e2e_test_files)

# # Run a single file: `make test_file FILE=lua/ds_omega/modules/.../persistence.test.lua`
test_file:
	$(NVIM_EXEC) --headless --noplugin -u ./scripts/minimal_init.lua \
		-c "lua MiniTest.run_file('$(FILE)')"

# # Formatting check. Checks only the files owned by the testing
# infrastructure: the whole repo is NOT (yet) stylua-clean, see AGENTS.md.
TEST_LUA := scripts/ tests/ \
	lua/ds_omega/config/NeovimDevelopment/mini_test/ \
	$(wildcard lua/ds_omega/modules/*.test.lua) \
	$(wildcard lua/ds_omega/modules/*/*.test.lua) \
	$(wildcard lua/ds_omega/modules/*/*/*.test.lua) \
	$(wildcard lua/ds_omega/modules/*/*/*/*.test.lua)
# NOTE: make's wildcards don't recurse (`**` == `*`), so every supported
# nesting depth of colocated `*.test.lua` under lua/ is listed explicitly.

stylua_check:
	stylua --check $(TEST_LUA)

stylua_format:
	stylua $(TEST_LUA)

.PHONY: all test test_unit test_integration test_e2e test_file stylua_check stylua_format
