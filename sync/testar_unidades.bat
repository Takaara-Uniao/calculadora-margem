@echo off
rem Envia agora as unidades dos produtos (principal e alternativas) e mostra o resultado.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync_unidades.ps1"
pause
