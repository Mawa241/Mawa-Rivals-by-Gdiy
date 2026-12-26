@echo off
cd /d "%~dp0"
set "GODOT_EXE=C:\Users\HP VICTUS\.gemini\antigravity\brain\a6baca46-bdcb-482d-b072-fcd481ee6ecd\scratch\godot\Godot_v4.5.2-stable_win64.exe"
if not exist "%GODOT_EXE%" (
    echo [ERREUR] Godot 4.5.2 introuvable : "%GODOT_EXE%"
    pause
    exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0." --position 30,60 --resolution 920x540
timeout /t 2 /nobreak >nul
start "" "%GODOT_EXE%" --path "%~dp0." --position 970,60 --resolution 920x540 -- --session-slot=p2
