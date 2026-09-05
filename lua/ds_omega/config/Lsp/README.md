# Lsp

Language Server Protocol configuration — server setup, UI, completion sources,
formatting, and language-specific tooling.

**Placement criteria:** Anything that configures or augments LSP behavior. This includes
the core lspconfig setup, Mason for server installation, UI enhancements (lspsaga,
glance, actions-preview), format-on-save, and language-specific LSP utilities (vtsls,
lazydev, typenix). The Lsp layer is the backbone of code intelligence in this config.

## Plugin details

### lspconfig
Core LSP configuration hub. Defines ~20 enabled servers (`lua_ls`, `pyright`,
`basedpyright`, `vtsls`, `gopls`, `nil_ls`, `cssls`, `eslint`, `biome`, `harper_ls`,
`markdown_oxide`, etc.) using NeoVim v0.11's `vim.lsp.config` mechanism. Diagnostics
styled with `●` virtual text prefix. Filetype-intersection system selectively enables
servers based on the current layer's enabled filetypes.

### mason
LSP/tool package manager. Appends to PATH (not prepends). Uses `mason.providers.client`
with `mason.providers.registry-api` as fallback. Manages automatic installation of LSP
servers and external tooling.

### mason_lspconfig
Bridges Mason and nvim-lspconfig so Mason can auto-install LSP servers declared in
lspconfig. Minimally configured — just `after = 'mason.nvim'`.

### lspsaga
Enhanced LSP UI: rounded borders, diagnostic icons, code action lightbulb (virtual text),
finder with definition/reference/link icons, outline window. Lightbulb ignored for kulala
and TypeScript filetypes (vtsls provides a ubiquitous "move to another file" action that
makes the lightbulb noisy).

### lsp_format
Format-on-save using LSP. `sync = true` (blocks until complete). Explicitly excludes
`vtsls` for TypeScript/TypeScriptReact to avoid conflicts with vtsls's own formatting.

### lsp_signature
Shows function signature help inside function arguments. Lazy-loaded on VeryLazy.
Configuration handled externally in the `on_attach` handler.

### illuminate
Highlights other occurrences of the word under cursor. Uses LSP references as primary
provider, falling back to treesitter, then regex. Under-cursor highlighting enabled.
Delay matches `updatetime`.

### glance
Floating window UI for peeking at LSP references, definitions, type definitions, and
implementations. Alternative to built-in `vim.lsp.buf` preview windows.

### copilot
GitHub Copilot (currently **disabled**). Was added for AI code completion but turned off.

### typescript
TypeScript LSP utility plugin providing extra features like import organization, rename
preview, and fix-all. Lazy-loaded only for `typescript` filetype.

### vtsls
Enhanced TypeScript language server (alternative to tsserver). `refactor_auto_rename =
true` automatically renames extracted symbols during extract refactors.

### lazydev
Enhances Lua development with Neovim-specific type annotations and autocompletion.
Library sources: luvit types (triggered by `vim.uv`) and lazy.nvim plugin spec types
(triggered by `Lazy*Spec` globals). Injects a `lazydev` completion source at priority
group 0 (before standard LuaLS completions).

### actions_preview
Preview window for LSP code actions before applying them. Default options.

### clear_action
Cleans up the LSP code action UI by removing unnecessary/low-value actions. Default
options.

### otter
LSP features inside code cells and embedded code blocks (primarily Jupyter notebooks).
Lazy-loaded on Jupyter notebook events. Enables completion, hover, diagnostics within
notebook code cells.

### schemastore
JSON schema definitions for `jsonls`. Automatically associates JSON/YAML files with their
correct schemas without manual configuration.

### workspace_diagnostics
Populates diagnostics for all files in the workspace, not just the currently open buffer.
Enables project-wide diagnostic visibility.

### typenix
Local/custom module for Nix type checking. Loads from a custom modules directory. Provides
Nix-specific type analysis beyond what `nil_ls` offers.

### ansible
Ansible-specific LSP features and filetype detection. Properly handles Ansible playbook
files and enhances `ansiblels`.

### Rename
LSP-aware file rename integration for file explorers. Two sub-modules: one for neo-tree
(listens for FILE_MOVED/FILE_RENAMED events) and one for mini.files. Prevents broken
imports and references after file renames.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
