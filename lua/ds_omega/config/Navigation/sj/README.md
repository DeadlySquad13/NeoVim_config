# sj

Search and jump with labeled results — replaces `/` and `?`.

## Why this plugin

Provides labeled jump targets for buffer-wide search. Shares leap's label set for
consistency. Overrides `/` and `?` with sj's behavior: type a pattern, see labels
on all matches, press a label to jump. `<C-k>`/`<C-j>` cycle through patterns.
`<C-q>` sends results to quickfix. Works at a larger scope than leap (entire buffer
vs. specific character positions).
