@echo off
rem ========================================
rem WinWake - Windows Keep Awake System
rem Batch Launcher
rem ========================================

start "" powershell -ExecutionPolicy Bypass -File "%~dp0winwake.ps1"
