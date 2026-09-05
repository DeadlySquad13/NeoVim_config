# TextObjects

Custom text objects — word types, column selection, indent objects, and
treesitter-aware objects.

**Placement criteria:** Plugins that define new text objects (what `i`/`a` select).
Includes treesitter-textobjects (code structure), spider (camelCase words), various-textobjects
(URLs, HTML attributes), and word-column (column-wise selection).

## Plugin details

### spider
Smarter word motions (`w`, `e`, `b`, `ge`) that treat sub-word boundaries (camelCase,
snake_case) as word boundaries. Skips insignificant punctuation like colons and dots in
chains. Replaces Vim's default word motions without changing keybindings.

### various-textobjects
Bundle of 30+ new text objects: URLs, numbers, diagnostics, closed folds, chain members
(`foo.bar`), notebook cells, emojis, file paths, colors, and more. Many with
forward-seeking behavior. Loads eagerly; keymaps set in a separate config.

### word_column
Column-wise word/WORD text objects (`ic`, `ac`, `iC`, `aC`). Default mappings disabled;
custom mappings use `Qc`/`Ec` (inner/around word column) and `QC`/`EC` (inner/around WORD
column). Useful for operating on vertically aligned text.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
