# Commands

Ex-mode commands for file operations, message viewing, directory creation, task
running, and directory jumping.

**Placement criteria:** Plugins that provide or enhance Ex-mode commands (`:Command`).
Includes genghis (file manipulation), messages (redirect output to buffer), mkdir
(auto-create dirs), overseer (task runner), and zoxide (directory jumping).

## Plugin details

### genghis
File manipulation commands (currently **disabled**). Provides copy, move, rename, trash,
chmod operations. Disabled possibly because other workflows are sufficient or commands
conflict with existing keybindings.

### messages
Redirects NeoVim message output (e.g. `:messages`) into a scratch buffer for better
readability and persistence. Minimal config.

### mkdir
Automatically creates intermediate directories when saving a file to a non-existent path.
Quality-of-life improvement to avoid errors when writing to new file paths.

### overseer
Task runner for executing shell commands and managing long-running tasks. Command
abbreviation `:OS` for `:OverseerShell`. Structured way to run, monitor, and manage
build/test/shell tasks within Neovim.

### zoxide
Integrates the zoxide smart directory jumper with command prefix `jump` (e.g.
`:Jump <directory>`). Frecency-based directory navigation.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
