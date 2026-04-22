@echo off
setlocal EnableDelayedExpansion

title SOCPlug - Setup Completo v3

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo  [ERRO] Execute como ADMINISTRADOR.
    echo  Botao direito no .bat - Executar como administrador
    pause
    exit /b 1
)

set LOG=%~dp0socplug_setup.log
set JNLP_NOME=SocPlug.jnlp
set ERROS=0
set JP2_EXE=
set JAVAWS_EXE=
set JNLP_PATH=

echo. > "%LOG%"
call :log "===== SOCPlug Setup v3 - %DATE% %TIME% ====="

cls
echo.
echo  ================================================================
echo   SOCPlug - Instalacao e Correcao Automatica v3
echo  ================================================================
echo   Log: %LOG%
echo  ================================================================
echo.

:: ============================================================
::  ETAPA 1 - Sincronizar horario
:: ============================================================
call :header "ETAPA 1/7" "Sincronizando horario do sistema (NTP Brasil)"

net stop w32time >nul 2>&1
net start w32time >nul 2>&1
w32tm /config /manualpeerlist:"a.ntp.br b.ntp.br c.ntp.br" /syncfromflags:manual /reliable:YES /update >nul 2>&1
w32tm /resync /force >nul 2>&1
if %errorlevel%==0 (
    call :ok "Horario sincronizado com NTP Brasil."
) else (
    call :warn "Sincronizacao de horario falhou. Continue assim mesmo."
)

:: ============================================================
::  ETAPA 2 - Verificar Java 8 e localizar jp2launcher.exe
:: ============================================================
call :header "ETAPA 2/7" "Localizando Java 8 e jp2launcher.exe"

:: Busca jp2launcher.exe em todos os JREs 1.8 instalados
for %%d in ("%ProgramFiles%\Java" "%ProgramFiles(x86)%\Java") do (
    if exist "%%~d\" (
        for /d %%j in ("%%~d\jre1.8*") do (
            if exist "%%j\bin\jp2launcher.exe" (
                set JP2_EXE=%%j\bin\jp2launcher.exe
                call :log "jp2launcher encontrado: %%j\bin\jp2launcher.exe"
            )
            if exist "%%j\bin\javaws.exe" (
                set JAVAWS_EXE=%%j\bin\javaws.exe
            )
        )
    )
)

:: Busca tambem no Common Files (caminho do seu PC)
for %%d in (
    "%ProgramFiles%\Common Files\Oracle\Java\java8path"
    "%ProgramFiles(x86)%\Common Files\Oracle\Java\java8path"
) do (
    if exist "%%~d\jp2launcher.exe" set JP2_EXE=%%~d\jp2launcher.exe
    if exist "%%~d\javaws.exe"      set JAVAWS_EXE=%%~d\javaws.exe
)

if not "%JP2_EXE%"=="" (
    call :ok "jp2launcher.exe: %JP2_EXE%"
) else (
    call :fail "jp2launcher.exe nao encontrado. Java 8 pode nao estar instalado."
    call :info "Instalando Java 8 via Chocolatey..."

    choco --version >nul 2>&1
    if !errorlevel! neq 0 (
        call :info "Instalando Chocolatey..."
        powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-ExecutionPolicy Bypass -Scope Process -Force; [System.Net.ServicePointManager]::SecurityProtocol=[System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))" >nul 2>&1
        set "PATH=%PATH%;%ALLUSERSPROFILE%\chocolatey\bin"
    )

    choco install jre8 --version 8.0.251 -y --force --ignore-checksums >nul 2>&1

    :: Re-busca apos instalacao
    for %%d in ("%ProgramFiles%\Java" "%ProgramFiles(x86)%\Java") do (
        for /d %%j in ("%%~d\jre1.8*") do (
            if exist "%%j\bin\jp2launcher.exe" set JP2_EXE=%%j\bin\jp2launcher.exe
            if exist "%%j\bin\javaws.exe"      set JAVAWS_EXE=%%j\bin\javaws.exe
        )
    )

    if not "!JP2_EXE!"=="" (
        call :ok "Java 8 instalado. jp2launcher: !JP2_EXE!"
    ) else (
        call :fail "Nao foi possivel instalar Java 8 automaticamente."
        call :info "ACAO: Baixe e instale o JRE 8 em https://www.java.com/pt-BR/download/"
        set ERROS=1
    )
)

