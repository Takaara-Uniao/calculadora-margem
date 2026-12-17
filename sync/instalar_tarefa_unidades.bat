@echo off
rem Cria a tarefa do Windows que atualiza as unidades dos produtos todo dia as 06:20.
rem Clique com o botao direito > Executar como administrador
set "PASTA=%~dp0"
schtasks /Create /SC DAILY /ST 06:20 /TN "CalculadoraMargem-Unidades" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"%PASTA%sync_unidades.ps1\"" /F
echo.
echo Tarefa criada. Veja o resultado no arquivo sync.log desta pasta.
pause
