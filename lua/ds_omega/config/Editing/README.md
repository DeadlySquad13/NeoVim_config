# Editing

Text manipulation and editing enhancements. This layer contains plugins that change how
you interact with text — surround, coerce, complete, yank, indent, split/join, and more.

**Placement criteria:** Plugins go here when they alter the *editing* behavior of the
buffer (not navigation, not LSP, not visual UI). If a plugin changes what happens when you
type, delete, paste, or restructure code, it belongs here.

## Plugin details

### abolish
Case coercion (`cr` family: `cr-` for snake_case, `crc` for camelCase, etc.) and
`:Subvert` for intelligent case-preserving substitution. The default `cr` prefix is
remapped to a custom key (`K.coerce`). **Not used** for abbreviation expansion — the
config has its own `abbreviations.vim` for that. See also `text-case` below for the
Telescope/LSP overlap.

### auto_save
Saves on `BufLeave`/`FocusLost` (immediate) and `InsertLeave`/`TextChanged`
(deferred/debounced). Extensive filetype exclusion for special buffers (file trees,
terminals, floating windows). Notifications on save/enable/disable. Toggle via
`<Leader>ts`.

### autopairs
Auto-closes brackets, quotes, and parentheses. Custom rules: auto-inserts spaces inside
parentheses/brackets (`(` → `( )`), smart comma/semicolon passthrough. Disabled in
TelescopePrompt, macros, and visual block insert. `fast_wrap` on `<M-a>`.

### comments
Commenting with treesitter-awareness via `nvim-ts-context-commentstring`. Only applies
to `typescriptreact` filetype (not all filetypes). Custom keymaps: `<leader>c` operator,
`<leader>cc` toggle. Implements a **semantic comment-depth cycling system** (`-- #` →
`-- *` → `-- -`) — entirely custom logic layered on top of Comment.nvim.

### cutlass
Separates `d` (delete to black hole) from cut. Cut is mapped to `n` (not default `x`),
so `d` never yanks and `n` is the true cut-to-register. Surround-related `n` combinations
(`ns`, `nS`, `vs`, `vS`) are excluded to avoid conflicts with nvim-surround.

### dial
Enhanced `Ctrl-A`/`Ctrl-X` for booleans, dates (`YYYY/MM/DD`, `YYYY.MM.DD`), hex, and
markdown headers. **Nix-specific:** filetype group toggles `enabled`/`disabled` — this is
the primary reason it's included over built-in increment.

### guess-indent
Auto-detects indentation (tabs vs spaces, width) on file open. Respects `.editorconfig`.
Excludes netrw, tutor, help, nofile, terminal, prompt buffers.

### mini-ai
Treesitter-powered text objects via `a`/`i`. Defines **extensive custom objects** not in
defaults: `m` (function), `M` (class), `o` (loop), `/` (comment), `p` (parameter), `P`
(type), `f` (expression/assignment), `b` (angle brackets `<>`), `d` (conditional), `k`/`v`
(assignment LHS/RHS), `<`/`>` (property LHS/RHS), `:` (property+attribute), `c` (function
call). Complements nvim-treesitter textobjects by providing the `a`/`i` operator layer.

### multicursor
Multi-cursor editing on `1.0` branch. Custom highlight groups match Vim theme. Layer-based
keymapping system with shared constants. Complements vim-visual-multi — both kept for
different multi-cursor workflows.

### multicursors
Alternative multi-cursor implementation (different author from multicursor above). Custom
keymappings from a separate module. The user keeps both plugins for complementary
multi-cursor workflows — different plugins handle edge cases better.

### nvim_ts_autotag
Auto-closes and renames HTML/JSX tags via treesitter. `enable_close_on_slash` is
**disabled** (trailing `</` auto-complete is intrusive). Loaded on custom lazy-file events.

### recorder
Macro recording UI. Mappings centered on `j`: `j` record/stop, `J` play, `<C-j>` switch
slots, `mj` edit, `fj` yank, `lj` delete all. `<Leader>db` for debug breakpoint.
Replaces the bare `q`/`@` workflow with visual slot management.

### substitute
Operator-style text substitution (`s` + motion). Custom keymappings: `s`/`ss`/`S` for
substitute operator/line/eol; `<Leader>s`/`ss`/`S` for system clipboard substitute;
`<Leader>r`/`rr`/`R` for substitute range with abolish prefix. Preferred over `:s` for
interactive replacements because it works as a proper text object operator.

### surround
Custom keymaps: `t`/`tt`/`T` for surround operations (replacing default `ys`/`ds`/`cs`).
`lt` for delete, `mt`/`mT` for change. Custom `"c"` surround for markdown triple-backtick
code blocks with language prompt (markdown-dialect filetypes only). Aliases: `q` aggregates
quote types, `t` aggregates all bracket/quote types, `m` remapped to `"f"` (function
surround) to avoid conflict with mini-ai's `m` textobject.

### tabout
`<Tab>` jumps out of bracket/quote pairs; `<S-Tab>` jumps backwards. Falls back to
normal Tab when not inside a pair. Completion-aware.

### text-case
Telescope-based interactive case conversion + LSP-aware renaming. Default keymappings
**disabled** — relies on abolish for simple coercion. Fills the gap for: (1) interactive
Telescope UI for browsing case options, (2) LSP rename integration. Only a subset of
regular methods enabled; LSP methods available via `<Leader>` prefix for full case set.

### treesitter
Core syntax/highlight infrastructure. Pinned to a specific commit for stability. Enables
highlighting (disabled for CSS and very large files), incremental selection, rainbow
brackets. Uses gcc/clang/zig as parser compilers. Powers text objects, indentation, and
context display used by other layers.

### treesj
Treesitter-aware split/join. `use_default_keymaps = false` — custom `<Leader>fj` (join)
and `<Leader>fs` (split) under the format group.

### undo
Telescope-based undo tree browser. Uses delta (via PowerShell) for side-by-side diff
display. Custom entry format. `<C-y>` yanks additions, `<Cr>` restores. Vertical layout
with 80% preview height.

### visual_multi
Classic vim-visual-multi (Vimscript-based). `VM_set_statusline = 0` to prevent
statusline clobbering, `VM_silent_exit = 1`. Custom keymappings from separate module.
Kept alongside multicursor.nvim for complementary workflows.

### yank_assassin
Prevents cursor jump on yank. `auto_normal = true`, `auto_visual = true`. Transparent —
eliminates the disorienting default Vim behavior of moving cursor to yank start.

### yanky
Enhanced yank/paste with ring buffer. `system_clipboard.sync_with_ring = false` (ring
stays pure). Highlight on put/yank disabled (handled by separate autocmd). `textobj.enabled
= true` for last-put text object. Cursor preservation delegated to YankAssassin. Custom
put keymappings with nested prefix trees for indent-adjusted puts. `<C-n>`/`<C-p>` for
ring cycling. Telescope integration for browsing history.

### yati
Treesitter-based indentation engine. `default_fallback = 'auto'` (falls back to Vim
auto-indent when treesitter can't determine indent). Works with C-family, HTML, JS/TS,
JSON, Lua, Python, Rust. Complements treesitter's built-in indent which is less accurate
for many languages.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
