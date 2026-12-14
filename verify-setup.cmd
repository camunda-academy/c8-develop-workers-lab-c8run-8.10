@echo off
rem Camunda 8.10 training: verifies Java, Maven, dependency download, build and the connection to a
rem locally running Camunda 8 Run. Does not start C8 Run. Start it first.
rem Usage: double-click, or run  verify-setup.cmd  (add --no-pause to skip the final pause).
setlocal EnableExtensions DisableDelayedExpansion
set "HERE=%~dp0"
set "BADPATH=0"
if not "%HERE:!=%"=="%HERE%" set "BADPATH=1"
if not "%HERE:'=%"=="%HERE%" set "BADPATH=1"
if not "%HERE:&=%"=="%HERE%" set "BADPATH=1"
if "%BADPATH%"=="1" (
  echo The folder path contains one of the characters  ! ' ^&  which break the Maven wrapper.
  echo Move the project to a path without special characters, e.g. C:\camunda\project, and run this again.
  if /i not "%~1"=="--no-pause" pause
  exit /b 1
)
setlocal EnableDelayedExpansion
cd /d "%~dp0"

set "LOG=%~dp0verify-setup.log"
set "TMPOUT=%~dp0verify-setup.tmp"
set "FAILED=0"
set "JAR=target\worker-application-1.0.0.jar"

echo Camunda 8.10 setup check, %DATE% %TIME% > "%LOG%"
echo.
echo Camunda 8.10 setup check
echo ========================
echo Details are written to verify-setup.log
echo.

rem ---------------------------------------------------------------- 1 Java
echo [1/5] Java 21 or newer and JAVA_HOME
set "JV="
for /f "tokens=3" %%v in ('java -version 2^>^&1 ^| findstr /i /c:"version"') do if not defined JV set "JV=%%~v"
if not defined JV (
  call :fail "Java was not found. Install a JDK 21 or newer and open a NEW terminal window."
  set "JAVA_OK=0"
  goto :check2
)
for /f "delims=." %%a in ("!JV!") do set "JMAJ=%%a"
set "JAVA_OK=1"
if !JMAJ! LSS 21 set "JAVA_OK=0"
if "!JAVA_OK!"=="0" (
  call :fail "Java !JV! found. Java 21 or newer is needed."
  goto :check2
)
call :pass "Java !JV!"
if not defined JAVA_HOME (
  call :fail "JAVA_HOME is not set. Set it to your JDK folder and open a NEW terminal window."
  set "JAVA_OK=0"
  goto :check2
)
if not exist "%JAVA_HOME%\bin\java.exe" (
  call :fail "JAVA_HOME points to a folder without bin\java.exe: %JAVA_HOME%"
  set "JAVA_OK=0"
  goto :check2
)
"%JAVA_HOME%\bin\java.exe" -version > "%TMPOUT%" 2>&1
set "HV="
for /f "tokens=3" %%v in ('findstr /i /c:"version" "%TMPOUT%"') do if not defined HV set "HV=%%~v"
if not defined HV (
  call :fail "The Java in JAVA_HOME does not run: %JAVA_HOME%"
  set "JAVA_OK=0"
  goto :check2
)
for /f "delims=." %%a in ("!HV!") do set "HMAJ=%%a"
set "JH_OK=1"
if !HMAJ! LSS 21 set "JH_OK=0"
if "!JH_OK!"=="0" (
  call :fail "JAVA_HOME points to Java !HV!, but 21 or newer is needed: %JAVA_HOME%"
  set "JAVA_OK=0"
  goto :check2
)
call :pass "JAVA_HOME = %JAVA_HOME% (Java !HV!)"

rem ---------------------------------------------------------------- 2 Maven
:check2
echo.
echo [2/5] Maven (Maven wrapper, downloads Maven on first run)
set "MVN_OK=0"
if "%JAVA_OK%"=="0" (
  call :skip "Skipped, fix the Java check first."
  goto :check3
)
call "%~dp0mvnw.cmd" -B -v > "%TMPOUT%" 2>&1
set "RC=!ERRORLEVEL!"
type "%TMPOUT%" >> "%LOG%"
if not "!RC!"=="0" (
  call :fail "Maven could not start. Check your internet or proxy access to repo.maven.apache.org."
  call :tail
  goto :check3
)
for /f "delims=" %%m in ('findstr /b /c:"Apache Maven" "%TMPOUT%"') do set "MVNV=%%m"
call :pass "!MVNV!"
set "MVN_OK=1"

