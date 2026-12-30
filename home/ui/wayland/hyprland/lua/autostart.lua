-- Autostart processes

hl.on("hyprland.start", function()
	-- Hand the session env (WAYLAND_DISPLAY, HYPRLAND_INSTANCE_SIGNATURE, ...)
	-- to uwsm. Without it uwsm times out waiting and ends the session; since
	-- the 0.57 / systemd 262 / uwsm 0.27.2 update nothing else exports it.
	hl.exec_cmd("uwsm finalize")
	hl.exec_cmd("uwsm app -- waybar")
	-- In the tray, no window. vr-session (devices/desktop) relies on this.
	hl.exec_cmd("uwsm app -- steam -silent")
	-- The launcher and clipboard history start from launcher.lua
	-- (home/ui/wayland/launcher).
end)
