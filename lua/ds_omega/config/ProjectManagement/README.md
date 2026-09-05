# ProjectManagement

Session persistence, project detection, todo tracking, and workspace organization.

**Placement criteria:** Plugins that manage *project-level* state — sessions, project
roots, todo comments, and workspace drawers. Not about editing or navigation, but
about organizing your work across files and sessions.

## Plugin details

### auto_session
Automatic session save/restore based on working directory. Git branch awareness, stores
in `NVIM_DATA/sessions/`, loaded eagerly. Last-session restoration disabled.

### cabinet
Custom plugin for managing named workspace groups ("drawers"). Auto-selects newly created
drawers. Custom keymappings from a separate file. Organizes and switches between sets of
related buffers. **Complementary to session managers:** sessions preserve state across
restarts; cabinet organizes work within a session.

### git_dev
Clones and opens remote git repositories for read-only inspection in dedicated tabs.
Non-ephemeral (repos persist), read-only, dedicated repository directory from env config.
Quickly browse upstream codebases without manually cloning.

### mind
Tree-based note-taking/file management (branch v2). Depends on plenary.nvim. Organizes
project notes, bookmarks, or task lists in a hierarchical tree structure.

### persisted
Session management with sessions in `NVIM_DATA/sessions/`. Most advanced options
(autosave, autoload, git branch, telescope) commented out — minimal manual-session
workflow. **Overlaps with auto_session:** both provide session persistence; one may
eventually be removed.

### project
Project root detection with `manual_mode = true` (no auto-detection) and `scope_chdir =
'win'` (per-window cwd). Telescope extension for project switching. Works alongside
session managers for project-centric workflows.

### todo_comments
Highlights and searches for TODO-style comments. Custom keywords: FIX, TODO, HACK, WARN,
PERF, NOTE, REFACTOR, QUESTION, STYLE, TEST with custom icons and color groups. Provides
visual tagging and quick navigation of action items and technical debt.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
