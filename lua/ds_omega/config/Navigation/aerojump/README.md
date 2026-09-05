# aerojump

Bolt/fuzzy search within buffer — folds non-matching lines.

## Why this plugin

Complements sj.nvim: while sj replaces `/` and `?`, aerojump bolt is accessed via
`<Leader>/` for a different paradigm — it folds away all non-matching lines, showing
only relevant code. Tab/Shift-Tab cycle selections. Requires Python remote plugins.
Together with sj, provides two complementary buffer-search workflows.
