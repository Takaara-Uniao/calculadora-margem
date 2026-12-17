@echo off
rem Envia a devolucao por cliente agora e mostra o resultado.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync_devolucao.ps1"
pause