rem ---------------------------------------------------------------- 3 Build
:check3
echo.
echo [3/5] Dependencies and build (first run can take a few minutes)
set "BUILD_OK=0"
if "%MVN_OK%"=="0" (
  call :skip "Skipped, fix the Maven check first."
  goto :check4
)
call "%~dp0mvnw.cmd" -B clean verify >> "%LOG%" 2>&1
if errorlevel 1 (
  call :fail "Build failed. Dependencies could not be downloaded or the build broke."
  call :tail
  goto :check4
)
call :pass "Dependencies resolved, project built"
set "BUILD_OK=1"

rem ---------------------------------------------------------------- 4 C8 Run
:check4
echo.
echo [4/5] Camunda 8 Run 8.10 reachable on localhost:8080
set "C8_OK=0"
where curl.exe >nul 2>&1
if errorlevel 1 (
  call :fail "curl.exe not found (needs Windows 10 or newer)."
  goto :check5
)
curl.exe -s -S --max-time 10 http://localhost:8080/v2/topology > "%TMPOUT%" 2>> "%LOG%"
if errorlevel 1 (
  call :fail "Camunda 8 Run is not reachable. Start it, wait 1-3 minutes, then run this check again."
  goto :check5
)
type "%TMPOUT%" >> "%LOG%"
findstr /r /c:"gatewayVersion.:.8\.10\." "%TMPOUT%" >nul
if errorlevel 1 (
  call :fail "Something answers on port 8080 but it is not Camunda 8.10. Check your C8 Run version."
  goto :check5
)
call :pass "Cluster answers, gateway version 8.10.x"
set "C8_OK=1"

rem ---------------------------------------------------------------- 5 Round trip
:check5
echo.
echo [5/5] Round trip: deploy a test process, start it, let a worker complete it
if "%BUILD_OK%"=="0" (
  call :skip "Skipped, fix the build check first."
  goto :summary
)
if "%C8_OK%"=="0" (
  call :skip "Skipped, fix the Camunda 8 Run check first."
  goto :summary
)
java -jar "%JAR%" --spring.profiles.active=setup-check > "%TMPOUT%" 2>&1
set "RC=!ERRORLEVEL!"
type "%TMPOUT%" >> "%LOG%"
if not "!RC!"=="0" (
  call :fail "The test process did not run through."
  findstr /c:"SETUP-CHECK" "%TMPOUT%"
  call :tail
  goto :summary
)
call :pass "Process deployed, instance completed by the job worker"

rem ---------------------------------------------------------------- summary
:summary
echo.
echo ========================
if "%FAILED%"=="0" (
  echo ALL CHECKS PASSED. Your machine is ready for the training.
  echo ALL CHECKS PASSED >> "%LOG%"
) else (
  echo SOME CHECKS FAILED. See the hints above. If you cannot fix it, please
  echo contact your trainer before the training.
  echo SOME CHECKS FAILED >> "%LOG%"
)
del "%TMPOUT%" >nul 2>&1
echo.
if /i not "%~1"=="--no-pause" pause
exit /b %FAILED%

rem ---------------------------------------------------------------- helpers
:pass
echo   [PASS] %~1
echo [PASS] %~1 >> "%LOG%"
exit /b 0

:fail
set "FAILED=1"
echo   [FAIL] %~1
echo [FAIL] %~1 >> "%LOG%"
exit /b 0

:skip
echo   [SKIP] %~1
echo [SKIP] %~1 >> "%LOG%"
exit /b 0

:tail
echo   Last lines of the log:
set "C8LOG=%LOG%"
powershell -NoProfile -Command "Get-Content -LiteralPath $env:C8LOG -Tail 12 | ForEach-Object { '    ' + $_ }"
exit /b 0
