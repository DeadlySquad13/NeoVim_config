# Navigation

Jumping, searching, and moving within and across files. Includes the fuzzy finder
(Telescope), motion plugins (leap, flit), and code structure surfers.

**Placement criteria:** If a plugin helps you *find* or *jump to* something — a character,
a symbol, a mark, a search result — it goes here. Split by scope: within-file motions
vs. cross-file navigation.

## Plugin details

### aerial
Code outline/symbol browser powered by treesitter. Toggled via `<Leader>io`. Lightweight
alternative to tagbar for skimming functions, classes, variables within a file.

### aerojump
Bolt/fuzzy search within buffer — folds away non-matching lines. Accessed via `<Leader>/`.
`<Tab>`/`<S-Tab>` cycle selections. **Complementary to sj.nvim:** while sj replaces `/`
and `?` with labeled jumps across the whole buffer, aerojump bolt provides a different
paradigm — it hides irrelevant code entirely. Together they provide two buffer-search
workflows.

### agrolens
Telescope extension for searching code constructs across buffers. `same_type = true`
restricts results to the same filetype — useful for finding all usages of a function
within a language.

### dirbuf
Buffer-based directory editing (currently **disabled**). Was an experiment with editing
directory listings as buffers. Found neo-tree and mini.files more suitable.

### flit
Smart `f`/`t` motions powered by Leap. `f` → forward word, `F` → forward WORD, `t` → up
line, `T` → up WORD. Single-line only, labeled modes for visual and operator-pending.
**Non-QWERTY layout note:** the unusual `t` → `k` mapping suggests a Colemak or similar
layout remap.

### leap
Two-character motion plugin — the primary character-level motion in this config. Custom
label prioritization puts home-row keys first. Case-sensitive with equivalence classes
for brackets, quotes, whitespace. 10 highlighted traversal targets. Cross-window support
via `g` prefix.

### marks
Visual mark management with 10 bookmark categories: "interrupted" (0), "attention" (1),
"remove" (2), "clarify" (3), "todo" (4), "fix" (5), "style" (6), "test" (7), "refactor"
(8), "question" (9). A structured annotation workflow for managing code debt — mark
locations and filter/jump by category.

### papis
Papis document manager integration (currently **disabled**). Was intended for citation
search and note formatting. Found telescope-bibtex sufficient for citation workflow.

### sj
Search and jump with labeled results — replaces `/` and `?`. Shares leap's label set for
consistency. `<C-k>`/`<C-j>` cycle through patterns. `<C-q>` sends results to quickfix.
Works at buffer-wide scope (complementary to leap's character-level scope).

### syntax_tree_surfer
AST node navigation and swapping. Visual mode: swap nodes up/down, navigate siblings,
select master node. Targeted jumps to specific node types (functions, control flow,
variables). Hydra mode via `;` for multi-step structural operations. The primary tool for
**structural code editing** — rearranging code by syntax tree nodes rather than lines.

### telescope
Central fuzzy finder framework. Custom keymaps: `<C-d>` delete buffers, `<C-s>` horizontal
split, `<C-h>` which_key help. Buffer picker uses vertical layout with 60% preview.
Extensions: undo, yank_history, agrolens, advanced_git_search, bibtex, live_grep_args.

### telescope_bibtex
BibTeX citation picker searching a personal references file. Custom `citation_append`
inserts markdown-style reference links with Zotero select links. `<CR>` checks for
duplicate references before appending. Max 2 authors, depth 1.

### telescope_live_grep_args
Grep with command-line arguments. `auto_quoting = true`. Provides the ability to pass
extra arguments to ripgrep (e.g. `--hidden`, file type filters) during live grep.

### telescope_tabs
Tab-aware buffer switching via Telescope. Default options (empty opts). Complements the
buffers picker for multi-tab workflows.

<!-- ## AUTO-GEN START -->
<!-- ## AUTO-GEN END -->
