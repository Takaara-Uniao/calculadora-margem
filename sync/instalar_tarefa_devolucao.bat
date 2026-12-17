@echo off
rem Cria a tarefa do Windows que atualiza a devolucao por cliente todo dia as 06:00.
rem Clique com o botao direito > Executar como administrador
set "PASTA=%~dp0"
schtasks /Create /SC DAILY /ST 06:00 /TN "CalculadoraMargem-Devolucao" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"%PASTA%sync_devolucao.ps1\"" /F
echo.
echo Tarefa criada. Veja o resultado no arquivo sync.log desta pasta.
pause
