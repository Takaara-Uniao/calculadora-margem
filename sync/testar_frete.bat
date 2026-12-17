@echo off
rem Envia o frete por cliente agora e mostra o resultado.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync_frete.ps1"
pause
