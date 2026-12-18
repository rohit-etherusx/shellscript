hl.config({
    input = {
        kb_layout          = V.kbLayout,
        kb_variant         = V.kbVariant,
        numlock_by_default = false,
        repeat_delay       = 250,
        repeat_rate        = 35,
        focus_on_close     = 1,
        touchpad = {
            natural_scroll       = true,
            disable_while_typing = V.touchpadDisableTyping,
            scroll_factor        = V.touchpadScrollFactor,
        },
    },
    binds = {
        scroll_event_delay = 0,
    },
    gestures = {
        workspace_swipe_distance                 = 700,
        workspace_swipe_cancel_ratio             = 0.15,
        workspace_swipe_min_speed_to_force       = 5,
        workspace_swipe_direction_lock           = true,
        workspace_swipe_direction_lock_threshold = 10,
        workspace_swipe_create_new               = true,
    },
})

hl.gesture({ fingers = V.workSpaceSwipeFingers, direction = "horizontal", action = "workspace" })
-- Swipe up with the same fingers: workspace overview (Super+Tab does the same)
hl.gesture({ fingers = V.workSpaceSwipeFingers, direction = "up", action = {
    finish = function() hl.dispatch(hl.dsp.exec_cmd("qs -c shellscape ipc call drawers toggle overview")) end,
} })
