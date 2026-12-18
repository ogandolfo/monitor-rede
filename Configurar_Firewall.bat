@echo off
title Monitor de Rede - Liberar o painel para a rede local
cd /d "%~dp0"
echo Liberando o painel SOMENTE para aparelhos da sua rede local (celular no mesmo Wi-Fi).
echo O Windows vai pedir permissao de administrador.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\firewall.ps1" -Acao instalar
pause
