@echo off
rem Roda o envio uma vez, agora, e mostra o resultado na tela.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync_precos.ps1"
pause
