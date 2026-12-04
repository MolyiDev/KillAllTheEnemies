-- The two lists of bindings a player keeps (KeybindsCore): a keyboard and mouse's, and a pad's. A touch screen has
-- none: its buttons are on the screen. Sent over the wire (Settings.SetKeybind); never reused.
return table.freeze({
	PC = 0,
	Gamepad = 1,
})
