@echo off
chcp 65001 >nul
title Tekstury z Gemini
python "%~dp0gemini.py" %*
pause
