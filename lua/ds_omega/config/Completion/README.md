# Completion

Autocompletion engine and its sources.

**Placement criteria:** The nvim-cmp setup and any completion source configuration.
The completion layer is tightly coupled with Lsp (LSP is the primary source) but kept
separate because it also integrates snippets, buffer words, paths, and spell.

## Plugin details

### cmp
Central autocompletion engine. Sources: LSP, Lua, path, snippets (LuaSnip), buffer,
emoji, otter (code cells), mkdnflow (markdown flow). Command-line completion enabled for
`/` (buffer search) and `:` (commands + paths) with autocompletion on every keystroke.
DressingInput filetype gets only path completion to avoid noise. Integrates with
nvim-autopairs for automatic bracket insertion after selecting completions.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
