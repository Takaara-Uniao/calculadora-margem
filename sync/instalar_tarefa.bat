@echo off
rem Cria a tarefa do Windows que roda o envio a cada 30 minutos.
rem 1) Copie esta pasta (sync) para o PC, ex.: C:\Venda\calculadora-sync
rem 2) Copie config.exemplo.json para config.local.json e preencha
rem 3) Clique com o botao direito neste arquivo > Executar como administrador
set "PASTA=%~dp0"
schtasks /Create /SC MINUTE /MO 30 /TN "CalculadoraMargem-Sync" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"%PASTA%sync_precos.ps1\"" /F
echo.
echo Tarefa criada. Para testar agora:  schtasks /Run /TN "CalculadoraMargem-Sync"
echo Veja o resultado no arquivo sync.log desta pasta.
pause
