# Git

Git integration plugins — browsing, diffing, blame, worktrees, and GitLab.

**Placement criteria:** Anything that interacts with git as a service (not just syntax
highlighting). Includes UIs for staging/committing (neogit), diffing (diffview),
browsing history (advanced-git-search), and remote integration (gitlab, gitlinker).

## Plugin details

### advanced_git_search
Telescope extension for fuzzy-searching commit history by author, date, or content. Uses
diffview for diff display and gitlinker for opening commits in the browser. Default entry
display shows author over date. The primary tool for exploring git history interactively.

### diffview
Side-by-side diff viewer for code review and merge conflict resolution. Provides a rich
diff UI significantly better than Vim's built-in `:diffsplit`. Used as the diff backend
for advanced-git-search.

### fugitive
Tim Pope's classic Git wrapper. While neogit handles the full interactive UI and diffview
handles side-by-side diffs, fugitive remains for its lightweight command-line power —
quick `:Git blame`, inline diffs, and log browsing without opening a separate UI.

### gitblame
Inline Git blame annotations. Virtual text display is **disabled** (`display_virtual_text
= 0`) — blame is available on-demand via manual trigger, not always-on. Custom date format:
`%y-%m-%d %H:%M %a, %r`.

### gitlab
GitLab merge request and code review integration. Requires `.gitlab.nvim` config with
personal access token. Disabled on Windows. Depends on diffview for diff display.
Enables reviewing MRs, commenting on discussions, and approving directly from Neovim.

### gitlinker
Generates Git web links for current file/selection. `<leader>gf` yanks the permalink,
`<leader>gx` opens in browser. Both work in normal and visual modes. Lightweight utility
for sharing code links.

### neogit
Magit-inspired Git UI for staging, committing, branching, rebasing, and stashing. The
primary interactive Git interface. Opened via `:Neogit`. Custom settings from a separate
file. **Complementary to fugitive:** neogit for structured workflows, fugitive for
quick command-line operations.

### worktree
Git worktree manager for working on multiple branches simultaneously. Integrates with
Telescope for fuzzy-finding between worktrees. Useful for quick context-switching without
stashing.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
