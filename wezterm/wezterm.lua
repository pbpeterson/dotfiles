local wezterm = require("wezterm")
local config = wezterm.config_builder()

config.unicode_version = 15

-- General
config.font_size = 18
config.font = wezterm.font_with_fallback({
	"JetBrainsMono Nerd Font",
	"Symbols Nerd Font Mono",
})

-- Window title font
config.window_frame = {
	font = wezterm.font_with_fallback({
		{ family = "JetBrainsMono Nerd Font", weight = "Bold" },
		"Symbols Nerd Font Mono",
	}),
	font_size = 18.0,
}

-- Theme: Dracula (official palette, same as kitty/kitty.conf; defined inline so
-- colors are exact/stable regardless of the WezTerm build).
config.color_schemes = {
	["Dracula Official"] = {
		background = "#282A36",
		foreground = "#F8F8F2",

		cursor_bg = "#F8F8F2",
		cursor_fg = "#282A36",
		cursor_border = "#F8F8F2",

		selection_bg = "#44475A",
		selection_fg = "#FFFFFF",

		ansi = {
			"#21222C", -- black
			"#FF5555", -- red
			"#50FA7B", -- green
			"#F1FA8C", -- yellow
			"#BD93F9", -- blue
			"#FF79C6", -- magenta
			"#8BE9FD", -- cyan
			"#F8F8F2", -- white
		},
		brights = {
			"#6272A4", -- bright black
			"#FF6E6E", -- bright red
			"#69FF94", -- bright green
			"#FFFFA5", -- bright yellow
			"#D6ACFF", -- bright blue
			"#FF92DF", -- bright magenta
			"#A4FFFF", -- bright cyan
			"#FFFFFF", -- bright white
		},
	},
}
config.color_scheme = "Dracula Official"

-- RESIZE not NONE: same look (no title bar), but with NONE macOS can't resize
-- the window at all -- maximize() on startup silently fails (wezterm #3299).
config.window_decorations = "RESIZE"
config.enable_tab_bar = false

-- Fill the screen with no fullscreen toggle and no animation: stays in the current
-- macOS Space (borderless, no native-fullscreen Space slide). Pre-size near-full so
-- the first painted frame is already screen-filling (no small-window flash), then
-- set_inner_size() to the exact screen pixels -- an instant resize, NOT the macOS
-- maximize animation. screens().active reports physical pixels; MENUBAR subtracts the
-- menu bar / notch so the bottom doesn't run off-screen. Alt+Enter still toggles true
-- fullscreen on demand.
config.native_macos_fullscreen_mode = false
config.initial_cols = 132
config.initial_rows = 40
wezterm.on("gui-startup", function(cmd)
	local screen = wezterm.gui.screens().active
	local args = cmd or {}
	args.position = { x = screen.x, y = screen.y, origin = "ScreenCoordinateSystem" }
	local _, _, window = wezterm.mux.spawn_window(args)
	local MENUBAR = 50 -- raise if bottom rows clip off-screen; lower to close a bottom gap
	window:gui_window():set_inner_size(screen.width, screen.height - MENUBAR)
end)
config.enable_kitty_graphics = true

-- Optional subtle polish (uncomment to enable):
-- config.window_background_opacity = 0.96
-- config.macos_window_background_blur = 20

-- Cursor
config.default_cursor_style = "SteadyBlock"
config.cursor_blink_rate = 0

-- Performance
config.front_end = "WebGpu"
config.webgpu_power_preference = "HighPerformance"
config.max_fps = 120 -- default 60; smoother scroll for fast TUI output (Claude Code)

-- Usability
config.warn_about_missing_glyphs = false
config.audible_bell = "Disabled"

-- Left Option = Meta (for tmux M- bindings); Right Option = dead keys (ç, accents)
config.send_composed_key_when_left_alt_is_pressed = false
config.send_composed_key_when_right_alt_is_pressed = true

return config
