@echo off
title Monitor de Rede - Desinstalar
cd /d "%~dp0"
echo Isto vai parar o monitor, tirar ele da inicializacao do Windows
echo e apagar as regras de Firewall que ele criou.
echo (O historico e os arquivos continuam na pasta.)
echo.
pause
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\autostart.ps1" -Acao remover
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\firewall.ps1" -Acao remover
echo.
echo Pronto. Agora voce pode apagar a pasta do monitor.
pause
