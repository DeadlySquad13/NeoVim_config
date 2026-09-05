# Snippets

Snippet engine and snippet collections.

**Placement criteria:** The snippet engine (LuaSnip), snippet libraries (honza/vim-snippets,
friendly-snippets), and code annotation generators (neogen). Kept separate from Completion
because snippets are a distinct input mode.

## Plugin details

### luasnip
Full-featured snippet engine with history, auto-expansion, visual selection support.
Multiple sources: honza/vim-snippets (snipmate loader), friendly-snippets (VSCode loader),
LuaSnip-snippets.nvim, project-local `.code-snippets` files. Custom filetype resolution
mapping filenames (e.g. `plugins.lua` → packer snippets) and snippet inheritance across
TypeScript/JavaScript variants.

### honza_vim_snippets
Community-contributed VimSnip-format snippets. Supplementary source for LuaSnip providing
a broad library for many languages out of the box. No custom options.

### neogen
Code annotation/documentation generator using treesitter. Python-specific annotation
templates loaded from a separate settings file. `input_after_comment` for immediate cursor
placement. Lazy-loaded on commands (`:Neogen func`, `:Neogen class`) and keymappings.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
