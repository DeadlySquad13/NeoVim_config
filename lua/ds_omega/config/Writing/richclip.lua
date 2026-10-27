---@type LazySpec
return {
    'beeender/richclip.nvim',

    enabled = require('ds_omega.utils.os').is('Linux'),

    -- Keep richclip available for explicit rich copies (`:RichClip copy
    -- text/html`), but don't let it take over `g:clipboard`. Its vendored
    -- `tohtml.lua` asserts on highlights that start inside a closed fold and
    -- end on a visible row, which breaks ordinary `"+y` in fold-heavy buffers
    -- such as the opencode output buffer.
    -- See Logseq: [[Richclip tohtml fold bug investigation]]
    -- (6ae0bb90-0060-45a7-ba4d-7ccb268f8596).
    opts = {
        set_g_clipboard = false,
    },

    config = function(_, opts)
        local ok, richclip = prequire('richclip')
        if not ok then
            return
        end
        richclip.setup(opts)
    end,
}
