#!/usr/bin/env bash
# Per-app volume for the mixer knobs. Called by Hyprland binds (see mixer.lua).
# Usage: mixer.sh <app-name|focused> <up|down|mute|playpause|pause_or_mute>

target=${1:?usage: mixer.sh <app> <action>}
action=${2:?usage: mixer.sh <app> <action>}
STEP=2%
LOG=${XDG_RUNTIME_DIR:-/tmp}/mixer.log

log() { echo "$(date +%T) $target $action: $*" >>"$LOG"; }

# True if process $1 is process $2 or one of its descendants.
descends_from() {
  local p=$1 k
  while [[ $p =~ ^[0-9]+$ ]] && ((p > 1)); do
    [[ $p == "$2" ]] && return 0
    while read -r k p; do [[ $k == PPid: ]] && break; done 2>/dev/null <"/proc/$p/status" || return 1
  done
  return 1
}

# The focused window's process. Browsers and Electron apps play audio from a child of it.
focused_pid() { hyprctl activewindow -j | jq -r '.pid // 0'; }

# Media players (anything with MPRIS controls) as "bus-name pid" lines.
# Browsers register as e.g. org.mpris.MediaPlayer2.brave.instance201330.
list_players() {
  busctl --user list --no-pager | awk '$1 ~ /^org\.mpris\.MediaPlayer2\./ {print $1, $2}'
}

play_pause() {
  log "play/pause $1"
  busctl --user call "$1" /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player PlayPause
}

# Every app playing audio, as tab-separated "node-id  names  pid" lines, e.g.
# 87 Spotify spotify Spotify spotify 41234
# Names and pid come from the stream, or from the client that owns it when the
# stream lacks them (e.g. mpv inside Plezy only names its client).
list_streams() {
  pw-dump | jq -r '
    (map(select(.type == "PipeWire:Interface:Client")) | map({key: (.id | tostring), value: .info.props}) | from_entries) as $clients
    | .[] | select(.info.props."media.class" == "Stream/Output/Audio")
    | .info.props as $p | ($clients[($p."client.id" // 0) | tostring] // {}) as $c
    | [.id,
       ([$p."application.name", $p."application.process.binary", $c."application.name", $c."application.process.binary"] | map(. // "") | join(" ")),
       ($p."application.process.id" // $c."pipewire.sec.pid" // $c."application.process.id" // 0)]
    | @tsv'
}

target_streams() {
  local id name pid wpid
  if [[ $target == focused ]]; then
    wpid=$(focused_pid)
    while IFS=$'\t' read -r id _ pid; do
      descends_from "$pid" "$wpid" && echo "$id"
    done < <(list_streams)
  else
    while IFS=$'\t' read -r id name _; do
      [[ ${name,,} == *"$target"* ]] && echo "$id"
    done < <(list_streams)
  fi
}

playpause_target() {
  local player
  while read -r player _; do
    [[ $player == "org.mpris.MediaPlayer2.$target"* ]] && play_pause "$player"
  done < <(list_players)
}

# Play/pause the focused app if it is a media player. Fails if it is not.
pause_focused() {
  local wpid player pid found=1
  wpid=$(focused_pid)
  while read -r player pid; do
    descends_from "$pid" "$wpid" && play_pause "$player" && found=0
  done < <(list_players)
  return $found
}

adjust() {
  local ids id m
  mapfile -t ids < <(target_streams)
  if ((${#ids[@]} == 0)); then
    log "no matching app is playing audio"
    return
  fi
  log "$1 streams ${ids[*]}"
  case $1 in
    up)   for id in "${ids[@]}"; do wpctl set-volume -l 1.0 "$id" "$STEP+"; done ;;
    down) for id in "${ids[@]}"; do wpctl set-volume "$id" "$STEP-"; done ;;
    mute)
      # Apps with several streams: opposite command send to those out of sync
      if wpctl get-volume "${ids[0]}" | grep -q MUTED; then m=0; else m=1; fi
      for id in "${ids[@]}"; do wpctl set-mute "$id" "$m"; done
      ;;
  esac
}

case $action in
  up | down | mute) adjust "$action" ;;
  playpause)        playpause_target ;;
  pause_or_mute)    pause_focused || adjust mute ;;
  *)                log "unknown action"; exit 1 ;;
esac
