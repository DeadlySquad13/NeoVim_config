# Integrations

External tool integrations — terminal, browser embedding, sudo, Python venvs,
Logseq, and icon pickers.

**Placement criteria:** Plugins that bridge NeoVim with external services or tools.
Includes toggleterm (terminal management), firenvim (browser embedding), suda
(elevated file access), swenv (Python venv switching), and Logseq.

## Plugin details

### toggleterm
Unified terminal management with multiple instances. OS-specific keybindings: Ctrl-y
(macOS), Ctrl-/ (Windows), Ctrl-_ (Linux). Terminal shading disabled. Used for REPL-like
workflows and sending code to terminals.

### firenvim
Embeds NeoVim in browser text fields. Auto-takes over all fields except Google Docs,
Reddit, Desmos, Jira, Yandex. Auto-detects GitHub/GitLab (markdown filetype), LeetCode
(JavaScript). `<Esc><Esc>` refocuses page, `<C-z>` hides. Minimum 10-line height for
small editors.

### suda
Read/write files with `sudo` or `suda://` prefix. `smart_edit=1`. Avoids reopening files
as root when elevated permissions are needed.

### swenv
Python virtual environment switching within Neovim. Complements the swenv component in
lualine for quick venv changes without leaving the editor.

### icon_picker
Picker UI for inserting Unicode/Nerd Font icons. Legacy commands disabled. Useful for
documentation and configuration files.

### Logseq
Local custom module for editing Logseq-formatted org files. Depends on plenary.nvim.
Integrates with the Orgmode layer for unified note-editing.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
