# Workspace

Status line, buffer tabs, window labels, distraction-free mode, and context display.

**Placement criteria:** Plugins that manage the *workspace chrome* — the statusline,
bufferline, tab scoping, and ambient UI that frames your editing area. Also includes
zen mode (TrueZen, Twilight) and scroll smoothing.

## Plugin details

### bigfile
Automatically detects and handles large files to prevent performance issues (disabling
treesitter, syntax highlighting, etc. in big files). Default options.

### bufferline
Buffer tabline at the top. Buffer mode (not tabs), sorted by directory, thin separators,
LSP diagnostics, no close icons, auto-hide when only one buffer. Uses `Bdelete` from
bufdelete to preserve window layout. Disabled inside Firenvim.

### incline
Floating window labels at the top-right of each window showing window number and formatted
buffer name. Links to BufferLineBufferSelected for active windows. Ignores special
buftypes, floating windows, unlisted buffers.

### lualine
Statusline with gruvbox theme. Custom components: cwd with Python venv indicator (snake
emoji via swenv), branch name, visual-multi mode indicator, git blame text, diagnostics,
cabinet drawer name, diff info, recorder slot. Inactive windows show window number,
filename, location.

### neoscroll
Smooth scrolling animations (currently **disabled**). Was for Ctrl-u/d/b/f/y/e and
zt/zz/zb with customized easing. Disabled possibly due to conflicts with other plugins.

### nvim_treesitter_context
Shows current function/class/for-loop context as sticky header at top of window while
scrolling. Maintains awareness of current code scope in large files.

### scope
Per-tabpage buffer management with Telescope extension. Keeps buffer lists per-tab
rather than global. Better workspace separation for multi-project sessions.

### tpipeline
Embeds Neovim statusline into tmux's status line (currently **disabled**). Was for
seamless terminal/tmux experience. Disabled possibly due to breaking changes.

### true_zen
Distraction-free writing/reading mode. Three modes: Zen (centered text), Ataraxis
(distraction-free with peaceful UI), Minimalist (minimal UI). Custom fork for a
boolean-vs-numeric fix. Settings and keymappings from separate config files.

### twilight
Dims surrounding text to highlight active code context. 80% dimming alpha, 10 context
lines, treesitter-based expansion. Uses a fork for a background color fix.
**Complementary to TrueZen:** Twilight dims context within the current window; TrueZen
provides full distraction-free mode.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
