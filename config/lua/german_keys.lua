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
--       - 切回中文 → 直接显示当前「简」或「繁」（不再显示「中」）
--       - 中文按 CapsLock → 大写英文弹「EN」；再按 CapsLock 原生退回中文弹「简」/「繁」
--       - 小写英文 ↔ 大写英文（按 CapsLock）→「en」↔「EN」
--       - 小写德文 ↔ 大写德文（按 CapsLock，保持德文态）→「de」↔「DE」
--   * 跨应用简繁同步（Control+,）：
--       - 中文态按 Control+, → 立即切换简↔繁并弹出「繁」/「简」
--       - 英文/德文态按 Control+, → 后台静默切换简↔繁（不弹窗），保持原语言态，
--         再次切回中文态时自动显示当前「繁」/「简」
--       - 跨应用/窗口自动静默保持全局简繁状态，不弹出多余提示气泡
-- ============================================================================

local kRejected = 0
local kAccepted = 1
local kNoop = 2

local KEY_COMMA     = 0x002c -- ','
local KEY_SHIFT_L   = 0xffe1
local KEY_SHIFT_R   = 0xffe2
local KEY_CONTROL_L = 0xffe3
local KEY_CONTROL_R = 0xffe4
local KEY_CAPS_LOCK = 0xffe5

local MASK_LOCK    = 0x00000002 -- 1 << 1 (CapsLock)
local MASK_CONTROL = 0x00000004 -- 1 << 2 (Control)
local MASK_SUPER   = 0x04000000 -- 1 << 26
local MASK_HYPER   = 0x08000000 -- 1 << 27
local MASK_META    = 0x10000000 -- 1 << 28

-- 跨应用/会话共享简繁状态（Squirrel / WeaselServer 均为单进程共享 Lua VM）
local global_traditional = nil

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

local function resolve_caps_after_press(key, env)
    if env.caps_post_toggle then
        return key:caps()
    end
    return not key:caps()
end

-- 仅 Windows 平台：通过本地命名管道异步通知轻量纯文字胶囊 OSD（macOS 端完全不执行）
local function send_windows_osd_raw(payload)
    if not is_windows_platform() then
        return
    end
    if not payload or payload == "" or not io or not io.open then
        return
    end
    pcall(function()
        local f = io.open("\\\\.\\pipe\\RimeStatusOSD", "wb")
        if f then
            f:write(payload .. "\n")
            f:close()
        end
    end)
end

local function notify_windows_osd(label, env)
    if env and env._on_windows_osd then
        env.win_osd_visible = true
        env.win_osd_shown_ms = now_ms(env)
        env._on_windows_osd(label)
        return
    end
    if not is_windows_platform() then
        return
    end
    if env then
        env.win_osd_visible = true
        env.win_osd_shown_ms = now_ms(env)
    end
    send_windows_osd_raw(label)
end

local function hide_windows_osd(env)
    if not env or not env.win_osd_visible then
        return
    end
    if env._on_windows_osd then
        env.win_osd_visible = false
        if (now_ms(env) - (env.win_osd_shown_ms or 0)) <= 1000 then
            env._on_windows_osd("__HIDE__")
        end
        return
    end
    if not is_windows_platform() then
        return
    end
    env.win_osd_visible = false
    if (now_ms(env) - (env.win_osd_shown_ms or 0)) <= 1000 then
        send_windows_osd_raw("__HIDE__")
    end
end

-- 触发一次精确的 Rime 原生状态弹窗（en / EN / de / DE / 简 / 繁）
local function show_tip(context, opt_name, target_bool, env)
    local prev_suppress_trad_tip = env and env.suppress_trad_tip
    if opt_name == "trad_tip" and env then
        env.suppress_trad_tip = true
    end
    if context:get_option(opt_name) == target_bool then
        context:set_option(opt_name, not target_bool)
    end
    context:set_option(opt_name, target_bool)
    if opt_name == "trad_tip" and env then
        env.suppress_trad_tip = prev_suppress_trad_tip
    end
    if opt_name == "en_case_tip" then
        notify_windows_osd(target_bool and "EN" or "en", env)
    elseif opt_name == "de_case_tip" then
        notify_windows_osd(target_bool and "DE" or "de", env)
    elseif opt_name == "trad_tip" then
        notify_windows_osd(target_bool and "繁" or "简", env)
    end
end

-- 静默同步当前会话的 traditionalization 至跨应用全局状态（不弹窗）
local function sync_traditional_state(context, env)
    if global_traditional == nil then
        return
    end
    if context:get_option("traditionalization") ~= global_traditional then
        env.suppress_trad_sync = true
        context:set_option("traditionalization", global_traditional)
        env.suppress_trad_sync = false
        if context:is_composing() and context.refresh_non_confirmed_composition then
            context:refresh_non_confirmed_composition()
        end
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
M._reset_global_state = function()
    global_traditional = nil
end
M._get_global_state = function()
    return global_traditional
