-- ============================================================================
-- German Character Keys (ÄÖÜß) for Rime (librime-lua)
-- 兼容 macOS 鼠须管 (Squirrel) + Windows 小狼毫 (Weasel) + Linux Fcitx5/IBus-Rime
--
-- 德语输入四种模式（在 rime_ice.custom.yaml 的 german_keys/mode 四选一）：
--   1. shortcut（默认，组合键直出）：
--       - 任意状态（中/英/大写）按 Control + 四键直接输出德语字符，禁用双击 Control 弹窗：
--         Control + ' -> ä / Ä    Control + ; -> ö / Ö
--         Control + [ -> ü / Ü    Control + - -> ß / ẞ (U+1E9E)
--       - 加 Shift 切换大小写；英文大写态 EN（CapsLock 开启）遵循 Shift XOR CapsLock；
--         中文态（含从大写 EN 按 Shift 切回中文、物理 CapsLock 灯仍亮的情况）一律按逻辑小写处理
--       - 正在打中文拼音时触发：先保留原始拼音并与德语字符原子拼接上屏（如 gro + Ctrl+- -> groß）
--   2. popup（双击 Control 弹窗）：
--       - 任意状态（中/英/大写）双击 Control（左/右均可）弹出单页 8 项德语候选窗：
--         1 ä  2 ö  3 ü  4 ß  5 Ä  6 Ö  7 Ü  8 ẞ
--       - 正在打中文拼音时双击 Control：先保留原始拼音上屏，再立即弹窗
--       - 1–8 / 小键盘 KP_1–KP_8 / Space / Return / 鼠标点击上屏并无缝恢复原语言态
--       - Esc / BackSpace / 再次双击 Control 取消；按其他普通键自动关闭并透传按键
--   3. toggle（旧版切德文态四键映射，参照 german-character-keys）：
--       - [  -> ü / Ü    '  -> ä / Ä    ;  -> ö / Ö    -  -> ß / ẞ (U+1E9E)
--       - Shift XOR CapsLock 精确控制大小写反转；修饰组合键原样透传
--       - 任何非德文态双击 Control 保留拼音并切入德文态（弹 de/DE）；
--         德文态双击 Control 退出德语映射并保留英文态（弹 en/EN）
--   4. off（关闭德文）：
--       - 完全关闭德语快捷键、双击 Control 弹窗与德文态四键映射，仅保留简繁同步与状态弹窗协作
--
-- 状态弹窗与跨应用简繁协作（所有模式均生效）：
--   * 切回中文 → 直接显示当前「简」或「繁」（不再显示「中」）
--   * 中文按 CapsLock → 大写英文弹「EN」；再按 CapsLock 原生退回中文弹「简」/「繁」
--   * 小写英文 ↔ 大写英文（按 CapsLock）→「en」↔「EN」
--   * 小写德文 ↔ 大写德文（toggle 模式下按 CapsLock，保持德文态）→「de」↔「DE」
--   * Control+, 跨应用简繁同步：中文态即时弹窗，英/德文态静默切换并跨应用同步
-- ============================================================================

local kRejected = 0
local kAccepted = 1
local kNoop = 2

local KEY_SPACE       = 0x0020 -- ' '
local KEY_COMMA       = 0x002c -- ','
local KEY_1           = 0x0031 -- '1'
local KEY_8           = 0x0038 -- '8'
local KEY_ISO_LTAB    = 0xfe20 -- Shift+Tab (X11/macOS/Windows)
local KEY_BACKSPACE   = 0xff08
local KEY_TAB         = 0xff09
local KEY_RETURN      = 0xff0d
local KEY_ESCAPE      = 0xff1b
local KEY_LEFT        = 0xff51
local KEY_UP          = 0xff52
local KEY_RIGHT       = 0xff53
local KEY_DOWN        = 0xff54
local KEY_KP_ENTER    = 0xff8d
local KEY_KP_1        = 0xffb1
local KEY_KP_8        = 0xffb8
local KEY_SHIFT_L     = 0xffe1
local KEY_SHIFT_R     = 0xffe2
local KEY_CONTROL_L   = 0xffe3
local KEY_CONTROL_R   = 0xffe4
local KEY_CAPS_LOCK   = 0xffe5
local KEY_META_L      = 0xffe7
local KEY_META_R      = 0xffe8
local KEY_ALT_L       = 0xffe9
local KEY_ALT_R       = 0xffea
local KEY_SUPER_L     = 0xffeb
local KEY_SUPER_R     = 0xffec
local KEY_HYPER_L     = 0xffed
local KEY_HYPER_R     = 0xffee

local POPUP_OPTION          = "german_popup"
local POPUP_TAG             = "german_popup"
local POPUP_TRIGGER         = string.char(31) -- 0x1F 内部哨兵串，键盘无法直接键入
local DEFAULT_POPUP_PREEDIT = "·"
local POPUP_ITEMS           = { "ä", "ö", "ü", "ß", "Ä", "Ö", "Ü", "ẞ" }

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

local function is_pure_modifier_key(keycode)
    return keycode == KEY_SHIFT_L or keycode == KEY_SHIFT_R
        or keycode == KEY_ALT_L or keycode == KEY_ALT_R
        or keycode == KEY_SUPER_L or keycode == KEY_SUPER_R
        or keycode == KEY_META_L or keycode == KEY_META_R
        or keycode == KEY_HYPER_L or keycode == KEY_HYPER_R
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
    if env.german_mode ~= "toggle" then
        return false
    end
    return context:get_option("german_keys")
        and ((not env.only_in_ascii_mode) or context:get_option("ascii_mode"))
end

local function get_popup_selected_index(context, env)
    local comp = context.composition
    if comp and not comp:empty() then
        local seg = comp:back()
        if seg and type(seg.selected_index) == "number" then
            return seg.selected_index
        end
    end
    return env.popup_selected_index or 0
end

local function move_popup_selection(context, env, delta)
    local count = #POPUP_ITEMS
    local cur = get_popup_selected_index(context, env)
    local next_idx = (cur + delta) % count
    env.popup_selected_index = next_idx
    if context.highlight then
        context:highlight(next_idx)
    else
        local comp = context.composition
        if comp and not comp:empty() then
            local seg = comp:back()
            if seg then
                seg.selected_index = next_idx
            end
        end
    end
end

-- 静默复位弹窗逻辑状态并恢复触发前的 ascii_mode（不触发任何状态气泡、不破坏 entered_ascii_via_caps）
local function restore_popup_state(context, env)
    local restore_ascii = env.popup_restore_ascii
    env.popup_active = false
    env.popup_restore_ascii = false
    env.popup_selected_index = 0
    env.popup_shift_down = false
    env.popup_shift_dirty = false

    env.popup_transitioning = true
    if context:get_option(POPUP_OPTION) then
        context:set_option(POPUP_OPTION, false)
    end
    if restore_ascii and not context:get_option("ascii_mode") then
        context:set_option("ascii_mode", true)
    end
    env.popup_transitioning = false
    return restore_ascii
end

local function close_german_popup(context, env)
    if not env.popup_active then
        return false
    end
    local restore_ascii = env.popup_restore_ascii
    env.popup_active = false
    env.popup_restore_ascii = false
    env.popup_selected_index = 0
    env.popup_shift_down = false
    env.popup_shift_dirty = false

    env.popup_transitioning = true
    if context:get_option(POPUP_OPTION) then
        context:set_option(POPUP_OPTION, false)
    end
    if context:is_composing() then
        context:clear()
    end
    if restore_ascii and not context:get_option("ascii_mode") then
        context:set_option("ascii_mode", true)
    end
    env.popup_transitioning = false
    return restore_ascii
end

local function commit_popup_char(engine, context, env, ch)
    close_german_popup(context, env)
    if ch and ch ~= "" then
        engine:commit_text(ch)
    end
end

local function open_german_popup(engine, context, env)
    -- 若弹窗已打开，再次双击 Control 直接取消关闭
    if env.popup_active then
        close_german_popup(context, env)
        return
    end

    -- 正在打中文拼音时双击 Control：先保留原始拼音上屏，再弹窗
    if context:is_composing() then
        local raw_input = context.input
        if raw_input and raw_input ~= "" then
            engine:commit_text(raw_input)
        end
        context:clear()
    end

    -- Windows 端立即隐藏残余状态胶囊，避免与德语候选窗重叠
    hide_windows_osd(env)

    local was_ascii = context:get_option("ascii_mode")
    env.popup_restore_ascii = was_ascii
    env.popup_selected_index = 0
    env.popup_shift_down = false
    env.popup_shift_dirty = false
    env.popup_active = true

    env.popup_transitioning = true
    context:set_option(POPUP_OPTION, true)
    if was_ascii then
        context:set_option("ascii_mode", false)
    end
    context:push_input(POPUP_TRIGGER)
    env.popup_transitioning = false

    -- 兜底保护：若未挂载分词器/翻译器导致未产出菜单，立刻干净回滚，防止残留哨兵串
    if not context:has_menu() then
        close_german_popup(context, env)
    end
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

local function resolve_shortcut_char(key, context)
    if (not key:ctrl()) or key:alt() or has_super_or_meta(key) then
        return nil
    end
    local entry = KEY_MAP[key.keycode]
    if not entry then
        return nil
    end
    local shift_effective = entry.shifted or key:shift()
    -- 仅英文态（ascii_mode=true）遵循 Shift XOR CapsLock；
    -- 中文态（含从大写 EN 按 Shift 切回中文、物理 CapsLock 灯仍亮的情况）一律按逻辑小写处理。
    local effective_caps = context:get_option("ascii_mode") and key:caps()
    local is_upper = (effective_caps ~= shift_effective)
    return is_upper and entry.upper or entry.lower
end

local function commit_shortcut_char(engine, context, env, ch)
    hide_windows_osd(env)
    local output = ch
    if context:is_composing() then
        local raw_input = context.input
        context:clear()
        if raw_input and raw_input ~= "" then
            output = raw_input .. ch
        end
    end
    engine:commit_text(output)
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

M.POPUP_OPTION          = POPUP_OPTION
M.POPUP_TAG             = POPUP_TAG
M.POPUP_TRIGGER         = POPUP_TRIGGER
M.DEFAULT_POPUP_PREEDIT = DEFAULT_POPUP_PREEDIT
M.POPUP_ITEMS           = POPUP_ITEMS

M._resolve_mapped_char = resolve_mapped_char
M._resolve_shortcut_char = resolve_shortcut_char
M._reset_global_state = function()
    global_traditional = nil
end
M._get_global_state = function()
    return global_traditional
end

function M.init(env)
    local config = env.engine.schema.config

    local mode = config:get_string("german_keys/mode")
    if mode == "popup" then
        env.german_mode = "popup"
    elseif mode == "toggle" then
        env.german_mode = "toggle"
    elseif mode == "off" or mode == "false" or mode == "disabled" or mode == "none" then
        env.german_mode = "off"
    else
        env.german_mode = "shortcut"
    end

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

    -- 德语 8 项候选弹窗状态（仅 german_mode == "popup" 使用）
    env.popup_active = false
    env.popup_restore_ascii = false
    env.popup_transitioning = false
    env.popup_selected_index = 0
    env.popup_shift_down = false
    env.popup_shift_dirty = false

    local context = env.engine.context
    env.option_notifier = context.option_update_notifier:connect(function(ctx, name)
        local is_startup = (not env.seen_key_event) and ((now_ms(env) - env.init_ms) < 120)
        if name == "ascii_mode" then
            if env.popup_transitioning then
                return
            end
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

    -- 监听上下文更新：
    --   1. 双端：若德语弹窗经由鼠标选字、点窗外失焦等外部方式关闭，立刻自动复位并恢复原 ascii_mode
    --   2. 仅 Windows：一旦进入中文组词（候选窗即将弹出），立即隐藏状态胶囊防止重叠
    if context.update_notifier then
        env.update_notifier = context.update_notifier:connect(function(ctx)
            if env.popup_active and (not env.popup_transitioning) then
                if (not ctx:is_composing()) or (ctx.input ~= POPUP_TRIGGER) then
                    restore_popup_state(ctx, env)
                end
            end
            if (is_windows_platform() or env._on_windows_osd) and env.win_osd_visible and ctx:is_composing() then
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

    -- 1. 双击 Control 检测（兼容左/右 Control，防止 Ctrl+C 等组合键与长按重复误触；仅 popup / toggle 模式启用）
    if is_control_key(kc) then
        if env.caps_shift_down and not is_rel then
            env.caps_shift_dirty = true
        end
        if env.popup_shift_down and not is_rel then
            env.popup_shift_dirty = true
        end
        if env.german_mode ~= "popup" and env.german_mode ~= "toggle" then
            return kNoop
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
                    if env.german_mode == "popup" then
                        open_german_popup(engine, context, env)
                    else
                        env.bypass_caps_in_chinese = false
                        toggle_german_mode(engine, context, env, key:caps())
                    end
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

    -- 1.2 德语 8 项候选弹窗激活时的按键接管（位于 ascii_composer 之前，兼容 CapsLock/NumLock）
    if env.popup_active then
        -- 单独轻按左 Shift：按下时暂不关闭（保留 Shift+Tab 导航），释放时先关弹窗再按原态切换中英
        if is_switch_shift_key(kc, env) then
            if not is_rel then
                env.popup_shift_down = true
                env.popup_shift_dirty = has_blocking_modifier(key)
                return kNoop
            elseif env.popup_shift_down then
                local clean_tap = not env.popup_shift_dirty
                env.popup_shift_down = false
                env.popup_shift_dirty = false
                if clean_tap then
                    local was_ascii = close_german_popup(context, env)
                    if was_ascii and key:caps() then
                        env.bypass_caps_in_chinese = true
                        context:set_option("ascii_mode", false)
                        return kAccepted
                    end
                end
                return kNoop
            else
                return kNoop
            end
        end

        -- 其余纯修饰键（右 Shift / Alt / Super / Meta / Hyper）：不打断弹窗
        if is_pure_modifier_key(kc) then
            if not is_rel and env.popup_shift_down then
                env.popup_shift_dirty = true
            end
            return kNoop
        end

        -- 忽略弹窗期间其他键的释放事件
        if is_rel then
            return kNoop
        end

        if env.popup_shift_down then
            env.popup_shift_dirty = true
        end

        -- 1–8 / 小键盘 KP_1–KP_8 直接选字上屏（忽略 CapsLock / NumLock，排除 Shift/Ctrl/Alt/Cmd）
        if (not key:shift()) and (not has_blocking_modifier(key)) then
            if kc >= KEY_1 and kc <= KEY_8 then
                commit_popup_char(engine, context, env, POPUP_ITEMS[kc - KEY_1 + 1])
                return kAccepted
            elseif kc >= KEY_KP_1 and kc <= KEY_KP_8 then
                commit_popup_char(engine, context, env, POPUP_ITEMS[kc - KEY_KP_1 + 1])
                return kAccepted
            end
        end

        -- Space / Return / KP_Enter：上屏当前高亮候选（默认第 1 项 ä），严防上屏内部哨兵串
        if (kc == KEY_SPACE or kc == KEY_RETURN or kc == KEY_KP_ENTER) and (not has_blocking_modifier(key)) then
            local idx = get_popup_selected_index(context, env)
            commit_popup_char(engine, context, env, POPUP_ITEMS[idx + 1] or POPUP_ITEMS[1])
            return kAccepted
        end

        -- Escape / BackSpace：取消弹窗，不上屏任何字符
        if (kc == KEY_ESCAPE or kc == KEY_BACKSPACE) and (not has_blocking_modifier(key)) then
            close_german_popup(context, env)
            return kAccepted
        end

        -- 方向键 / Tab / Shift+Tab：在 8 项间循环切换高亮
        if not has_blocking_modifier(key) then
            if kc == KEY_LEFT or kc == KEY_UP or kc == KEY_ISO_LTAB or (kc == KEY_TAB and key:shift()) then
                move_popup_selection(context, env, -1)
                return kAccepted
            elseif kc == KEY_RIGHT or kc == KEY_DOWN or (kc == KEY_TAB and not key:shift()) then
                move_popup_selection(context, env, 1)
                return kAccepted
            end
        end

        -- 其余按键（字母、标点、9/0、CapsLock、Control+,、Cmd+C 等）：自动关闭弹窗、静默恢复原态并放行后续流程
        close_german_popup(context, env)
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

    -- 2.46 快捷键直出模式（mode: shortcut，默认）：Control + ' / ; / [ / - 直接输出 ä/ö/ü/ß，加 Shift 输出 Ä/Ö/Ü/ẞ
    --      置于 2.5 之前，确保中文态（含从大写 EN 按 Shift 切回中文态）直接命中且按逻辑小写输出
    if env.german_mode == "shortcut" and (not is_rel) then
        local shortcut_ch = resolve_shortcut_char(key, context)
        if shortcut_ch then
            commit_shortcut_char(engine, context, env, shortcut_ch)
            return kAccepted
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
            elseif key:shift() and not has_blocking_modifier(key) and kc >= 0x61 and kc <= 0x7a then
                clean_kc = kc - 0x20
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
    env.popup_active = false
    env.popup_restore_ascii = false
    env.popup_transitioning = false
    env.popup_selected_index = 0
    env.popup_shift_down = false
    env.popup_shift_dirty = false
end

return M
