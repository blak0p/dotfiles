-- Spotify (transparente): opacidad con foco / sin foco
-- WM_CLASS reportado es "Spotify" (S mayúscula); match case-insensitive por si acaso
hl.window_rule({match = {class = "^[Ss]potify$"}, opacity = "0.90 0.85"})

-- Vesktop (Discord transparente): opacidad con foco / sin foco
hl.window_rule({match = {class = "^(vesktop)$"}, opacity = "0.94 0.94"})

-- Nautilus: integración visual con el shell, sin sacrificar legibilidad
hl.window_rule({match = {class = "^(org\\.gnome\\.Nautilus)$"}, opacity = "0.94 0.88"})
hl.window_rule({match = {class = "^(virt-manager)$"}, opacity = "1.0 1.0"})
hl.window_rule({name = "virt-manager", match = {class = "^(virt-manager)$"}, float = true, center = true, size = {1100, 750}})

-- Rockstar Games Launcher (Wine/XWayland): its windows open off-screen (negative or out-of-monitor x),
-- so float and center them. Matches the launcher and its sign-in window, not the game itself.
hl.window_rule({name = "rockstar-launcher", match = {class = "^(steam_proton)$", title = "^(Rockstar Games).*$"}, float = true, center = true})
