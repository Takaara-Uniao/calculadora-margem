@echo off
rem Envia os pedidos do ERP agora e mostra o resultado.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sync_vendas.ps1"
pause
