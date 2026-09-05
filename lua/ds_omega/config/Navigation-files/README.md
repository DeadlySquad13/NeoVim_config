# Navigation-files

File system exploration — file trees, file browsers, and alternate-file jumping.

**Placement criteria:** Plugins that present a *file tree* or *file list* view, or that
jump between related files (e.g. source ↔ test). Distinguished from Navigation by
focus on file-system entities rather than in-file positions.

## Plugin details

### mini_files
Lightweight floating-window file explorer using Miller column view. File operations
(create, delete, copy, rename, move) are performed by **directly editing text buffers**.
Custom buffer-local keymaps: `fp` sets Neovim's cwd to the directory under cursor,
`<Leader>ng` launches live grep from that directory via Telescope. Used for quick
operations and project-root switching.

### neo_tree
Full-featured file explorer sidebar with filesystem, buffers, and git status sources.
Opens on the **right** (not default left), 36 chars wide. Uses `Bdelete` from bufdelete
to preserve window layout. Async git processing for large repos (`batch_size=1000`).
Hides dotfiles and gitignored files. **Complementary to mini.files:** neo-tree is the
persistent sidebar for ongoing file management; mini.files is the quick floating explorer
for rapid operations without leaving the current context.

### other
Jump between related files (source ↔ test, component ↔ styles, etc.). Custom fork
(`create-file` branch) that creates target files if they don't exist. Mapped to
`<Leader>n6`. Extensive file-pair mappings for: React (.tsx ↔ .pcss, .module.sass,
.constants.ts, .hooks.ts), NestJS, Ansible, TypeScript tests (.ts ↔ .jest.ts), Go tests
(.go ↔ .test.go), and the config's own Lua module structure.

### search_tabs
Tabbed Telescope search interface organizing search modes into categorized collections:
buffers, files (cwd, hidden, .env, recent project), grep (standard, with args, hidden),
and devops_files (Docker, GitLab CI, .env). Integrates project_nvim for recent projects.
Instead of memorizing different Telescope commands, all searches go through a unified UI.

### telescope_file_browser
File browser within Telescope. `<M-g>` launches live grep scoped to selected directories.
`<C-e>` toggles between the current file's parent directory and the CWD. Used for
filesystem operations (create, rename, delete, move) without leaving the fuzzy finder.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
