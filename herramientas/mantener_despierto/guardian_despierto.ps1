# Guardián que mantiene el equipo despierto mientras Claude Code trabaja.
# Lo arranca latido_despierto.sh (hooks UserPromptSubmit y PreToolUse de ~/.claude/settings.json).
#
# Este portátil usa el "modo de espera moderno" (S0ix): al apagarse la pantalla, Windows duerme el equipo entero.
# Por eso no basta ES_SYSTEM_REQUIRED: también se pide ES_DISPLAY_REQUIRED (pantalla encendida).
#
# Dos modos:
# - Normal: despierto mientras el latido tenga menos de $minutos minutos; luego se cierra solo.
# - Siempre: si existe ~/.claude/state/despierto_siempre, no se cierra nunca (se borra ese archivo cuando
#   la persona diga que el equipo ya puede apagarse).
$ErrorActionPreference = 'Stop'
$estado = Join-Path $env:USERPROFILE '.claude\state'
$latido = Join-Path $estado 'despierto_latido'
$siempre = Join-Path $estado 'despierto_siempre'
$vivo = Join-Path $estado 'despierto_guardian'
$minutos = 90  # cubre esperas largas de agentes y CI sin llamadas a herramientas

# Una sola instancia por sesión de Windows.
$mutex = New-Object System.Threading.Mutex($false, 'Local\ClaudeMantenerDespierto')
if (-not $mutex.WaitOne(0)) { exit 0 }

Add-Type -Namespace Claude -Name Energia -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);'
$ES_CONTINUOUS = [uint32]2147483648        # 0x80000000
$ES_SYSTEM_REQUIRED = [uint32]1            # 0x00000001
$ES_DISPLAY_REQUIRED = [uint32]2           # 0x00000002

try {
    while ($true) {
        if (-not (Test-Path $siempre)) {
            if (-not (Test-Path $latido)) { break }
            $edad = (Get-Date) - (Get-Item $latido).LastWriteTime
            if ($edad.TotalMinutes -gt $minutos) { break }
        }
        [Claude.Energia]::SetThreadExecutionState($ES_CONTINUOUS -bor $ES_SYSTEM_REQUIRED -bor $ES_DISPLAY_REQUIRED) | Out-Null
        Set-Content -Path $vivo -Value (Get-Date -Format o) -Encoding utf8
        Start-Sleep -Seconds 60
    }
}
finally {
    [Claude.Energia]::SetThreadExecutionState($ES_CONTINUOUS) | Out-Null
    Remove-Item $vivo -ErrorAction SilentlyContinue
    $mutex.ReleaseMutex()
}
