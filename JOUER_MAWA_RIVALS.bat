@echo off
cd /d "%~dp0"
set "GODOT_EXE=C:\Users\HP VICTUS\.gemini\antigravity\brain\a6baca46-bdcb-482d-b072-fcd481ee6ecd\scratch\godot\Godot_v4.5.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [ERREUR] Godot 4.5.2 introuvable : "%GODOT_EXE%"
    pause
    exit /b 1
)
rem Premiere execution apres clone GitHub : genere le cache de classes Godot automatiquement
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
    "%GODOT_EXE%" --headless --import --path "%~dp0." >nul 2>&1
)
rem Enregistre silencieusement le protocole mawarivals:// pour l'utilisateur courant (zero admin requis)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\register_protocol.ps1" >nul 2>&1
if "%~1"=="" (
    start "" "%GODOT_EXE%" --path "%~dp0."
) else (
    start "" "%GODOT_EXE%" --path "%~dp0." -- "%~1"
)
