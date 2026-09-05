# ufo

Modern fold rendering with peek capability.

## Why this plugin

Replaces NeoVim's basic folding with a powerful system. Custom fold indicators using
Unicode arrows, peek previews of folded content via `<C-j>`, and remapped `zR`/`zM`
for ufo's open/close-all. Custom virtual text handler for styled fold text. Fold
level defaults to 99 (all folds open). An autocmd-based fold-on-file-open system
ensures consistent behavior.
