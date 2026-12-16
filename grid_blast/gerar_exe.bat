@echo off
rem ============================================================================
rem  GRID BLAST - gera o executavel do Windows (versao de PC)
rem ============================================================================
rem  Clique duas vezes neste arquivo. Ele:
rem    1. acha o Godot 3.6 (ou pergunta onde ele esta, so na primeira vez);
rem    2. confere se os modelos de exportacao do Godot 3.6 estao instalados;
rem    3. gera  grid_blast\exportado\GRID_BLAST.exe  (um arquivo so, com o
rem       jogo dentro: e so copiar e abrir).
rem
rem  A versao de PC abre direto (sem o ativador por serial) e em tela cheia.
rem  F11 ou Alt+Enter alternam tela cheia / janela. O APK da TV Box continua
rem  com o ativador, como sempre.
rem
rem  Preparar o Godot UMA vez:
rem    - Editor > Gerenciar modelos de exportacao > Baixar (Godot 3.6)
rem    - (opcional) icone do GRID BLAST no arquivo .exe: baixe o rcedit-x64.exe
rem      em https://github.com/electron/rcedit/releases e preencha em
rem      Editor > Configuracoes do Editor > Exportar > Windows > Rcedit.
rem      Sem ele o .exe funciona igual, so fica com o icone do Godot.
rem
rem  Para usar outro Godot, apague o arquivo godot_caminho.txt desta pasta.
rem ============================================================================
setlocal EnableExtensions EnableDelayedExpansion
title GRID BLAST - gerar EXE

set "PASTA=%~dp0"
set "PROJETO=%PASTA%godot"
set "SAIDA=%PASTA%exportado"
set "EXE=%SAIDA%\GRID_BLAST.exe"
set "LEMBRAR=%PASTA%godot_caminho.txt"
set "VERSAO=3.6"
set "MODELOS=%APPDATA%\Godot\templates\%VERSAO%.stable"
set "CONFIG=%APPDATA%\Godot\editor_settings-3.tres"
set "GODOT="

echo.
echo  GRID BLAST - gerar o executavel do Windows
echo  ==========================================
echo.

if not exist "%PROJETO%\project.godot" (
  echo  [ERRO] Nao achei o projeto em:
  echo         %PROJETO%
  echo  Deixe este arquivo .bat dentro da pasta grid_blast, ao lado da pasta godot.
  goto :fim_erro
)

rem ---- 1. achar o Godot --------------------------------------------------------
if exist "%LEMBRAR%" (
  set /p GODOT=<"%LEMBRAR%"
  if not exist "!GODOT!" set "GODOT="
)
if not defined GODOT call :procurar "%PASTA%"
if not defined GODOT call :procurar "%PASTA%.."
if not defined GODOT call :procurar "%USERPROFILE%\Desktop"
if not defined GODOT call :procurar "%USERPROFILE%\Downloads"
if not defined GODOT call :procurar "%USERPROFILE%\Documents"
if not defined GODOT call :procurar "C:\Godot"
if not defined GODOT call :procurar "%ProgramFiles%\Godot"
if not defined GODOT (
  echo  Nao achei o Godot %VERSAO% sozinho.
  echo  Arraste o arquivo do Godot ^(Godot_v%VERSAO%-stable_win64.exe^) para esta
  echo  janela e aperte Enter:
  set /p "GODOT=  > "
  set "GODOT=!GODOT:"=!"
)
if not exist "%GODOT%" (
  echo.
  echo  [ERRO] Arquivo do Godot nao encontrado: "%GODOT%"
  echo  Baixe o Godot %VERSAO% ^(Windows, 64 bits, Standard^) em https://godotengine.org/download/archive/3.6-stable/
  goto :fim_erro
)

rem prefere a versao "_console" do Godot: ela mostra as mensagens nesta janela
set "CONSOLE=%GODOT:.exe=_console.exe%"
if /i not "%GODOT:_console=%"=="%GODOT%" set "CONSOLE=%GODOT%"
if exist "%CONSOLE%" set "GODOT=%CONSOLE%"
> "%LEMBRAR%" echo %GODOT%
echo  Godot: %GODOT%

rem ---- 2. conferir os modelos de exportacao ---------------------------------------
if not exist "%MODELOS%\windows_64_release.exe" (
  echo.
  echo  [FALTA] Modelos de exportacao do Godot %VERSAO%.
  echo          Abra o Godot ^> Editor ^> Gerenciar modelos de exportacao ^> Baixar e instalar.
  echo.
  echo  Arrume o item acima e rode este arquivo de novo.
  goto :fim_erro
)
set "TEM_RCEDIT=0"
if exist "%CONFIG%" (
  findstr /r /c:"export/windows/rcedit = \"..*\"" "%CONFIG%" >nul && set "TEM_RCEDIT=1"
)
if "%TEM_RCEDIT%"=="0" (
  echo.
  echo  [AVISO] rcedit nao configurado: o .exe vai sair com o icone do Godot.
  echo          O jogo funciona igual. Para o icone do GRID BLAST, veja o
  echo          comeco deste arquivo .bat.
)

rem ---- 3. importar e exportar ------------------------------------------------------
if not exist "%SAIDA%" mkdir "%SAIDA%"
if exist "%EXE%" del /q "%EXE%"

echo.
echo  Gerando o executavel... na primeira vez pode levar 1 a 2 minutos.
call :godot --no-window --path "%PROJETO%" --export "Windows (PC)" "%EXE%"

if not exist "%EXE%" (
  echo.
  echo  [ERRO] O executavel nao foi gerado. Leia as mensagens acima.
  echo  Causa comum: modelos de exportacao de outra versao do Godot.
  goto :fim_erro
)

echo.
echo  ============================================================
echo   PRONTO. Executavel gerado em:
echo   %EXE%
echo  ============================================================
echo   E um arquivo so: copie para o PC e clique duas vezes.
echo   Para jogar com a mesa, ligue o PC no Wi-Fi GRIDBLAST.
echo.
start "" explorer /select,"%EXE%"
pause
exit /b 0

:fim_erro
echo.
pause
exit /b 1

rem ---- ajudantes ---------------------------------------------------------------
:procurar
if defined GODOT exit /b 0
if not exist "%~1" exit /b 0
for /f "delims=" %%F in ('dir /b /s /a-d "%~1\Godot_v%VERSAO%-stable_win64*.exe" 2^>nul') do (
  if not defined GODOT set "GODOT=%%F"
)
exit /b 0

:godot
if /i "%GODOT:_console=%"=="%GODOT%" (
  start "" /wait "%GODOT%" %*
) else (
  "%GODOT%" %*
)
exit /b %errorlevel%