:: ============================================================
::  ETAPA 3 - Corrigir associacao .jnlp (THE KEY FIX)
:: ============================================================
call :header "ETAPA 3/7" "Corrigindo associacao .jnlp -> jp2launcher.exe -securejws"

if "%JP2_EXE%"=="" (
    call :warn "jp2launcher nao disponivel. Pulando associacao."
    goto :pular_assoc
)

:: Remove associacoes antigas incorretas
reg delete "HKCR\.jnlp" /f >nul 2>&1
reg delete "HKCR\JNLPFile" /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Classes\.jnlp" /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Classes\JNLPFile" /f >nul 2>&1
reg delete "HKLM\SOFTWARE\WOW6432Node\Classes\.jnlp" /f >nul 2>&1
reg delete "HKLM\SOFTWARE\WOW6432Node\Classes\JNLPFile" /f >nul 2>&1

:: Registra a associacao CORRETA com jp2launcher.exe -securejws
reg add "HKCR\.jnlp"                                    /ve /d "JNLPFile"       /f >nul 2>&1
reg add "HKCR\.jnlp"                                    /v "Content Type" /d "application/x-java-jnlp-file" /f >nul 2>&1
reg add "HKCR\JNLPFile"                                 /ve /d "Java Web Start" /f >nul 2>&1
reg add "HKCR\JNLPFile\shell\open\command"              /ve /d "\"%JP2_EXE%\" -securejws \"%%1\"" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Classes\.jnlp"                   /ve /d "JNLPFile"       /f >nul 2>&1
reg add "HKLM\SOFTWARE\Classes\JNLPFile\shell\open\command" /ve /d "\"%JP2_EXE%\" -securejws \"%%1\"" /f >nul 2>&1
reg add "HKLM\SOFTWARE\WOW6432Node\Classes\.jnlp"       /ve /d "JNLPFile"       /f >nul 2>&1
reg add "HKLM\SOFTWARE\WOW6432Node\Classes\JNLPFile\shell\open\command" /ve /d "\"%JP2_EXE%\" -securejws \"%%1\"" /f >nul 2>&1

:: Adiciona também o PATH do java8path para o sistema
for %%d in (
    "%ProgramFiles%\Common Files\Oracle\Java\java8path"
    "%ProgramFiles(x86)%\Common Files\Oracle\Java\java8path"
) do (
    if exist "%%~d\" (
        reg add "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v "Path" /t REG_EXPAND_SZ /d "%%~d;%PATH%" /f >nul 2>&1
    )
)

call :ok "Associacao .jnlp corrigida: jp2launcher.exe -securejws"

:: Verifica resultado
for /f "tokens=*" %%r in ('ftype JNLPFile 2^>nul') do (
    call :info "Verificacao: %%r"
)

:pular_assoc

:: ============================================================
::  ETAPA 4 - Limpar cache Java corrompido
:: ============================================================
call :header "ETAPA 4/7" "Limpando cache Java (entradas corrompidas)"

if not "%JAVAWS_EXE%"=="" (
    "%JAVAWS_EXE%" -uninstall >nul 2>&1
    call :ok "Cache Java limpo via javaws."
) else (
    set JAVA_CACHE=%APPDATA%\LocalLow\Sun\Java\Deployment\cache
    if exist "!JAVA_CACHE!" (
        rd /s /q "!JAVA_CACHE!" >nul 2>&1
        mkdir "!JAVA_CACHE!" >nul 2>&1
        call :ok "Cache Java limpo manualmente."
    ) else (
        call :info "Cache Java nao encontrado. OK."
    )
)

:: ============================================================
::  ETAPA 5 - Configurar seguranca Java para todos os perfis
:: ============================================================
call :header "ETAPA 5/7" "Configurando seguranca Java (todos os usuarios)"

set JAVA_EXCEPTIONS=https://localhost:8181 https://localhost:8282 https://localhost:8383 https://localhost:8484

