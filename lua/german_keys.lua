-- ============================================================================
-- German Character Keys (ÄÖÜß) for Rime (librime-lua)
-- 兼容 macOS 鼠须管 (Squirrel) + Windows 小狼毫 (Weasel) + Linux Fcitx5/IBus-Rime
--
-- 核心功能（参照 german-character-keys）：
--   [  -> ü / Ü
--   '  -> ä / Ä
--   ;  -> ö / Ö
--   -  -> ß / ẞ (U+1E9E)
--   * Shift XOR CapsLock 精确控制大小写反转
--   * 组合 Ctrl / Alt(Option) / Super(Command/Win) / Meta 修饰键时原样透传
--   * 快速按两下 Control（左/右均可）切换：
--       - 任何非德文态（中文/英文）：若正在打中文，先将原始拼音上屏保留（同 Shift），
--         切入德文态并按当前 CapsLock 弹出「de」或「DE」
--       - 已处于德文态：关闭德语映射并保留英文态，按当前 CapsLock 弹出「en」或「EN」
--   * 状态弹窗定制（只改气泡显示，不改变实际输入逻辑）：
--       - 切回中文 →「中」
--       - 中文按 CapsLock → 大写英文弹「EN」；再按 CapsLock 原生退回中文弹「中」
--       - 小写英文 ↔ 大写英文（按 CapsLock）→「en」↔「EN」
--       - 小写德文 ↔ 大写德文（按 CapsLock，保持德文态）→「de」↔「DE」
-- ============================================================================

local kRejected = 0
local kAccepted = 1
local kNoop = 2

local KEY_SHIFT_L   = 0xffe1
local KEY_SHIFT_R   = 0xffe2
local KEY_CONTROL_L = 0xffe3
local KEY_CONTROL_R = 0xffe4
local KEY_CAPS_LOCK = 0xffe5

local MASK_LOCK  = 0x00000002 -- 1 << 1 (CapsLock)
local MASK_SUPER = 0x04000000 -- 1 << 26
local MASK_HYPER = 0x08000000 -- 1 << 27
local MASK_META  = 0x10000000 -- 1 << 28

-- US ANSI 四键的未按 Shift / 按下 Shift 两组 keysym 映射
-- shifted=true 表示该 keysym 本身已隐含 Shift（即使前端剥离了 kShiftMask 也能准确识别）
local KEY_MAP = {
    [0x5b] = { lower = "ü", upper = "Ü", shifted = false }, -- [
    [0x7b] = { lower = "ü", upper = "Ü", shifted = true  }, -- {
    [0x27] = { lower = "ä", upper = "Ä", shifted = false }, -- '
    [0x22] = { lower = "ä", upper = "Ä", shifted = true  }, -- "
    [0x3b] = { lower = "ö", upper = "Ö", shifted = false }, -- ;
    [0x3a] = { lower = "ö", upper = "Ö", shifted = true  }, -- :
    [0x2d] = { lower = "ß", upper = "ẞ", shifted = false }, -- -
    [0x5f] = { lower = "ß", upper = "ẞ", shifted = true  }, -- _
}

local function has_bit(val, mask)
    if not val then return false end
    return math.floor(val / mask) % 2 == 1
end

local function has_super_or_meta(key)
    if key.super and key:super() then
        return true
    end
    local mod = key.modifier
    if type(mod) == "number" then
        return has_bit(mod, MASK_SUPER)
            or has_bit(mod, MASK_HYPER)
            or has_bit(mod, MASK_META)
    end
    return false
end

local function has_blocking_modifier(key)
    return key:ctrl() or key:alt() or has_super_or_meta(key)
end

local function is_control_key(keycode)
    return keycode == KEY_CONTROL_L or keycode == KEY_CONTROL_R
end

local function is_switch_shift_key(keycode, env)
    return (keycode == KEY_SHIFT_L and env.shift_l_enabled)
        or (keycode == KEY_SHIFT_R and env.shift_r_enabled)
end

local function now_ms(env)
    if env and env._now_ms then
        return env._now_ms()
    end
    if rime_api and rime_api.get_time_ms then
        return rime_api.get_time_ms()
    end
    return os.time() * 1000
end

local function is_windows_platform()
    return package and package.config and package.config:sub(1, 1) == "\\"
end

local function is_fcitx_rime()
    if rime_api and rime_api.get_distribution_code_name then
        return rime_api.get_distribution_code_name() == "fcitx-rime"
    end
    return false
end

local function has_external_osd()
    return is_windows_platform() or is_fcitx_rime()
end

local function resolve_caps_after_press(key, env)
    if env.caps_post_toggle then
        return key:caps()
    end
    return not key:caps()
end

-- 外置轻量纯文字胶囊 OSD 通信：
--   * Windows 小狼毫：命名管道 \\.\pipe\RimeStatusOSD（win_osd/RimeStatusOSD.exe）
--   * macOS Fcitx5-Rime：非阻塞信号文件 /tmp/rime_status_osd.msg（mac_osd/RimeStatusOSD）
--   * macOS 鼠须管：完全不执行，沿用原生状态气泡
local osd_seq = 0

local function send_osd_raw(payload)
    if not payload or payload == "" or not io or not io.open then
        return
    end
    if is_windows_platform() then
        pcall(function()
            local f = io.open("\\\\.\\pipe\\RimeStatusOSD", "wb")
            if f then
                f:write(payload .. "\n")
                f:close()
            end
        end)
    elseif is_fcitx_rime() then
        osd_seq = osd_seq + 1
        local seq = osd_seq
        pcall(function()
            local f = io.open("/tmp/rime_status_osd.msg", "wb")
            if f then
                f:write(payload .. "|" .. tostring(seq) .. "\n")
                f:close()
            end
        end)
    end
end

local function notify_osd(label, env)
    if not has_external_osd() then
        return
    end
    if env then
        env.osd_visible = true
        env.osd_shown_ms = now_ms(env)
    end
    send_osd_raw(label)
end

local function hide_osd(env)
    if not has_external_osd() then
        return
    end
    if not env or not env.osd_visible then
        return
    end
    env.osd_visible = false
    if (now_ms(env) - (env.osd_shown_ms or 0)) <= 1000 then
        send_osd_raw("__HIDE__")
    end
end

-- 触发一次精确的状态弹窗（en / EN / de / DE）
local function show_tip(context, opt_name, target_bool, env)
    if is_fcitx_rime() then
        -- fcitx5-rime 会在按键按下（如 CapsLock 亮灯）时对带 states 的 switch 强制调用
        -- showCustomInputMethodInformation()（不受 ShowInputMethodInformation=False 屏蔽），
        -- 导致光标旁与外置 mac_osd 同时出现双胶囊；因此 fcitx-rime 下不改写纯展示开关，仅由 mac_osd 渲染唯一胶囊
        if opt_name == "en_case_tip" then
            notify_osd(target_bool and "EN" or "en", env)
        elseif opt_name == "de_case_tip" then
            notify_osd(target_bool and "DE" or "de", env)
        end
        return
    end
    if context:get_option(opt_name) == target_bool then
        context:set_option(opt_name, not target_bool)
    end
    context:set_option(opt_name, target_bool)
    if opt_name == "en_case_tip" then
        notify_osd(target_bool and "EN" or "en", env)
    elseif opt_name == "de_case_tip" then
        notify_osd(target_bool and "DE" or "de", env)
    end
end

local function is_active_german(context, env)
    return context:get_option("german_keys")
        and ((not env.only_in_ascii_mode) or context:get_option("ascii_mode"))
end

local function resolve_mapped_char(key)
    if has_blocking_modifier(key) then
        return nil
    end
    local entry = KEY_MAP[key.keycode]
    if not entry then
        return nil
    end
    local shift_effective = entry.shifted or key:shift()
    local caps = key:caps()
    local is_upper = (caps ~= shift_effective)
    return is_upper and entry.upper or entry.lower
end

local function toggle_german_mode(engine, context, env, is_caps_now)
    if not is_active_german(context, env) then
        -- 任何非德文态（中文/英文）双击 Control 一律切入德文态；
        -- 若正在打中文，先将当前原始拼音（context.input）上屏保留，行为与 Shift(commit_code) 一致
        if context:is_composing() then
            local raw_input = context.input
            if raw_input and raw_input ~= "" then
                engine:commit_text(raw_input)
            end
            context:clear()
        end
        env.suppress_ascii_osd = true
        context:set_option("ascii_mode", true)
        env.suppress_ascii_osd = false
        context:set_option("german_keys", true)
        show_tip(context, "de_case_tip", is_caps_now, env)
    else
        -- 已在德文态下双击 Control：关闭德语映射并保留英文态，按当前大小写弹 en 或 EN
        env.suppress_ascii_osd = true
        context:set_option("ascii_mode", true)
        env.suppress_ascii_osd = false
        context:set_option("german_keys", false)
        show_tip(context, "en_case_tip", is_caps_now, env)
    end
end

local M = {}

M._resolve_mapped_char = resolve_mapped_char

function M.init(env)
    local config = env.engine.schema.config

    local interval = config:get_int("german_keys/double_tap_interval_ms")
    env.double_tap_ms = (interval and interval > 0) and interval or 350

    local max_hold = config:get_int("german_keys/max_tap_hold_ms")
    env.max_hold_ms = (max_hold and max_hold > 0) and max_hold or 300

    local only_ascii = config:get_bool("german_keys/only_in_ascii_mode")
    env.only_in_ascii_mode = (only_ascii == nil) and true or only_ascii

    local caps_mode = config:get_string("german_keys/caps_lock_post_toggle")
    if caps_mode == "true" then
        env.caps_post_toggle = true
    elseif caps_mode == "false" then
        env.caps_post_toggle = false
    else
        -- macOS 鼠须管与 Windows 小狼毫 TSF (KeyEvent.cpp) 均为 pre-toggle (false)；
        -- macOS Fcitx5 (controller.swift flagsChanged) 在亮灯时已置位 CapsLock，为 post-toggle (true)
        env.caps_post_toggle = is_fcitx_rime()
    end

    env.ctrl_down = false
    env.ctrl_down_ms = 0
    env.ctrl_dirty = false
    env.last_ctrl_tap_ms = 0

    -- 读取 default.yaml 的 Shift 切中英配置（默认左 Shift 开启、右 Shift 为 noop）
    env.shift_l_enabled = (config:get_string("ascii_composer/switch_key/Shift_L") ~= "noop")
    env.shift_r_enabled = (config:get_string("ascii_composer/switch_key/Shift_R") ~= "noop")
    env.caps_shift_down = false
    env.caps_shift_dirty = false
    env.bypass_caps_in_chinese = false
    env.reinjecting = false

    -- 与 ascii_composer 的 toggle_with_caps_ 同步：仅用于弹窗协作
    env.pending_caps_en_popup = false
    env.pending_shift_caps_en_popup = false
    env.entered_ascii_via_caps = false
    env.suppress_ascii_osd = false
    env.osd_visible = false
    env.osd_shown_ms = 0
    env.seen_key_event = false
    env.init_ms = now_ms(env)

    local context = env.engine.context
    env.option_notifier = context.option_update_notifier:connect(function(ctx, name)
        if name == "ascii_mode" then
            local is_ascii = ctx:get_option("ascii_mode")
            local is_startup = (not env.seen_key_event) and ((now_ms(env) - env.init_ms) < 120)
            if is_ascii and (env.pending_caps_en_popup or env.pending_shift_caps_en_popup) then
                env.pending_caps_en_popup = false
                env.pending_shift_caps_en_popup = false
                show_tip(ctx, "en_case_tip", true, env)
            elseif is_ascii then
                if not env.suppress_ascii_osd and not is_startup then
                    notify_osd("en", env)
                end
            elseif not is_ascii then
                env.pending_caps_en_popup = false
                env.pending_shift_caps_en_popup = false
                env.entered_ascii_via_caps = false
                -- 切回中文时一并复位 german_keys，避免后续按 Shift/CapsLock 切英文时“幽灵复活”德文态
                if ctx:get_option("german_keys") then
                    ctx:set_option("german_keys", false)
                end
                if not env.suppress_ascii_osd and not is_startup then
                    notify_osd("中", env)
                end
            end
        end
    end)

    -- 外置 OSD（Windows 小狼毫 / macOS Fcitx5-Rime）：进入中文组词瞬间立即隐藏状态胶囊防止重叠
    if has_external_osd() and context.update_notifier then
        env.update_notifier = context.update_notifier:connect(function(ctx)
            if env.osd_visible and ctx:is_composing() then
                hide_osd(env)
            end
        end)
    end
end

function M.func(key, env)
    if env.reinjecting then
        return kNoop
    end

    env.seen_key_event = true

    local engine = env.engine
    local context = engine.context
    local kc = key.keycode
    local is_rel = key:release()

    -- 1. 双击 Control 检测（兼容左/右 Control，防止 Ctrl+C 等组合键与长按重复误触）
    if is_control_key(kc) then
        if env.caps_shift_down and not is_rel then
            env.caps_shift_dirty = true
        end
        local t = now_ms(env)
        if not is_rel then
            -- 忽略 Windows 长按 Control 产生的自动重复按下事件
            if not env.ctrl_down then
                env.ctrl_down = true
                env.ctrl_down_ms = t
                env.ctrl_dirty = key:alt() or key:shift() or has_super_or_meta(key)
            end
        else
            local was_clean_tap = env.ctrl_down
                and (not env.ctrl_dirty)
                and ((t - env.ctrl_down_ms) <= env.max_hold_ms)
            env.ctrl_down = false
            env.ctrl_dirty = false

            if was_clean_tap then
                if env.last_ctrl_tap_ms > 0 and (t - env.last_ctrl_tap_ms) <= env.double_tap_ms then
                    env.last_ctrl_tap_ms = 0
                    env.bypass_caps_in_chinese = false
                    toggle_german_mode(engine, context, env, key:caps())
                    -- 返回 kNoop 让 ascii_composer 也能收到 Control 释放并复位内部修饰键状态
                    return kNoop
                else
                    env.last_ctrl_tap_ms = t
                end
            else
                env.last_ctrl_tap_ms = 0
            end
        end
        return kNoop
    end

    -- 任意非 Control 按键按下时，标记当前 Control 为组合键并重置双击计时
    if not is_rel then
        if env.ctrl_down then
            env.ctrl_dirty = true
        end
        env.last_ctrl_tap_ms = 0
    end

    -- 1.5 大写英文（EN）或大写德文（DE）态下单按 Shift 切回中文（弹「中」）
    if is_switch_shift_key(kc, env) then
        if not is_rel then
            if context:get_option("ascii_mode") and key:caps() and not has_blocking_modifier(key) then
                env.caps_shift_down = true
                env.caps_shift_dirty = false
            end
        elseif env.caps_shift_down then
            local clean_tap = not env.caps_shift_dirty
            env.caps_shift_down = false
            env.caps_shift_dirty = false
            if clean_tap and context:get_option("ascii_mode") then
                env.bypass_caps_in_chinese = true
                context:set_option("ascii_mode", false)
                return kAccepted
            end
        end
    elseif not is_rel and env.caps_shift_down then
        -- 组合键（如 Shift+[ 输出小写 ü 或 Shift+A）标记为非单独轻按 Shift
        env.caps_shift_dirty = true
    end

    -- 2. Caps Lock 状态弹窗协作（保持中文 Caps Lock 两次回切原逻辑 + 德文态不退回中文）
    if kc == KEY_CAPS_LOCK then
        if is_fcitx_rime() then
            -- fcitx5-macos (controller.swift flagsChanged) 特殊行为：
            --   * 亮灯（灭→亮）：发 is_rel=false, key:caps()=true
            --   * 灭灯（亮→灭）：仅发 is_rel=true, key:caps()=false（无 press 事件）
            -- 因此在 fcitx-rime 下直接统一接管亮灯与灭灯，返回 kRejected 交由系统切换硬件灯
            local new_caps = key:caps()

            -- 2a. 激活德文态内按 Caps Lock：严格保持德文态，精确切 de ↔ DE
            if is_active_german(context, env) then
                show_tip(context, "de_case_tip", new_caps, env)
                return kRejected
            end

            -- 2b. 中文态按 Caps Lock：
            if not context:get_option("ascii_mode") then
                if env.bypass_caps_in_chinese and not new_caps then
                    env.bypass_caps_in_chinese = false
                    return kRejected
                end
                if new_caps then
                    env.bypass_caps_in_chinese = false
                    if context:is_composing() then
                        context:clear()
                    end
                    env.pending_caps_en_popup = true
                    env.entered_ascii_via_caps = true
                    context:set_option("ascii_mode", true)
                end
                return kRejected
            end

            -- 2c. 英文态按 Caps Lock：
            if env.entered_ascii_via_caps and not new_caps then
                env.entered_ascii_via_caps = false
                context:set_option("ascii_mode", false)
                return kRejected
            end

            show_tip(context, "en_case_tip", new_caps, env)
            return kRejected
        end

        if is_rel then
            return kNoop
        end

        local new_caps = resolve_caps_after_press(key, env)

        -- 2a. 激活德文态内按 Caps Lock：严格保持德文态，切 de ↔ DE，返回 kRejected 让系统切换大写灯
        if is_active_german(context, env) then
            show_tip(context, "de_case_tip", new_caps, env)
            return kRejected
        end

        -- 2b. 中文态按 Caps Lock：
        if not context:get_option("ascii_mode") then
            -- 若刚从大写 EN/DE 按 Shift 切回中文且此时按 Caps Lock 灭灯，静默恢复正常中文态
            if env.bypass_caps_in_chinese and not new_caps then
                env.bypass_caps_in_chinese = false
                return kRejected
            end
            -- 正常中文态按 Caps Lock（灭→亮）：交由 ascii_composer 切入临时大写英文，notifier 接力弹 EN
            if new_caps then
                env.bypass_caps_in_chinese = false
                env.pending_caps_en_popup = true
                env.entered_ascii_via_caps = true
            end
            return kNoop
        end

        -- 2c. 英文态按 Caps Lock：
        --     若此前是从中文按 Caps Lock 进来的临时大写英文，第 2 次按（亮→灭）放行给 ascii_composer 自动退回中文弹「中」
        if env.entered_ascii_via_caps and not new_caps then
            env.entered_ascii_via_caps = false
            return kNoop
        end

        --     其余英文态（如 Shift 切入英文，或从德文退回英文）：保持英文态，在 en ↔ EN 间切换弹窗
        show_tip(context, "en_case_tip", new_caps, env)
        return kRejected
    end

    -- 2.4 外置 OSD（Windows 小狼毫 / macOS Fcitx5-Rime）：中文态按下可打印输入键瞬间立刻隐藏状态胶囊，避免与候选窗重叠
    if has_external_osd() and env.osd_visible and (not is_rel) and (not context:get_option("ascii_mode")) then
        if kc >= 0x20 and kc <= 0x7e and not has_blocking_modifier(key) then
            hide_osd(env)
        end
    end

    -- 2.5 从大写 EN/DE 按 Shift 切回中文后，若键盘 Caps Lock 灯仍亮着，剥离 Lock 标志并重注入，让中文拼音正常可用
    if not context:get_option("ascii_mode") then
        if not key:caps() then
            env.bypass_caps_in_chinese = false
        elseif env.bypass_caps_in_chinese and KeyEvent then
            local clean_kc = kc
            if not key:shift() and not has_blocking_modifier(key) and kc >= 0x41 and kc <= 0x5a then
                clean_kc = kc + 0x20
            end
            local clean_mod = key.modifier
            if has_bit(clean_mod, MASK_LOCK) then
                clean_mod = clean_mod - MASK_LOCK
            end
            if is_switch_shift_key(kc, env) and is_rel then
                env.pending_shift_caps_en_popup = true
            end
            env.reinjecting = true
            local handled = engine:process_key(KeyEvent(clean_kc, clean_mod))
            env.reinjecting = false
            if not context:get_option("ascii_mode") then
                env.pending_shift_caps_en_popup = false
            end
            return handled and kAccepted or kRejected
        end
    end

    if is_rel then
        return kNoop
    end

    -- 3. 未处于激活德文态时直接放行
    if not is_active_german(context, env) then
        return kNoop
    end

    -- 4. 执行四键映射（Shift XOR CapsLock + 修饰键透传）
    local mapped = resolve_mapped_char(key)
    if mapped then
        engine:commit_text(mapped)
        return kAccepted
    end

    return kNoop
end

function M.fini(env)
    if env.option_notifier then
        env.option_notifier:disconnect()
        env.option_notifier = nil
    end
    if env.update_notifier then
        env.update_notifier:disconnect()
        env.update_notifier = nil
    end
    env.ctrl_down = false
    env.ctrl_dirty = false
    env.last_ctrl_tap_ms = 0
    env.caps_shift_down = false
    env.caps_shift_dirty = false
    env.bypass_caps_in_chinese = false
    env.reinjecting = false
    env.pending_caps_en_popup = false
    env.pending_shift_caps_en_popup = false
    env.entered_ascii_via_caps = false
    env.suppress_ascii_osd = false
    env.osd_visible = false
    env.osd_shown_ms = 0
    env.seen_key_event = false
end

return M
