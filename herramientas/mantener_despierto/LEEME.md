# Mantener el PC despierto mientras Claude trabaja (Windows)

Esta instalación cambia `~/.claude/settings.json`. **El agente le pide permiso a su persona antes de hacerlo.**

## Instalación (una sola vez)

1. Copia los dos scripts a `~/.claude/hooks/`:
   ```bash
   mkdir -p ~/.claude/hooks ~/.claude/state
   cp herramientas/mantener_despierto/latido_despierto.sh herramientas/mantener_despierto/guardian_despierto.ps1 ~/.claude/hooks/
   ```
2. Agrega estos hooks a `~/.claude/settings.json`. Si el archivo ya tiene una clave `"hooks"`, únelos con lo que ya
   haya, sin borrar nada:
   ```json
   "hooks": {
     "UserPromptSubmit": [
       { "hooks": [ { "type": "command", "command": "bash \"$HOME/.claude/hooks/latido_despierto.sh\"", "async": true, "timeout": 30 } ] }
     ],
     "PreToolUse": [
       { "matcher": "*", "hooks": [ { "type": "command", "command": "bash \"$HOME/.claude/hooks/latido_despierto.sh\"", "async": true, "timeout": 30 } ] }
     ]
   }
   ```
   Los hooks necesitan Git Bash, que se instala con Git for Windows.
3. **Opcional: modo siempre encendido.** Con `touch ~/.claude/state/despierto_siempre` el guardián no se cierra nunca,
   y lo deja de hacer cuando se borra el archivo. Úsalo solo si la persona lo pide.

## Cómo funciona
- En cada mensaje y en cada herramienta, el hook toca `~/.claude/state/despierto_latido` y, si hace falta, arranca el
  guardián, que queda oculto.
- El guardián es una sola instancia, con el mutex `Local\ClaudeMantenerDespierto`. Cada 60 s llama a
  `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED)` y reescribe
  `~/.claude/state/despierto_guardian`.
- Se cierra solo cuando el latido tiene más de 90 min. Entonces vuelve a mandar el plan de energía normal.
- Pide la pantalla encendida (`ES_DISPLAY_REQUIRED`) porque en los portátiles con espera moderna (S0ix) apagar la
  pantalla duerme todo el equipo.

## Comprobación
```bash
find ~/.claude/state/despierto_guardian -mmin -3   # si imprime la ruta, el guardián está vivo
powercfg /requests                                  # debe aparecer powershell.exe en SYSTEM y DISPLAY
```

Una limitación: si el agente espera más de 90 min sin usar ninguna herramienta, el guardián se cierra. Para esas
esperas, usa el modo siempre encendido o haz una consulta corta de vez en cuando.