for /d %%u in ("C:\Users\*") do (
    set DEPLOY_DIR=%%u\.java\deployment
    set DEPLOY_PROPS=%%u\.java\deployment\deployment.properties
    if not exist "!DEPLOY_DIR!" mkdir "!DEPLOY_DIR!" >nul 2>&1
    if exist "!DEPLOY_PROPS!" (
        findstr /v /i "deployment.user.security.exception\|deployment.security.level\|deployment.javaws.autodownload" "!DEPLOY_PROPS!" > "%TEMP%\dp_tmp.txt" 2>nul
        move /y "%TEMP%\dp_tmp.txt" "!DEPLOY_PROPS!" >nul 2>&1
    )
    echo deployment.user.security.exception.sites=%JAVA_EXCEPTIONS%>> "!DEPLOY_PROPS!"
    echo deployment.security.level=MEDIUM>> "!DEPLOY_PROPS!"
    echo deployment.javaws.autodownload=NEVER>> "!DEPLOY_PROPS!"
)

call :ok "deployment.properties configurado para todos os usuarios."

:: ============================================================
::  ETAPA 6 - Firewall
:: ============================================================
call :header "ETAPA 6/7" "Configurando Firewall do Windows"

for %%n in (SOCPlug_8181 SOCPlug_8282 SOCPlug_8383 SOCPlug_8484 SOCPlug_8181_out SOCPlug_8282_out SOCPlug_8383_out SOCPlug_8484_out jp2launcher_in jp2launcher_out) do (
    netsh advfirewall firewall delete rule name="%%n" >nul 2>&1
)

netsh advfirewall firewall add rule name="SOCPlug_8181"     protocol=TCP dir=in  localport=8181 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8282"     protocol=TCP dir=in  localport=8282 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8383"     protocol=TCP dir=in  localport=8383 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8484"     protocol=TCP dir=in  localport=8484 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8181_out" protocol=TCP dir=out localport=8181 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8282_out" protocol=TCP dir=out localport=8282 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8383_out" protocol=TCP dir=out localport=8383 action=allow enable=yes >nul 2>&1
netsh advfirewall firewall add rule name="SOCPlug_8484_out" protocol=TCP dir=out localport=8484 action=allow enable=yes >nul 2>&1

if not "%JP2_EXE%"=="" (
    netsh advfirewall firewall add rule name="jp2launcher_in"  program="%JP2_EXE%" action=allow dir=in  enable=yes >nul 2>&1
    netsh advfirewall firewall add rule name="jp2launcher_out" program="%JP2_EXE%" action=allow dir=out enable=yes >nul 2>&1
    call :ok "Firewall liberado para portas 8181-8484 e jp2launcher.exe."
) else (
    call :ok "Firewall liberado para portas 8181-8484."
)

:: ============================================================
::  ETAPA 7 - Localizar e executar SocPlug.jnlp
:: ============================================================
call :header "ETAPA 7/7" "Localizando e executando SocPlug.jnlp"

:: Busca o JNLP em locais comuns
for %%d in (
    "%~dp0"
    "%USERPROFILE%\Downloads"
    "%USERPROFILE%\Desktop"
    "%PUBLIC%\Desktop"
    "%ProgramFiles%\SOCPlug"
    "%ProgramFiles(x86)%\SOCPlug"
    "C:\SOCPlug"
    "C:\SocPlug"
) do (
    if exist "%%~d\%JNLP_NOME%" set JNLP_PATH=%%~d\%JNLP_NOME%
)

if "%JNLP_PATH%"=="" (
    for /f "delims=" %%f in ('dir /s /b "%USERPROFILE%\%JNLP_NOME%" 2^>nul') do set JNLP_PATH=%%f
)