end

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
        -- Weasel TSF (KeyEvent.cpp) 已将 VK_CAPITAL 的 LOCK_MASK 反转回 pre-toggle，
        -- 与 macOS 鼠须管一致，因此双端 auto 均为 false
        env.caps_post_toggle = false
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
    env.suppress_trad_sync = false
    env.suppress_trad_tip = false
    env.win_osd_visible = false
    env.win_osd_shown_ms = 0
    env.seen_key_event = false
    env.init_ms = now_ms(env)

    local context = env.engine.context
    env.option_notifier = context.option_update_notifier:connect(function(ctx, name)
        local is_startup = (not env.seen_key_event) and ((now_ms(env) - env.init_ms) < 120)
        if name == "ascii_mode" then
            local is_ascii = ctx:get_option("ascii_mode")
            if is_ascii and (env.pending_caps_en_popup or env.pending_shift_caps_en_popup) then
                env.pending_caps_en_popup = false
                env.pending_shift_caps_en_popup = false
                show_tip(ctx, "en_case_tip", true, env)
            elseif is_ascii then
                if not env.suppress_ascii_osd and not is_startup then
                    show_tip(ctx, "en_case_tip", false, env)
                end
            elseif not is_ascii then
                env.pending_caps_en_popup = false
                env.pending_shift_caps_en_popup = false
                env.entered_ascii_via_caps = false
                -- 切回中文时一并复位 german_keys，避免后续按 Shift/CapsLock 切英文时“幽灵复活”德文态
                if ctx:get_option("german_keys") then
                    ctx:set_option("german_keys", false)
                end
                -- 与跨应用全局简繁状态对齐后，直接弹出当前「简」或「繁」状态胶囊（替代「中」）
                sync_traditional_state(ctx, env)
                if not env.suppress_ascii_osd and not is_startup then
                    show_tip(ctx, "trad_tip", ctx:get_option("traditionalization"), env)
                end
            end
        elseif name == "traditionalization" then
            if env.suppress_trad_sync or is_startup then
                return
            end
            local is_trad = ctx:get_option("traditionalization")
            global_traditional = is_trad
            -- 仅在中文态立即弹窗；英文 (en/EN) 或德文 (de/DE) 态静默切换，待切回中文时自然显示「简」/「繁」
            if not ctx:get_option("ascii_mode") then
                show_tip(ctx, "trad_tip", is_trad, env)
            end
        elseif name == "trad_tip" then
            if env.suppress_trad_tip or is_startup then
                return
            end
            -- 兼容从 F4 方案选单手动切换「简 / 繁」：同步底层逻辑开关与跨应用全局状态
            local is_trad = ctx:get_option("trad_tip")
            global_traditional = is_trad
            if ctx:get_option("traditionalization") ~= is_trad then
                env.suppress_trad_sync = true
                ctx:set_option("traditionalization", is_trad)
                env.suppress_trad_sync = false
                if ctx:is_composing() and ctx.refresh_non_confirmed_composition then
                    ctx:refresh_non_confirmed_composition()
                end
            end
            notify_windows_osd(is_trad and "繁" or "简", env)
        end
    end)

    -- 初始化跨应用全局简繁状态（首次记录当前状态，后续新会话静默同步）
    if global_traditional == nil then
        global_traditional = context:get_option("traditionalization") or false
    else
        sync_traditional_state(context, env)
    end

    -- 仅 Windows：一旦进入中文组词（候选窗即将弹出），立即隐藏状态胶囊防止重叠
    if (is_windows_platform() or env._on_windows_osd) and context.update_notifier then
        env.update_notifier = context.update_notifier:connect(function(ctx)
            if env.win_osd_visible and ctx:is_composing() then
                hide_windows_osd(env)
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

    -- 跨应用/会话静默同步简繁状态（保证切换到其他应用时首键或按 Control+, 均状态一致）
    sync_traditional_state(context, env)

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

    -- 2.4 仅 Windows：中文态按下可打印输入键（如字母）的瞬间立刻隐藏状态胶囊，避免与候选窗重叠
    if (is_windows_platform() or env._on_windows_osd) and env.win_osd_visible and (not is_rel) and (not context:get_option("ascii_mode")) then
        if kc >= 0x20 and kc <= 0x7e and not has_blocking_modifier(key) then
            hide_windows_osd(env)
        end
    end

    -- 2.45 按 Control+, 时若携带 CapsLock / NumLock 等额外锁键修饰位，规范化为纯 Control+comma 重注入，
    --      确保 key_binder 在任意状态（含大写 EN/DE、Windows NumLock 开启等）均可精准匹配
    if (not is_rel) and kc == KEY_COMMA and key:ctrl()
        and (not key:alt()) and (not key:shift()) and (not has_super_or_meta(key))
        and key.modifier ~= MASK_CONTROL and KeyEvent then
        env.reinjecting = true
        local handled = engine:process_key(KeyEvent(KEY_COMMA, MASK_CONTROL))
        env.reinjecting = false
        return handled and kAccepted or kRejected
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
    env.suppress_trad_sync = false
    env.suppress_trad_tip = false
    env.win_osd_visible = false
    env.win_osd_shown_ms = 0
    env.seen_key_event = false
end

return M
