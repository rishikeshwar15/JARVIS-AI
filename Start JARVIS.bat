@echo off
title JARVIS
cd /d "%~dp0"
where node >nul 2>&1
if errorlevel 1 (
  echo Node.js is not installed. Opening nodejs.org - install the LTS version, then double-click again.
  start https://nodejs.org
  pause
  exit /b 1
)
node -e "const net=require('net');const s=net.createServer();s.on('error',()=>process.exit(1));s.listen(5173,'127.0.0.1',()=>{s.close();process.exit(0)})" 
if errorlevel 1 (
  echo JARVIS is already running. Opening it in Chrome...
  start "" "http://localhost:5173"
  exit /b 0
)
echo Starting JARVIS brain + screen...
start "JARVIS server" /min cmd /c "node --max-old-space-size=4096 bridge\server.js"
timeout /t 2 /nobreak >nul
start "" "http://localhost:5173"
echo JARVIS is running. Keep this window open. Close it to stop JARVIS.
pause
