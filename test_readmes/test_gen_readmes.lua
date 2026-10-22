#!/usr/bin/env lua
--- test_gen_readmes.lua — smoke tests for gen_readmes.lua
---
--- Usage:  lua test_readmes/test_gen_readmes.lua

local SCRIPT = arg[0]:match('^(.-)[^/\\]*$') .. '../gen_readmes.lua'
local FIXTURE = arg[0]:match('^(.-)[^/\\]*$') .. 'fixture'

-- Helpers ----------------------------------------------------------------

local pass, fail = 0, 0

local function check(name, cond, msg)
  if cond then
    pass = pass + 1
    io.write('  PASS  ' .. name .. '\n')
  else
    fail = fail + 1
    io.write('  FAIL  ' .. name .. (msg and (' — ' .. msg) or '') .. '\n')
  end
end

local function read_file(path)
  local f = io.open(path, 'r')
  if not f then return nil end
  local c = f:read('*a')
  f:close()
  return c
end

local function write_file(path, content)
  -- ensure parent dir exists
  local dir = path:match('^(.-)[^/\\]*$')
  os.execute(string.format('mkdir -p %q', dir))
  local f = io.open(path, 'w')
  if f then f:write(content); f:close() end
end

local function file_exists(path)
  local f = io.open(path, 'r')
  if f then f:close(); return true end
  return false
end

local function rm_rf(path)
  os.execute(string.format('rm -rf %q', path))
end

