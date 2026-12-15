@echo off
rem Cria a tarefa do Windows que envia os pedidos do ERP a cada 30 minutos.
rem Clique com o botao direito > Executar como administrador
set "PASTA=%~dp0"
schtasks /Create /SC MINUTE /MO 30 /TN "CalculadoraMargem-Vendas" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"%PASTA%sync_vendas.ps1\"" /F
echo.
echo Tarefa criada. Veja o resultado no arquivo sync.log desta pasta.
pause
