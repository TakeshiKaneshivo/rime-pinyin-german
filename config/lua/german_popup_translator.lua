-- ============================================================================
-- German Umlaut Popup Translator (ä ö ü ß Ä Ö Ü ẞ)
-- 响应 german_popup 分段标签，按固定顺序输出单页 8 项德语特殊字符。
-- ============================================================================

local gk = require("german_keys")

local M = {}

function M.init(env)
    local config = env.engine.schema.config
    local preedit = config:get_string("german_keys/popup_preedit")
    env.popup_preedit = (preedit and preedit ~= "") and preedit or gk.DEFAULT_POPUP_PREEDIT
end

function M.func(input, seg, env)
    if not seg:has_tag(gk.POPUP_TAG) then
        return
    end
    local preedit_mode = env.popup_preedit or gk.DEFAULT_POPUP_PREEDIT
    for _, ch in ipairs(gk.POPUP_ITEMS) do
        local cand = Candidate(gk.POPUP_TAG, seg.start, seg._end, ch, "")
        cand.quality = 99999
        if preedit_mode == "candidate" then
            cand.preedit = ch
        else
            cand.preedit = preedit_mode
        end
        yield(cand)
    end
end

return M