local function dump_file(label, path)
  local content = read_file(path)
  if content then
    io.write('  DUMP  ' .. label .. ' (' .. #content .. ' bytes):\n')
    for line in content:gmatch('[^\n]*') do
      io.write('        | ' .. line .. '\n')
    end
  else
    io.write('  DUMP  ' .. label .. ': <file not found>\n')
  end
end

local function run_script(flags)
  local cmd = string.format('lua %q --root %q %s 2>&1', SCRIPT, FIXTURE, flags)
  local h = io.popen(cmd)
  local out = h:read('*a')
  h:close()
  return out
end

-- Setup fixture ----------------------------------------------------------

print('Setting up fixture...')
rm_rf(FIXTURE)

local ok1 = os.execute(string.format('mkdir -p %q', FIXTURE .. '/lua/ds_omega/config/LayerA/plugin_a'))
local ok2 = os.execute(string.format('mkdir -p %q', FIXTURE .. '/lua/ds_omega/config/LayerB'))
local ok3 = os.execute(string.format('mkdir -p %q', FIXTURE .. '/lua/ds_omega/meta_layers/ds_omega_specs/Full'))
io.write(string.format('  mkdir: LayerA=%s LayerB=%s Full=%s\n',
  tostring(ok1), tostring(ok2), tostring(ok3)))

write_file(FIXTURE .. '/lua/ds_omega/config/LayerA/plugin_a/init.lua', 'return {}')
write_file(FIXTURE .. '/lua/ds_omega/config/LayerA/single.lua', 'return {}')

local readme_content = [[# LayerA

This is a hand-written description that should be preserved.

It explains why this layer exists.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
]]
write_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md', readme_content)

write_file(FIXTURE .. '/lua/ds_omega/meta_layers/ds_omega_specs/Full/full.lua', [[
return {
    { import = 'LayerA' },
    { import = 'LayerB' },
}
]])

write_file(FIXTURE .. '/README.md', [[# Test Config

My personal Neovim config.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
]])

os.execute(string.format('mkdir -p %q', FIXTURE .. '/lua/ds_omega/config/keymappings'))
write_file(FIXTURE .. '/lua/ds_omega/config/keymappings/init.lua', 'return {}')
os.execute(string.format('mkdir -p %q', FIXTURE .. '/lua/ds_omega/config/utils'))
write_file(FIXTURE .. '/lua/ds_omega/config/utils/init.lua', 'return {}')

-- Debug: verify fixture was written correctly
print('\n--- Fixture verification ---')
dump_file('LayerA README', FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
dump_file('Root README', FIXTURE .. '/README.md')
dump_file('plugin_a/init.lua', FIXTURE .. '/lua/ds_omega/config/LayerA/plugin_a/init.lua')

check('LayerA README fixture written',
  file_exists(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md'))
check('LayerA fixture has hand-written text',
  read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
    and read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md'):find('hand%-written') ~= nil)
check('LayerA fixture has markers',
  read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
    and read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md'):find('AUTO%-GEN') ~= nil)

-- Run dry-run ------------------------------------------------------------

print('\n--- Dry-run ---')
local dry_output = run_script('')

-- The file should be UNCHANGED after dry-run
local layerA_dry = read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
check('LayerA README unchanged after dry-run',
  layerA_dry == readme_content,
  'content changed during dry-run!')

check('LayerA hand-written content preserved (dry-run)',
  layerA_dry and layerA_dry:find('hand%-written') ~= nil)

check('keymappings not listed as layer',
  dry_output:find('Layer: keymappings') == nil)
check('utils not listed as layer',
  dry_output:find('Layer: utils') == nil)
check('LayerA detected', dry_output:find('Layer: LayerA') ~= nil)
check('LayerB detected', dry_output:find('Layer: LayerB') ~= nil)
check('Full meta-layer detected', dry_output:find('Meta%-layer: Full') ~= nil)

-- Run write mode ---------------------------------------------------------

print('\n--- Write mode ---')
local wr_output = run_script('--write')

-- Verify files were written
local layerA_after = read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
dump_file('LayerA after write', FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')

check('LayerA README written', layerA_after ~= nil)
check('LayerA hand-written content preserved after write',
  layerA_after and layerA_after:find('hand%-written') ~= nil)
check('LayerA has auto-gen markers',
  layerA_after and layerA_after:find('AUTO%-GEN') ~= nil)
check('LayerA has plugin references',
  layerA_after and layerA_after:find('plugin_a') ~= nil)
check('LayerA single-file plugin referenced',
  layerA_after and layerA_after:find('single') ~= nil)

local layerB_after = read_file(FIXTURE .. '/lua/ds_omega/config/LayerB/README.md')
dump_file('LayerB after write', FIXTURE .. '/lua/ds_omega/config/LayerB/README.md')
check('LayerB README created by write', layerB_after ~= nil)
check('LayerB has heading', layerB_after and layerB_after:find('# LayerB') ~= nil)
check('LayerB no plugins message', layerB_after and layerB_after:find('No plugins') ~= nil)

local full_readme = read_file(FIXTURE .. '/lua/ds_omega/meta_layers/ds_omega_specs/Full/README.md')
dump_file('Full meta-layer after write', FIXTURE .. '/lua/ds_omega/meta_layers/ds_omega_specs/Full/README.md')
check('Full meta-layer README created', full_readme ~= nil)
check('Full references LayerA', full_readme and full_readme:find('LayerA') ~= nil)
check('Full references LayerB', full_readme and full_readme:find('LayerB') ~= nil)

local root_after = read_file(FIXTURE .. '/README.md')
dump_file('Root README after write', FIXTURE .. '/README.md')
check('Root README updated', root_after ~= nil)
check('Root hand-written content preserved',
  root_after and root_after:find('personal Neovim config') ~= nil)
check('Root has meta-layers section', root_after and root_after:find('## Meta layers') ~= nil)
check('Root has Full reference', root_after and root_after:find('Full') ~= nil)
check('Root has auto-gen markers', root_after and root_after:find('AUTO%-GEN') ~= nil)

-- Run again (idempotency) -----------------------------------------------

print('\n--- Idempotency (second write) ---')
local wr2_output = run_script('--write')

local layerA_2 = read_file(FIXTURE .. '/lua/ds_omega/config/LayerA/README.md')
check('Idempotent: LayerA unchanged', layerA_after == layerA_2)
check('Idempotent: reports ok', wr2_output:find('ok') ~= nil,
  'expected "ok" in second-run output')

-- Cleanup ----------------------------------------------------------------

print('\nCleaning up fixture...')
rm_rf(FIXTURE)

-- Summary ----------------------------------------------------------------

print(string.format('\n=== Results: %d passed, %d failed ===', pass, fail))
os.exit(fail > 0 and 1 or 0)
