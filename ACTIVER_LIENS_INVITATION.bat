@echo off
title MAWA RIVALS - Activer les liens d'invitation (mawarivals://)
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\register_protocol.ps1"
echo.
if "%MAWA_NO_PAUSE%"=="" pause
