@echo off
title MAWA RIVALS — Console Admin & Observabilite
cd /d "%~dp0admin"
if not exist "node_modules" (
  echo Installation des dependances Admin...
  call npm install --no-audit --no-fund
)
echo Lancement du Command Center MAWA RIVALS sur http://127.0.0.1:5175 ...
start "" "http://127.0.0.1:5175/"
call npm run dev
