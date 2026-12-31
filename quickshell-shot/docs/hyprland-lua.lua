-- ============================================================================
-- QuickShell-Shot — Native Hyprland 0.57+ Lua Module
-- ============================================================================
-- Snippets for the standalone QuickShell-Shot shell:
--   quickshell -p ~/.config/quickshell/quickshell-shot/shell.qml
--
-- Load with:
--   dofile(os.getenv("HOME") .. "/.config/quickshell/quickshell-shot/docs/hyprland-lua.lua")
-- or copy the relevant blocks into your Hyprland Lua config.
-- ============================================================================

local home = os.getenv("HOME") or ""
local xdg_config = os.getenv("XDG_CONFIG_HOME")
if not xdg_config or xdg_config == "" then
    xdg_config = home .. "/.config"
end
local shell_path = xdg_config .. "/quickshell/quickshell-shot/shell.qml"
local ipc = 'quickshell ipc -p "' .. shell_path .. '" call shot '
local env_prefix = "QT_QPA_PLATFORM=wayland MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072"

local function shot_bind_global(key, shortcut_name, fallback_cmd, opts)
    pcall(hl.unbind, key)
    local dsp
    if hl.dsp and hl.dsp.global then
        dsp = hl.dsp.global("quickshell:" .. shortcut_name)
    else
        dsp = hl.dsp.exec_cmd(fallback_cmd)
    end
    if opts then
        hl.bind(key, dsp, opts)
    else
        hl.bind(key, dsp)
    end
end

-- --- Autostart (skipped when the standalone shell is already running) ---
hl.on("hyprland.start", function()
    hl.exec_cmd('pgrep -f "' .. shell_path .. '" >/dev/null || env ' .. env_prefix .. ' quickshell -p "' .. shell_path .. '"')
end)

-- --- Keybinds (zero-CLI GlobalShortcuts with IPC fallback) ---
shot_bind_global("Print",             "shot-region", ipc .. "open region")
shot_bind_global("SHIFT + Print",     "shot-screen", ipc .. "open screen")
shot_bind_global("SUPER + SHIFT + S", "shot-region", ipc .. "open region")
shot_bind_global("SUPER + SHIFT + C", "shot-picker", ipc .. "open picker")
shot_bind_global("SUPER + SHIFT + Q", "shot-qr",     ipc .. "open qr")

-- --- Layer rules (Hyprland 0.57+ snake_case fields) ---
if hl.layer_rule then
    hl.layer_rule({
        name = "qsua-shot-anim",
        match = { namespace = "^qsua-shot$" },
        no_anim = true,
    })

    hl.layer_rule({
        name = "qsua-shot-toast",
        match = { namespace = "^qsua-shot-toast$" },
        no_anim = true,
    })

    hl.layer_rule({
        name = "qsua-shot-pin",
        match = { namespace = "^qsua-shot-pin" },
        no_anim = true,
        blur = false,
        blur_popups = false,
        dim_around = false,
    })

    -- Optional privacy rules: kept active by default so the screenshot studio,
    -- pinned screenshots and toasts never leak into a shared screen.
    local showcase_rules = {
        hl.layer_rule({
            name = "qsua-shot-noshare",
            match = { namespace = "^qsua-shot$" },
            no_screen_share = true,
        }),
        hl.layer_rule({
            name = "qsua-shot-toast-noshare",
            match = { namespace = "^qsua-shot-toast$" },
            no_screen_share = true,
        }),
        hl.layer_rule({
            name = "qsua-shot-pin-noshare",
            match = { namespace = "^qsua-shot-pin" },
            no_screen_share = true,
        }),
    }

    -- Toggle with `_G.qsua_shot_video_showcase(true)` before recording an OBS
    -- showcase that should include the studio, and `false` afterwards.
    function _G.qsua_shot_video_showcase(enabled)
        local disable_privacy = enabled == true
        for _, rule in ipairs(showcase_rules or {}) do
            if rule and rule.set_enabled then
                rule:set_enabled(not disable_privacy)
            end
        end
    end
end
