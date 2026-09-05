# Highlighting

Visual highlighting enhancements — color previews, indent guides, rainbow brackets,
search lens, and range highlighting.

**Placement criteria:** Plugins that add or modify *visual highlights* in the buffer
without changing editing behavior. Includes colorizer (inline color swatches),
indent-blankline, rainbow delimiters, hlslens (search result counts), and
range-highlight (ex-command range preview).

## Plugin details

### cmd_parser
Dependency parser library used by range-highlight.nvim. No custom config.

### colorizer
Displays inline color previews for hex codes (`#RGB`, `#RRGGBB`), named colors, CSS HSL
functions, and general CSS color functions in the background.

### devicons
File-type icons for Vim (currently **disabled** — replaced by nvim-web-devicons which is
more modern and Lua-native).

### hslens
Enhances search highlighting with visual indicators for matches, including a count and
position indicator. Improves visibility of search results beyond Vim's default `hlsearch`.

### indent_blankline
Indent guide lines using treesitter-aware indentation. Theme-aware highlight groups
(different colors for deadly-gruv theme vs. rainbow delimiters for others). Excludes
start screen filetypes.

### plantuml-syntax
Plantuml syntax highlighting and filetype detection. No custom options.

### polyglot
Language pack collection (currently **disabled**). Treesitter and other plugins now
cover its functionality.

### rainbow
Colorizes matching delimiters in rainbow colors using 7 color groups. Visually
distinguishes nested bracket pairs for improved readability.

### range_highlight
Highlights the range affected by Ex commands (e.g. `:1,5d`) with the Visual highlight
group. Supports delete, move, yank, change, join, substitute, sort, and more.

### traces
Real-time preview of substitute, global, and sort commands with highlighted matches.
Abolish.vim integration enabled. See the effect of `:s` substitutions before executing.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
