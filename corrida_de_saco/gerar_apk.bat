@echo off
rem ============================================================================
rem  CORRIDA DE SACO - gera o APK para a TV Box (Windows)
rem ============================================================================
rem  Clique duas vezes neste arquivo. Ele:
rem    1. acha o Godot 3.6 (ou pergunta onde ele esta, so na primeira vez);
rem    2. confere se o Godot ja esta preparado para Android;
rem    3. gera  corrida_de_saco\exportado\corrida_de_saco.apk
rem
rem  Preparar o Godot UMA vez (veja o LEIAME, secao "Gerar o APK"):
rem    - Editor > Gerenciar modelos de exportacao > Baixar (Godot 3.6)
rem    - Android SDK (o jeito mais facil e instalar o Android Studio)
rem    - Editor > Configuracoes do Editor > Exportar > Android:
rem      preencher "Android Sdk Path" e "Debug Keystore" (veja o LEIAME)
rem
rem  Para usar outro Godot, apague o arquivo godot_caminho.txt desta pasta.
rem ============================================================================
setlocal EnableExtensions EnableDelayedExpansion
title CORRIDA DE SACO - gerar APK

set "PASTA=%~dp0"
set "PROJETO=%PASTA%godot"
set "SAIDA=%PASTA%exportado"
set "APK=%SAIDA%\corrida_de_saco.apk"
set "LEMBRAR=%PASTA%godot_caminho.txt"
set "VERSAO=3.6"
set "MODELOS=%APPDATA%\Godot\templates\%VERSAO%.stable"
set "CONFIG=%APPDATA%\Godot\editor_settings-3.tres"
set "GODOT="

echo.
echo  CORRIDA DE SACO - gerar APK para a TV Box
echo  =========================================
echo.

if not exist "%PROJETO%\project.godot" (
  echo  [ERRO] Nao achei o projeto em:
  echo         %PROJETO%
  echo  Deixe este arquivo .bat dentro da pasta corrida_de_saco, ao lado da pasta godot.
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

rem ---- 2. conferir a preparacao para Android --------------------------------------
set "FALTA=0"
if not exist "%MODELOS%\android_debug.apk" (
  echo.
  echo  [FALTA] Modelos de exportacao do Godot %VERSAO%.
  echo          Abra o Godot ^> Editor ^> Gerenciar modelos de exportacao ^> Baixar e instalar.
  set "FALTA=1"
)
if not exist "%CONFIG%" (
  echo.
  echo  [FALTA] Configuracoes do editor do Godot 3 ^(abra o Godot uma vez e feche^).
  set "FALTA=1"
) else (
  findstr /r /c:"export/android/android_sdk_path = \"..*\"" "%CONFIG%" >nul || (
    echo.
    echo  [FALTA] Caminho do Android SDK.
    echo          Godot ^> Editor ^> Configuracoes do Editor ^> Exportar ^> Android ^> Android SDK Path
    set "FALTA=1"
  )
  findstr /r /c:"export/android/debug_keystore = \"..*\"" "%CONFIG%" >nul || (
    echo.
    echo  [FALTA] Chave de depuracao ^(Debug Keystore^).
    echo          Veja no LEIAME como criar o debug.keystore e preencha em
    echo          Godot ^> Editor ^> Configuracoes do Editor ^> Exportar ^> Android ^> Debug Keystore
    set "FALTA=1"
  )
)
if "%FALTA%"=="1" (
  echo.
  echo  Arrume os itens acima e rode este arquivo de novo.
  goto :fim_erro
)

rem ---- 3. importar e exportar ------------------------------------------------------
if not exist "%SAIDA%" mkdir "%SAIDA%"
if exist "%APK%" del /q "%APK%"

echo.
echo  Gerando o APK... na primeira vez pode levar 1 a 2 minutos.
call :godot --no-window --path "%PROJETO%" --export-debug "Android (TV Box)" "%APK%"

if not exist "%APK%" (
  echo.
  echo  [ERRO] O APK nao foi gerado. Leia as mensagens acima.
  echo  Causas comuns: modelos de exportacao de outra versao do Godot,
  echo  Android SDK sem "build-tools" ou chave de depuracao nao configurada.
  goto :fim_erro
)

echo.
echo  ============================================================
echo   PRONTO!  APK gerado em:
echo   %APK%
echo  ============================================================
echo   Copie para um pen drive e instale na TV Box
echo   ^(ou: adb install -r "%APK%"^).
echo.
start "" explorer /select,"%APK%"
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
