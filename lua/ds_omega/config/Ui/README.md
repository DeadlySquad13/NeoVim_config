# Ui

Visual enhancements — notification replacement, fold rendering, winbar labels,
concealing, dashboard, and rendering.

**Placement criteria:** Plugins that change the *visual presentation* of the editor
without altering editing behavior. Includes noice (message UI), ufo (folding),
which-key (keybinding hints), render-markdown, and dashboard.

## Plugin details

### conceal
Selectively hides/replaces keywords in code. For Lua: keeps `local` and `return`
visible, highlights `for` with `@keyword` group, replaces `then` with `{` and `end` with
`}`. Reduces visual clutter by replacing verbose block delimiters with compact symbols.

### dashboard
Start screen (doom theme) with ASCII art header and Russian-language motivational footer.
Shortcuts for: editing config, bookmarks, projects, recently opened files, finding files,
live grep, sessions, GitLab MR review. Disabled when running inside Firenvim.

### dressing
Replaces `vim.ui.input` and `vim.ui.select` with improved UIs. Input: floating window
with rounded borders, semi-transparent background. Select: priority chain (telescope >
fzf_lua > fzf > builtin > nui). Special handler for "Ring history" prompts (yanky).

### fidget
LSP progress messages as small in-line fidgets rather than large notification popups.
Default options. Non-intrusive progress feedback.

### foldsign
Displays fold indicators in the sign column. Conditionally disabled when ufo is loaded
(ufo overrides the fold column). Lazy-loaded on CursorHold. Fallback for when ufo is not
active.

### headlines
Decorative highlights for markdown-like files. Dockerfile: highlights `FROM`/`WORKDIR` as
fat headlines. YAML: highlights `# ---` comment lines as dashes. Markdown headline
highlighting disabled (deferred to render-markdown).

### noice
Replaces NeoVim's message, cmdline, and popupmenu UI. Overrides LSP markdown rendering
to use treesitter (benefiting cmp documentation). Presets: bottom search bar, combined
command palette, long messages in split, notifications for errors/warnings. Disabled
inside Firenvim.

### render-markdown
Renders Markdown with rich visual decorations in the buffer. Custom star icons (`✪`
through `✭`) for headings, `●`/`○`/`◆`/`◇` for bullets, code block rendering.
Links categorized by domain with custom icons (zotero, GitHub, GitLab, YouTube, etc.).
Near-WYSIWYG Markdown editing experience.

### ufo
Modern fold rendering with peek capability. Custom fold indicators using Unicode arrows,
peek previews via `<C-j>`, remapped `zR`/`zM`. Custom virtual text handler for styled
fold text. Fold level defaults to 99 (all open). **Complementary to foldsign:** ufo is
the primary folding UI; foldsign is a fallback.

### which_key
Popup keybinding discoverability. Loaded eagerly with highest priority (10000). Shows
marks, registers, spelling suggestions. Presets for motions, text objects, z-prefix,
g-prefix. On startup, loads all keymappings from the centralized keymappings module.
**The discoverability layer** for the extensive custom keybinding system.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
