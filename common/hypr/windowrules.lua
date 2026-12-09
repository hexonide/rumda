hl.window_rule({
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.window_rule({
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

hl.window_rule({
	name = "firefox-pip",
	match = {
		class = "^(org\\.mozilla\\.firefox)$",
		title = "^(Picture-in-Picture)$",
	},
	float = true,
	pin = true,
	size = "480 270",
	move = "(monitor_w-window_w-20) 20",
	border_size = 0,
	no_shadow = true,
})

hl.window_rule({
	match = { class = "feh" },
	float = true,
	center = true,
})

hl.window_rule({
	match = { class = "^com\\.jaoushingan\\.WaydroidHelper\\.KeyMapper.*$" },
	border_size = 1,
})
hl.window_rule({
	match = { class = "^com\\.jaoushingan\\.WaydroidHelper\\.KeyMapper.*$" },
	no_shadow = true,
})
hl.window_rule({
	match = { class = "^com\\.jaoushingan\\.WaydroidHelper\\.KeyMapper.*$" },
	rounding = 0,
})

hl.on("window.title", function(w)
    if not w then return end
    if w.class ~= "org.mozilla.firefox" then return end
    if w.title ~= "Extension: (Download Sorter) - Save as — Mozilla Firefox" then return end

    hl.dispatch(hl.dsp.window.float({ action = "set", window = w }))
    hl.dispatch(hl.dsp.window.resize({ x = 500, y = 500, window = w }))
    hl.dispatch(hl.dsp.window.center({ window = w }))
end)
