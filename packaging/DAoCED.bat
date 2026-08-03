@echo off
rem === DAoC UI Editor - portable launcher ===
rem Changes into its own directory so that data\, icons\, images\ are found and
rem settings.ini/log.txt can be written here.
cd /d "%~dp0"
start "" "%~dp0jre\bin\javaw.exe" -Xmx1024m -jar "%~dp0daoced.jar"
