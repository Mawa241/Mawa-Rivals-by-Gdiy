@echo off
title MAWA RIVALS - Mode Compatibilite Universelle (OpenGL 3 / Vieux PC)
cd /d "%~dp0"

echo ========================================================================
echo   MAWA RIVALS - LANCEMENT COMPATIBILITE UNIVERSELLE (OPENGL 3.3 / GLES3)
echo   Optimise pour ordinateurs anciens, GPU integres Intel HD et laptops.
echo ========================================================================

if exist "MawaRivals.exe" (
    start "" "MawaRivals.exe" --rendering-driver opengl3 --rendering-method gl_compatibility
    exit /b 0
)

set "GODOT_LOCAL=C:\Users\HP VICTUS\.gemini\antigravity\brain\a6baca46-bdcb-482d-b072-fcd481ee6ecd\scratch\godot\Godot_v4.5.2-stable_win64.exe"
if exist "%GODOT_LOCAL%" (
    start "" "%GODOT_LOCAL%" --path "%~dp0" --rendering-driver opengl3 --rendering-method gl_compatibility
    exit /b 0
)

where godot >nul 2>nul
if %ERRORLEVEL% EQU 0 (
    start "" godot --path "%~dp0" --rendering-driver opengl3 --rendering-method gl_compatibility
    exit /b 0
)

echo [ERREUR] Executable Godot ou MawaRivals.exe introuvable dans ce dossier.
pause
