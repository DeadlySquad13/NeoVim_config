# cmp

nvim-cmp autocompletion engine and its sources.

## Why this plugin

The central autocompletion system. Sources: LSP, Lua, path, snippets (LuaSnip),
buffer, emoji, otter (code cells), and mkdnflow (markdown flow). Command-line
completion enabled for `/` (buffer search) and `:` (commands + paths). Integrates
with nvim-autopairs for automatic bracket insertion after selecting completions.
DressingInput filetype gets only path completion to avoid noise.
