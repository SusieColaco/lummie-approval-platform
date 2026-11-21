@echo off
REM Instala (na primeira vez), atualiza e abre a interface web do LUMMIE Media Downloader.
REM Use "start.bat --lan" (ou start-celular.bat) para o modo celular.
cd /d "%~dp0"

REM prefere o launcher "py", que ignora o falso python da Microsoft Store
set "PY="
where py >nul 2>nul && set "PY=py -3"
if not defined PY ( where python >nul 2>nul && set "PY=python" )
if not defined PY (
  echo Python nao encontrado. Instale com: winget install Python.Python.3.12
  echo Depois feche esta janela e abra de novo.
  pause
  exit /b 1
)
%PY% -c "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)" >nul 2>nul
if errorlevel 1 (
  echo Precisa do Python 3.10 ou mais novo. Instale com: winget install Python.Python.3.12
  echo Depois feche esta janela e abra de novo.
  pause
  exit /b 1
)

where ffmpeg >nul 2>nul
if errorlevel 1 (
  echo ffmpeg nao encontrado. Instale com: winget install Gyan.FFmpeg
  echo Se voce acabou de instalar, reinicie o computador e abra de novo.
  pause
  exit /b 1
)

if exist .venv\Scripts\python.exe (
  .venv\Scripts\python.exe -c "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)" >nul 2>nul
  if errorlevel 1 ( rmdir /s /q .venv )
)
if not exist .venv ( %PY% -m venv .venv )
call .venv\Scripts\activate.bat

echo Instalando e atualizando os componentes. Pode demorar na primeira vez...
pip install -q -e ".[transcribe]"
if errorlevel 1 (
  echo Falha na instalacao. Confira a internet e tente de novo.
  pause
  exit /b 1
)
pip install -q -U "yt-dlp[default,deno]" || echo Aviso: nao consegui atualizar o yt-dlp. Seguindo com o que esta instalado.

lummie-dl --doctor --brief

lummie-dl-web %*
pause
