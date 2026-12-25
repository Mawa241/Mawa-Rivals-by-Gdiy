@echo off
title MAWA RIVALS - Admin Supabase Sync
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\admin_sync_env.ps1"
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if "%MAWA_NO_PAUSE%"=="" pause
exit /b %EXIT_CODE%
