-- ============================================================================
-- German Umlaut Popup Segmentor (ä ö ü ß Ä Ö Ü ẞ)
-- 仅在 german_keys 激活弹窗逻辑开关 (german_popup) 且命中内部哨兵串时运行，
-- 独占当前分段并阻断其余分词器，避免普通输入或其他翻译器介入。
-- ============================================================================

local gk = require("german_keys")

local M = {}

function M.func(segmentation, env)
    local context = env.engine.context
    if not context:get_option(gk.POPUP_OPTION) then
        return true
    end
    if segmentation.input ~= gk.POPUP_TRIGGER then
        return true
    end
    if segmentation:get_current_start_position() ~= 0 then
        return true
    end

    local seg = Segment(0, #segmentation.input)
    seg.tags = Set({ gk.POPUP_TAG })
    segmentation:add_segment(seg)
    return false
end

return M
