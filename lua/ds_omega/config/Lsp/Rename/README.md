# Rename

LSP-aware file rename integration for file explorers.

## Why this plugin

Ensures that when files are renamed in neo-tree or mini.files, all LSP references
across the project are updated. Contains two sub-modules: one for neo-tree (listens
for FILE_MOVED/FILE_RENAMED events) and one for mini.files. Prevents broken imports
and references after file renames.
