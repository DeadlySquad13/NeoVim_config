#!/usr/bin/env lua
--- gen_readmes.lua — scan the ds_omega config tree and (re)generate README.md
--- files that cross-reference inner READMEs at every level.
---
--- Usage:
---   lua gen_readmes.lua                        # dry-run, defaults to current dir
---   lua gen_readmes.lua --root /path/to/repo   # dry-run, explicit root
---   lua gen_readmes.lua --write                # write files (current dir)
---   lua gen_readmes.lua --root /path --write   # write files (explicit root)
---
--- No external dependencies (no lfs). Uses `io.popen` for directory listing.
--- Requires a POSIX shell (ls, sort).

-- ---------------------------------------------------------------------------
-- Config — adjust if the repo layout changes
-- ---------------------------------------------------------------------------

local WRITE_MODE = false
local REPO_ROOT  = nil

-- Parse arguments
local i = 1
while i <= #arg do
  if arg[i] == '--write' then
    WRITE_MODE = true
  elseif arg[i] == '--root' then
    i = i + 1
    REPO_ROOT = arg[i]
  end
  i = i + 1
end

-- Fallback: directory containing this script, then cwd
if not REPO_ROOT then
  REPO_ROOT = arg[0]:match('^(.-)[^/\\]*$')
end
if not REPO_ROOT or REPO_ROOT == '' then REPO_ROOT = '.' end
REPO_ROOT = REPO_ROOT:gsub('/$', '')

local CONFIG_DIR = REPO_ROOT .. '/lua/ds_omega/config'
local META_DIR   = REPO_ROOT .. '/lua/ds_omega/meta_layers/ds_omega_specs'

-- Directories inside config/ that are NOT layers (utilities / infra).
local LAYER_EXCLUDE = { utils = true, keymappings = true }

-- ---------------------------------------------------------------------------
-- Filesystem helpers
-- ---------------------------------------------------------------------------

