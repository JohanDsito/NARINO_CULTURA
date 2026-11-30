#!/usr/bin/env bash
# Latido de Claude Code: refresca la marca de actividad y arranca el guardián si no está vivo.
# Lo llaman los hooks UserPromptSubmit y PreToolUse de ~/.claude/settings.json (async: no frena nada).
estado="$HOME/.claude/state"
mkdir -p "$estado"
touch "$estado/despierto_latido"
# El guardián reescribe despierto_guardian cada minuto; si tiene más de 3 minutos, no está corriendo.
if [ -z "$(find "$estado/despierto_guardian" -mmin -3 2>/dev/null)" ]; then
  guardian="$(cygpath -w "$HOME/.claude/hooks/guardian_despierto.ps1")"
  powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command \
    "Start-Process powershell.exe -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','$guardian'" \
    >/dev/null 2>&1
fi
exit 0
