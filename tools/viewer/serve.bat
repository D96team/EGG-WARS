@echo off
REM Grip angle viewer - start local server and open in default browser.
REM The viewer loads knife.glb by relative path, so it must be served over
REM http:// (file:// will be blocked by the browser and the model won't load).
cd /d "%~dp0\..\.."
start "" "http://127.0.0.1:8765/grip_viewer.html"
python -m http.server 8765 --bind 127.0.0.1
