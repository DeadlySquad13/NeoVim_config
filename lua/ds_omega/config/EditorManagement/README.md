# EditorManagement

Tools that manage the editor itself — keybinding registration, keyboard layout
translation, and sub-modes.

**Placement criteria:** Meta-level editor tooling that doesn't fit neatly into other
layers. Includes hydra (persistent sub-modes), langmapper (keyboard layout handling),
legendary (keybinding registry), and better-escape (terminal escape fix).

## Plugin details

### better_escape
Fixes Escape delay in terminal buffers. Only loaded for `toggleterm` filetype and
`TermEnter` event. Double `<Esc>` in terminal mode exits to normal mode via
`<C-\><C-n>`. Targeted fix, not a global escape remap.

### hydra
Persistent sub-modes (like a "heads-up display" for keybinding groups). Loaded with
`cond = true`. Dependency for custom Hydra modes (e.g. window management, quick-word
navigation). Configurations appear in other plugin files.

### langmapper
Automatic keybinding remapping across keyboard layouts. Default: Hands Down Neu layout.
Russian layout support. OS-specific layout detection via `im-select` (macOS and Windows).
`hack_keymap = true` wraps all keymap functions. **Critical for non-QWERTY users** —
ensures keybindings work regardless of active keyboard layout.

### legendary
Central keymap/command registry loaded eagerly with highest priority (10000). Provides
discoverability, searchability, and potentially frecency-based keymap lookup through a UI.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