if not "%JNLP_PATH%"=="" (
    call :ok "SocPlug.jnlp encontrado: %JNLP_PATH%"

    if not "%JP2_EXE%"=="" (
        call :info "Executando: jp2launcher.exe -securejws SocPlug.jnlp"
        call :info "Aguarde a janela do SOCPlug abrir (ate 60 segundos)..."
        echo.

        start "" "%JP2_EXE%" -securejws "%JNLP_PATH%"

        :: Loop aguardando portas subirem
        set TENTATIVAS=0
        :aguarda_porta
        timeout /t 5 /nobreak >nul
        set /a TENTATIVAS+=1

        set PORTA_ATIVA=0
        for %%p in (8181 8282 8383 8484) do (
            netstat -ano | findstr ":%%p " | findstr "LISTENING" >nul 2>&1
            if !errorlevel!==0 set PORTA_ATIVA=1
        )

        if !PORTA_ATIVA!==1 (
            call :ok "SOCPlug respondendo nas portas WebSocket!"
            goto :teste_final
        )

        if !TENTATIVAS! lss 12 (
            echo  [INFO]  Aguardando... tentativa !TENTATIVAS!/12
            goto :aguarda_porta
        )

        call :warn "SOCPlug nao respondeu nas portas apos 60s."
        call :info "A janela do SOCPlug pode precisar de confirmacao manual."
        set ERROS=1
    ) else (
        call :fail "jp2launcher nao disponivel para executar o JNLP."
        set ERROS=1
    )
) else (
    call :warn "SocPlug.jnlp nao encontrado automaticamente."
    echo.
    echo  Informe o caminho completo do SocPlug.jnlp:
    set /p JNLP_MANUAL=  Caminho (ou ENTER para pular): 

    if not "!JNLP_MANUAL!"=="" (
        if exist "!JNLP_MANUAL!" (
            set JNLP_PATH=!JNLP_MANUAL!
            if not "%JP2_EXE%"=="" (
                start "" "%JP2_EXE%" -securejws "!JNLP_PATH!"
                call :info "JNLP iniciado. Aguarde a janela do SOCPlug."
            )
        ) else (
            call :fail "Arquivo nao encontrado: !JNLP_MANUAL!"
            set ERROS=1
        )
    ) else (
        call :warn "JNLP pulado. Execute manualmente apos o script."
    )
)

:teste_final

:: ============================================================
::  TESTE FINAL DE PORTAS
:: ============================================================
echo.
echo  ----------------------------------------------------------------
echo   TESTE FINAL - Portas WebSocket
echo  ----------------------------------------------------------------
echo.
timeout /t 2 /nobreak >nul

set PORTA_FINAL=0
for %%p in (8181 8282 8383 8484) do (
    netstat -ano | findstr ":%%p " | findstr "LISTENING" >nul 2>&1
    if !errorlevel!==0 (
        echo  [ATIVO]  wss://localhost:%%p - RESPONDENDO
        set PORTA_FINAL=1
    ) else (
        echo  [--]     porta %%p - inativa
    )
)

:: ============================================================
::  RESULTADO FINAL
:: ============================================================
echo.
echo  ================================================================
echo   RESULTADO FINAL
echo  ================================================================
echo.

if %ERROS%==0 (
    if %PORTA_FINAL%==1 (
        echo  [SUCESSO] SOCPlug funcionando! Abra o navegador e teste.
    ) else (
        echo  [QUASE]   Ambiente configurado corretamente.
        echo            Execute o SocPlug.jnlp e aguarde a janela abrir.
        echo            Depois recarregue a pagina do SOC.
    )
) else (
    echo  [ATENCAO] Alguns itens precisam de atencao manual.
    echo  Veja as mensagens acima ou o log: %LOG%
)

echo.
echo  ================================================================
echo   SE AINDA NAO FUNCIONAR - Passos manuais
echo  ================================================================
echo.
echo  1. Verifique a associacao .jnlp corrigida:
echo        assoc .jnlp
echo        ftype JNLPFile
echo     Deve mostrar jp2launcher.exe -securejws
echo.
echo  2. Clique duas vezes no SocPlug.jnlp e aceite qualquer aviso
echo     de seguranca do Java que aparecer.
echo.
echo  3. Apos a janela do SOCPlug abrir, acesse no navegador:
echo        https://localhost:8181
echo     Se aparecer aviso de certificado, clique em Avancar/Aceitar.
echo.
echo  4. Reinicie o computador e execute o SocPlug.jnlp novamente.
echo.
echo  Log: %LOG%
echo  ================================================================
echo.

set /p ABRIR=Abrir Gerenciador de Servicos? (S/N): 
if /i "%ABRIR%"=="S" start services.msc

echo.
echo  Pressione qualquer tecla para sair...
pause >nul
endlocal
exit /b 0

:: ============================================================
::  FUNCOES
:: ============================================================
:log
echo [%TIME%] %~1 >> "%LOG%"
exit /b

:header
echo.
echo  ----------------------------------------------------------------
echo   %~1 - %~2
echo  ----------------------------------------------------------------
call :log "=== %~1 - %~2 ==="
exit /b

:ok
echo  [OK]    %~1
call :log "[OK] %~1"
exit /b

:warn
echo  [AVISO] %~1
call :log "[AVISO] %~1"
exit /b

:fail
echo  [FALHA] %~1
call :log "[FALHA] %~1"
exit /b

:info
echo  [INFO]  %~1
call :log "[INFO] %~1"
exit /b
