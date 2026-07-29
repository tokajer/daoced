@echo off
rem === DAoC UI Editor - portabler Starter ===
rem Wechselt ins eigene Verzeichnis, damit data\, icons\, images\ gefunden
rem werden und settings.ini/log.txt hier geschrieben werden koennen.
cd /d "%~dp0"
start "" "%~dp0jre\bin\javaw.exe" -Xmx1024m -jar "%~dp0daoced.jar"
