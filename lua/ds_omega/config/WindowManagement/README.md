# WindowManagement

Buffer closing, window focus, window moving, and window picking.

**Placement criteria:** Plugins that manage *windows and buffers* as layout units —
deleting buffers without breaking layouts (bufdelete), auto-resizing focused windows
(focus), swapping windows (winshift), and keyboard-driven window switching.

## Plugin details

### bufdelete
`:Bdelete` and `:Bwipeout` commands that delete buffers without closing or rearranging
window layout. Pure default config — used as a dependency by bufferline.nvim (which uses
`Bdelete` as its close command).

### focus
Auto-resizes split windows using golden-ratio sizing. Focused window gets cursorline,
signcolumn, hybrid line numbers, colorcolumn — all hidden in unfocused windows. Disabled
for: TelescopePrompt, toggleterm, quickfix, file trees, opencode. Contains a
`is_focus_bugged` flag to disable features if needed.

### window
Keyboard-driven window picker overlaying selectable characters on each window. Loaded
lazily on keypress. Custom keymappings from a separate file. Fast keyboard-only
alternative to `<C-w>` commands.

### winshift
Window move/swap mode with Visual highlight on the moving window. Window picker filters
out: current window, floating windows, NvimTree, terminals, quickfix buffers. Enables
drag-and-drop-style window rearrangement for complex split layouts.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