--- Return a sorted list of immediate child names in `dir`.
local function list_children(dir)
  local kids = {}
  local handle = io.popen(string.format('ls -1 %q 2>/dev/null', dir))
  if not handle then return kids end
  for line in handle:lines() do
    kids[#kids + 1] = line
  end
  handle:close()
  table.sort(kids)
  return kids
end

--- Path of `child` relative to `base` using POSIX forward slashes.
local function rel(base, child)
  local b = base:gsub('/$', '')
  local c = child
  if c:sub(1, #b) == b then
    c = c:sub(#b + 1)
  end
  c = c:gsub('^/+', '')
  if c == '' then c = '.' end
  return c
end

--- Read whole file or nil.
local function read_file(path)
  local f = io.open(path, 'r')
  if not f then return nil end
  local content = f:read('*a')
  f:close()
  return content
end

--- Write content to file (only when WRITE_MODE is on).
local function write_file(path, content)
  if not WRITE_MODE then return end
  local f = io.open(path, 'w')
  if not f then
    io.stderr:write('WARN: could not write ' .. path .. '\n')
    return
  end
  f:write(content)
  f:close()
end

--- Return true if path exists and is a file.
local function is_file(path)
  local f = io.open(path, 'r')
  if f then f:close(); return true end
  return false
end

--- Return true if path exists and is a directory.
local function is_dir(path)
  local handle = io.popen(string.format('test -d %q && echo yes', path))
  if not handle then return false end
  local result = handle:read('*a')
  handle:close()
  return result:match('yes') ~= nil
end

-- ---------------------------------------------------------------------------
-- Detect a "plugin entry" inside a layer directory.
-- A plugin entry is either:
--   - a subdirectory containing init.lua  (plugin subfolder)
--   - a single *.lua file at the layer root (single-file plugin)
--- Returns { name, path, kind }[]
local function detect_plugins(layer_dir)
  local entries = {}
  for _, name in ipairs(list_children(layer_dir)) do
    local child = layer_dir .. '/' .. name
    if is_dir(child) and is_file(child .. '/init.lua') then
      entries[#entries + 1] = { name = name, path = child, kind = 'folder' }
    elseif is_file(child) and name:match('%.lua$') and name ~= 'init.lua' then
      entries[#entries + 1] = { name = name:gsub('%.lua$', ''), path = child, kind = 'file' }
    end
  end
  return entries
end

-- ---------------------------------------------------------------------------
-- README generation helpers
-- ---------------------------------------------------------------------------

local MARKER_START = '<!-- ## AUTO-GEN START -->'
local MARKER_END   = '<!-- ## AUTO-GEN END -->'

--- Given existing README content and a body string, return updated content.
--- Everything before the marker is kept; the marked section is replaced.
--- The body should NOT include the markers — they are added by this function.
local function splice_generated_section(existing, body)
  if not existing then
    return MARKER_START .. '\n' .. body .. MARKER_END .. '\n'
  end

  -- Use string.find with plain=true to avoid Lua pattern interpretation of
  -- special characters (like `-` in "AUTO-GEN") in the marker strings.
  local pos = existing:find(MARKER_START, 1, true)
  if pos then
    local before = existing:sub(1, pos - 1)
    return before .. MARKER_START .. '\n' .. body .. MARKER_END .. '\n'
  end

  -- No marker yet — append at the end.
  local trimmed = existing:gsub('%s*$', '')
  return trimmed .. '\n\n' .. MARKER_START .. '\n' .. body .. MARKER_END .. '\n'
end

-- ---------------------------------------------------------------------------
-- Build the tree structure in memory
-- ---------------------------------------------------------------------------

--- layer_name -> { plugins = { { name, rel_path, has_readme }, ... } }
local layers = {}

for _, layer_name in ipairs(list_children(CONFIG_DIR)) do
  local layer_dir = CONFIG_DIR .. '/' .. layer_name
  if is_dir(layer_dir) and not LAYER_EXCLUDE[layer_name] then
    local plugins = detect_plugins(layer_dir)
    for _, p in ipairs(plugins) do
      local readme_path
      if p.kind == 'folder' then
        readme_path = p.path .. '/README.md'
      end
      p.has_readme = is_file(readme_path or '')
      p.readme_rel = './' .. p.name .. (p.kind == 'folder' and '/README.md' or '.lua')
    end
    layers[layer_name] = { plugins = plugins }
  end
end

--- meta_layer_name -> { layer_imports = { 'LayerA' = {full_path, ...}, ... }, direct_plugins = { ... } }
local meta_layers = {}

for _, ml_name in ipairs(list_children(META_DIR)) do
  local ml_dir = META_DIR .. '/' .. ml_name
  if is_dir(ml_dir) then
    -- The actual spec file is either full.lua or <name>.lua
    local spec_file
    for _, fn in ipairs(list_children(ml_dir)) do
      if fn:match('%.lua$') then
        spec_file = ml_dir .. '/' .. fn
        break
      end
    end
    local imports = {}
    local direct_plugins = {}
    if spec_file then
      local src = read_file(spec_file) or ''
      -- Parse { import = 'X' } or { import = 'X.y' }
      for import_path in src:gmatch("%{ import = ['\"]([^'\"]+)['\"] %}") do
        local layer_ref = import_path:match('^([^.]+)')
        if layer_ref then
          imports[layer_ref] = imports[layer_ref] or {}
          imports[layer_ref][#imports[layer_ref] + 1] = import_path
        end
      end
      -- Detect direct plugin specs (string-based, not via import)
      for gh in src:gmatch("'([a-zA-Z0-9_%-]+/[a-zA-Z0-9_%-]+)%.nvim'") do
        direct_plugins[#direct_plugins + 1] = gh .. '.nvim'
      end
      for gh in src:gmatch('"([a-zA-Z0-9_%-]+/[a-zA-Z0-9_%-]+)%.nvim"') do
        direct_plugins[#direct_plugins + 1] = gh .. '.nvim'
      end
    end

    meta_layers[ml_name] = { imports = imports, direct_plugins = direct_plugins }
  end
end

-- ---------------------------------------------------------------------------
-- Generate README bodies
-- ---------------------------------------------------------------------------

--- Build layer README auto-gen body (content between markers, no heading).
local function layer_readme(layer_name, layer_data)
  local plugins = layer_data.plugins
  local lines = {}

  lines[#lines + 1] = '## Plugins'
  lines[#lines + 1] = ''

  if #plugins == 0 then
    lines[#lines + 1] = '_No plugins in this layer._'
  else
    for _, p in ipairs(plugins) do
      local ref = p.readme_rel
      local note = ''
      if p.kind == 'file' then
        note = ' _(single-file plugin)_'
      end
      lines[#lines + 1] = string.format('- **[%s](%s)**%s', p.name, ref, note)
    end
  end

  lines[#lines + 1] = ''

  return table.concat(lines, '\n')
end

--- Build meta-layer README auto-gen body (content between markers, no heading).
local function meta_readme(ml_name, ml_data)
  local lines = {}

  -- Layers referenced by import
  if next(ml_data.imports) then
    lines[#lines + 1] = '## Layers'
    lines[#lines + 1] = ''
    for layer_ref, paths in pairs(ml_data.imports) do
      table.sort(paths)
      local layer_path = '../../../config/' .. layer_ref .. '/README.md'
      local detail = ''
      local specifics = {}
      for _, p in ipairs(paths) do
        if p:find('.', 1, true) then
          specifics[#specifics + 1] = p
        end
      end
      if #specifics > 0 then
        detail = ' _(partial: ' .. table.concat(specifics, ', ') .. ')_'
      end
      lines[#lines + 1] = string.format('- **[%s](%s)**%s', layer_ref, layer_path, detail)
    end
    lines[#lines + 1] = ''
  end

  -- Direct plugins
  if #ml_data.direct_plugins > 0 then
    lines[#lines + 1] = '## Direct plugins'
    lines[#lines + 1] = ''
    for _, pname in ipairs(ml_data.direct_plugins) do
      lines[#lines + 1] = string.format('- `%s`', pname)
    end
    lines[#lines + 1] = ''
  end

  return table.concat(lines, '\n')
end

--- Build root README auto-gen body (content between markers, no heading).
local function root_readme()
  local lines = {}
  lines[#lines + 1] = '## Meta layers'
  lines[#lines + 1] = ''

  local ml_names = {}
  for name in pairs(meta_layers) do ml_names[#ml_names + 1] = name end
  table.sort(ml_names)

  for _, name in ipairs(ml_names) do
    local ref = 'lua/ds_omega/meta_layers/ds_omega_specs/' .. name .. '/README.md'
    lines[#lines + 1] = string.format('- **[%s](%s)**', name, ref)
  end

  lines[#lines + 1] = ''
  return table.concat(lines, '\n')
end

-- ---------------------------------------------------------------------------
-- Write / dry-run
-- ---------------------------------------------------------------------------

local function ensure_trailing_newline(s)
  if s:sub(-1) ~= '\n' then return s .. '\n' end
  return s
end

local written = 0
local new_count = 0
local changed_count = 0

--- Write a unified diff to stdout. Uses temp files + `diff -u`.
local function show_diff(path, old_content, new_content)
  local relpath = rel(REPO_ROOT, path)
  local label_a = old_content and relpath .. ' (current)' or '/dev/null'
  local label_b = relpath .. ' (new)'

  local tmp_old = os.tmpname()
  local tmp_new = os.tmpname()

  local f_old = io.open(tmp_old, 'w')
  local f_new = io.open(tmp_new, 'w')
  if not f_old or not f_new then return end
  f_old:write(old_content or '')
  f_new:write(new_content or '')
  f_old:close()
  f_new:close()

  local handle = io.popen(string.format('diff -u %q %q --label %q --label %q 2>&1',
    tmp_old, tmp_new, label_a, label_b))
  if handle then
    local output = handle:read('*a')
    handle:close()
    if #output > 0 then
      io.write(output)
      if output:sub(-1) ~= '\n' then io.write('\n') end
    else
      io.write('  (binary-identical content)\n')
    end
  end

  os.remove(tmp_old)
  os.remove(tmp_new)
end

local function process_file(path, new_content)
  new_content = ensure_trailing_newline(new_content)
  local existing = read_file(path)
  if existing == new_content then
    io.write('  ok    ' .. rel(REPO_ROOT, path) .. '\n')
    return
  end
  if WRITE_MODE then
    write_file(path, new_content)
    io.write('  wrote ' .. rel(REPO_ROOT, path) .. '\n')
  else
    io.write('--- ' .. rel(REPO_ROOT, path) .. '\n')
    io.write('+++ ' .. rel(REPO_ROOT, path) .. '\n')
    show_diff(path, existing, new_content)
  end
  written = written + 1
  if existing then
    changed_count = changed_count + 1
  else
    new_count = new_count + 1
  end
end

io.write('Scanning layers in ' .. rel(REPO_ROOT, CONFIG_DIR) .. ' ...\n')
local layer_names = {}
for name in pairs(layers) do layer_names[#layer_names + 1] = name end
table.sort(layer_names)

for _, name in ipairs(layer_names) do
  io.write('\nLayer: ' .. name .. ' (' .. #layers[name].plugins .. ' plugins)\n')
  local path = CONFIG_DIR .. '/' .. name .. '/README.md'
  local existing = read_file(path)
  local body = layer_readme(name, layers[name])
  if not existing then
    body = '# ' .. name .. '\n\n' .. body
  end
  local new_content = splice_generated_section(existing, body)
  process_file(path, new_content)
end

io.write('\nScanning meta-layers in ' .. rel(REPO_ROOT, META_DIR) .. ' ...\n')
local ml_names = {}
for name in pairs(meta_layers) do ml_names[#ml_names + 1] = name end
table.sort(ml_names)

for _, name in ipairs(ml_names) do
  local ml = meta_layers[name]
  local count = 0
  for _ in pairs(ml.imports) do count = count + 1 end
  io.write('\nMeta-layer: ' .. name .. ' (' .. count .. ' layer imports, ' .. #ml.direct_plugins .. ' direct plugins)\n')
  local path = META_DIR .. '/' .. name .. '/README.md'
  local existing = read_file(path)
  local body = meta_readme(name, ml)
  if not existing then
    body = '# ' .. name .. '\n\n'
      .. '> Meta layer: pulls in other layers and/or direct plugin specs.\n\n'
      .. body
  end
  local new_content = splice_generated_section(existing, body)
  process_file(path, new_content)
end

io.write('\nRoot README\n')
local root_path = REPO_ROOT .. '/README.md'
local root_existing = read_file(root_path)
local root_body = root_readme()
if not root_existing then
  root_body = '# NeoVim Configuration\n\n' .. root_body
end
local root_content = splice_generated_section(root_existing, root_body)
process_file(root_path, root_content)

io.write(string.format('\nDone. %d file(s) %s', written,
  WRITE_MODE and 'written' or 'need updating'))
if not WRITE_MODE and written > 0 then
  io.write(string.format(' (%d new, %d changed)', new_count, changed_count))
end
io.write('.\n')
if not WRITE_MODE then
  io.write('Run with --write to apply changes.\n')
end
