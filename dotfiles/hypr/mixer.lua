-- Mixer knobs. The board sends F13–F24 and Pause, which
-- the default keymap turns into the keysyms below.

local SCRIPT = "~/.config/hypr/mixer.sh"

local KEYS = {
  -- keysym               key         app        action
  { "XF86Tools",          --[[F13]]   "discord", "down" },
  { "XF86Launch5",        --[[F14]]   "discord", "up" },
  { "XF86TouchpadOn",     --[[F22]]   "discord", "mute" },
  { "XF86Launch6",        --[[F15]]   "spotify", "down" },
  { "XF86Launch7",        --[[F16]]   "spotify", "up" },
  { "XF86TouchpadOff",    --[[F23]]   "spotify", "playpause" },
  { "XF86Launch8",        --[[F17]]   "brave",   "down" },
  { "XF86Launch9",        --[[F18]]   "brave",   "up" },
  { "F24",                            "brave",   "playpause" },
  { "F19",                            "focused", "down" },
  { "XF86TouchpadToggle", --[[F21]]   "focused", "up" },
  { "Pause",              --[[Pause]] "focused", "pause_or_mute" },
}

for _, k in ipairs(KEYS) do
  hl.bind(k[1], hl.dsp.exec_cmd(SCRIPT .. " " .. k[2] .. " " .. k[3]), { locked = true })
end
