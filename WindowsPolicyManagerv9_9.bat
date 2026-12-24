@echo off
setlocal EnableExtensions DisableDelayedExpansion

:: ============================================================================
::  WINDOWS POLICY MANAGER v8 (ALL USERS EDITION)
::  Manages Microsoft Store, Desktop Wallpaper, Lock Screen, and USB Storage
::  Supports Interactive Menu + Silent CLI Automation + Backup & Audit Logging
:: ============================================================================

set "APP_VER=9.9"
set "WPM_PREFIX="
set "DATA_DIR=%ProgramData%\WindowsPolicyManager"
set "LOG_FILE=%DATA_DIR%\PolicyManager.log"
set "APP_DIR=%ProgramFiles%\WindowsPolicyManager"
set "WORK_DIR=%APP_DIR%\Work"
set "BACKUP_ROOT=%APP_DIR%\Backups"
set "TASK_NAME=WindowsPolicyManagerReapply"
set "SELF_FILE=%~f0"
set "LOCK_IMG=%~dp0lock.jpg"
set "DEFAULT_WALLPAPER=%SystemRoot%\Web\Wallpaper\Windows\img0.jpg"
set "LOCAL_IMG=%~dp0image.jpg"
set "SYS_WALL_DIR=%SystemRoot%\Web\Wallpaper\PolicyManager"

:: Handle /help before elevation so users can view CLI usage without UAC
if /i "%~1"=="/help" goto SHOW_CLI_HELP
if /i "%~1"=="-help" goto SHOW_CLI_HELP
if /i "%~1"=="--help" goto SHOW_CLI_HELP
if /i "%~1"=="/?" goto SHOW_CLI_HELP

:: Check for Administrator privileges and re-launch elevated if needed
fltmc >nul 2>&1
if not errorlevel 1 goto IS_ELEVATED
echo Requesting Administrator privileges...
set "SELF_PATH=%~f0"
set SELF_ARGS=%*
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { $a = @{ FilePath = $env:SELF_PATH; Verb = 'RunAs'; PassThru = $true }; if ($env:SELF_ARGS) { $a.ArgumentList = $env:SELF_ARGS; $a.Wait = $true }; $p = Start-Process @a -ErrorAction Stop; if ($env:SELF_ARGS) { exit $p.ExitCode } } catch { exit 1 }"
exit /b %errorlevel%

:IS_ELEVATED

:: Ensure data directory exists
if not exist "%DATA_DIR%" mkdir "%DATA_DIR%" >nul 2>&1

if not exist "%WORK_DIR%" mkdir "%WORK_DIR%" >nul 2>&1
if not exist "%WORK_DIR%\" (
    echo Error: Cannot create the protected work folder.
    exit /b 1
)

:: Detect Windows Edition once at startup
set "WIN_EDITION=Unknown"
for /f "delims=" %%E in ('powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { $k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop; $n = $k.ProductName; if ([int]$k.CurrentBuildNumber -ge 22000) { $n = $n -replace 'Windows 10','Windows 11' }; $n } catch { 'Unknown' }" 2^>nul') do set "WIN_EDITION=%%E"
set "APPLOCKER_SUPPORTED=0"
echo %WIN_EDITION% | findstr /i "Enterprise Education Server" >nul && set "APPLOCKER_SUPPORTED=1"

:: Route CLI arguments if provided (unattended automation mode)
if not "%~1"=="" goto CLI_DISPATCH

:: Menu colors (ANSI codes, Windows 10 and later)
set "ESC="
for /f %%a in ('echo prompt $E^| cmd') do set "ESC=%%a"
set "C_RESET=%ESC%[0m"
set "C_TITLE=%ESC%[1;96m"
set "C_LINE=%ESC%[94m"
set "C_HEAD=%ESC%[1;93m"
set "C_INFO=%ESC%[97m"
set "C_STORE=%ESC%[96m"
set "C_LOCK=%ESC%[95m"
set "C_SYS=%ESC%[92m"
set "C_RED=%ESC%[91m"
set "C_GREEN=%ESC%[92m"
set "C_EXIT=%ESC%[91m"

:MENU
cls
echo Checking current system policy statuses...
call :REFRESH_STATUS
set "C_BACKUP=%C_RED%"
if "%BACKUP_STATUS:~0,3%"=="SAV" set "C_BACKUP=%C_GREEN%"
set "C_STORE=%C_RED%"
if "%STORE_STATUS:~0,2%"=="UN" set "C_STORE=%C_GREEN%"
if "%STORE_STATUS:~0,3%"=="ALL" set "C_STORE=%C_GREEN%"
if "%STORE_STATUS:~0,3%"=="UNK" set "C_STORE=%C_HEAD%"
if "%STORE_STATUS:~0,3%"=="UNA" set "C_STORE=%C_HEAD%"
set "C_WALL=%C_RED%"
if "%WALL_STATUS:~0,2%"=="UN" set "C_WALL=%C_GREEN%"
if "%WALL_STATUS:~0,3%"=="ALL" set "C_WALL=%C_GREEN%"
if "%WALL_STATUS:~0,3%"=="UNK" set "C_WALL=%C_HEAD%"
if "%WALL_STATUS:~0,3%"=="UNA" set "C_WALL=%C_HEAD%"
set "C_LOCKSCR=%C_RED%"
if "%LOCKSCR_STATUS:~0,2%"=="UN" set "C_LOCKSCR=%C_GREEN%"
if "%LOCKSCR_STATUS:~0,3%"=="ALL" set "C_LOCKSCR=%C_GREEN%"
if "%LOCKSCR_STATUS:~0,3%"=="UNK" set "C_LOCKSCR=%C_HEAD%"
if "%LOCKSCR_STATUS:~0,3%"=="UNA" set "C_LOCKSCR=%C_HEAD%"
set "C_USB=%C_RED%"
if "%USB_STATUS:~0,2%"=="UN" set "C_USB=%C_GREEN%"
if "%USB_STATUS:~0,3%"=="ALL" set "C_USB=%C_GREEN%"
if "%USB_STATUS:~0,3%"=="UNK" set "C_USB=%C_HEAD%"
if "%USB_STATUS:~0,3%"=="UNA" set "C_USB=%C_HEAD%"

cls
echo %C_LINE%=========================================================%C_RESET%
echo %C_TITLE%      WINDOWS POLICY MANAGER v%APP_VER% (ALL USERS MODE)%C_RESET%
echo %C_INFO%             Developer GitHub: manispaces%C_RESET%
echo %C_LINE%=========================================================%C_RESET%
echo %C_INFO% OS Edition       : %WIN_EDITION%%C_RESET%
if "%APPLOCKER_SUPPORTED%"=="0" (
echo %C_HEAD% [!] Note         : Store registry policy may be ignored on this edition%C_RESET%
)
echo %C_LINE%---------------------------------------------------------%C_RESET%
echo %C_HEAD% CURRENT STATUS:%C_RESET%
echo %C_INFO%  - Microsoft Store : %C_STORE%%STORE_STATUS%%C_RESET%
echo %C_INFO%  - Wallpaper Policy: %C_WALL%%WALL_STATUS%%C_RESET%
echo %C_INFO%  - Lock Screen     : %C_LOCKSCR%%LOCKSCR_STATUS%%C_RESET%
echo %C_INFO%  - USB Storage     : %C_USB%%USB_STATUS%%C_RESET%
echo %C_INFO%  - Backup          : %C_BACKUP%%BACKUP_STATUS%%C_RESET%
echo %C_LINE%---------------------------------------------------------%C_RESET%
echo %C_HEAD%HOW TO USE: Type a number, press Enter, then Y to confirm.%C_RESET%
echo %C_INFO%  First save a backup ^(11^). Restart the PC after changes.%C_RESET%
echo %C_INFO%  image.jpg = wallpaper, lock.jpg = lock screen. Keep them beside this script.%C_RESET%
echo %C_LINE%---------------------------------------------------------%C_RESET%
echo %C_HEAD%STORE AND WALLPAPER ^(all users^)%C_RESET%
echo %C_STORE%   1. Block Store + lock wallpaper ^(image.jpg, else Windows default^)%C_RESET%
echo %C_STORE%   2. Unblock Store + allow wallpaper changes%C_RESET%
echo %C_STORE%   3. Block Microsoft Store%C_RESET%
echo %C_STORE%   4. Restore Microsoft Store%C_RESET%
echo %C_STORE%   6. Lock wallpaper only ^(image.jpg, else Windows default^)%C_RESET%
echo %C_STORE%   7. Unlock wallpaper%C_RESET%
echo.
echo %C_HEAD%LOCK SCREEN AND USB%C_RESET%
echo %C_LOCK%   8. Lock / unlock changing of the lock screen ^(switches each time^)%C_RESET%
echo %C_LOCK%  16. Set and lock lock.jpg as the lock screen picture%C_RESET%
echo %C_LOCK%  17. Remove that lock screen picture%C_RESET%
echo %C_LOCK%   9. Block / allow USB storage drives ^(switches each time^)%C_RESET%
echo.
echo %C_HEAD%CHECK, BACKUP AND SYSTEM%C_RESET%
echo %C_SYS%  10. Show all policy settings%C_RESET%
echo %C_SYS%  11. Save a backup%C_RESET%
echo %C_SYS%  15. Restore a backup%C_RESET%
echo %C_SYS%  12. Show last 20 log entries%C_RESET%
echo %C_SYS%  13. Refresh policies and desktop%C_RESET%
echo %C_SYS%  14. Restart PC ^(save your work first^)%C_RESET%
echo %C_SYS%  18. Reapply locked wallpaper at every startup%C_RESET%
echo %C_SYS%  19. Stop reapplying at startup%C_RESET%
echo %C_EXIT%   0. Exit%C_RESET%
echo %C_LINE%---------------------------------------------------------%C_RESET%
echo %C_LINE%=========================================================%C_RESET%
set "CHOICE="
set /p "CHOICE=Select an option (0-19): "

setlocal EnableDelayedExpansion
set "DEST="
if "!CHOICE!"=="1" set "DEST=BLOCK_BOTH"
if "!CHOICE!"=="2" set "DEST=UNBLOCK_BOTH"
if "!CHOICE!"=="3" set "DEST=BLOCK_STORE"
if "!CHOICE!"=="4" set "DEST=RESTORE_STORE"
if "!CHOICE!"=="6" set "DEST=LOCK_WALLPAPER_CUSTOM"
if "!CHOICE!"=="7" set "DEST=UNLOCK_WALLPAPER"
if "!CHOICE!"=="8" set "DEST=TOGGLE_LOCKSCREEN"
if "!CHOICE!"=="9" set "DEST=TOGGLE_USB"
if "!CHOICE!"=="10" set "DEST=VIEW_DIAGNOSTICS"
if "!CHOICE!"=="11" set "DEST=DO_BACKUP_INTERACTIVE"
if "!CHOICE!"=="12" set "DEST=VIEW_LOG"
if "!CHOICE!"=="13" set "DEST=MANUAL_EXPLORER"
if "!CHOICE!"=="14" set "DEST=RESTART_PC"
if "!CHOICE!"=="15" set "DEST=MENU_RESTORE_BACKUP"
if "!CHOICE!"=="16" set "DEST=MENU_LOCK_SCREEN"
if "!CHOICE!"=="17" set "DEST=MENU_UNLOCK_SCREEN"
if "!CHOICE!"=="18" set "DEST=MENU_TASK_ON"
if "!CHOICE!"=="19" set "DEST=MENU_TASK_OFF"
if "!CHOICE!"=="0" set "DEST=EXIT_CLEAN"
for /f "delims=" %%D in ("!DEST!") do (
    endlocal
    goto %%D
)
endlocal

echo.
echo Invalid choice. Please select an option between 0 and 19.
ping -n 3 127.0.0.1 >nul
goto MENU

:: ============================================================================
::  CLI UNATTENDED MODE
:: ============================================================================
:CLI_DISPATCH
set "CLI_CMD=%~1"
set "CLI_ARG2=%~2"
set "CLI_ARG3=%~3"

if /i "%CLI_CMD%"=="/status" goto CLI_STATUS
if /i "%CLI_CMD%"=="/block-all" goto CLI_BLOCK_ALL
if /i "%CLI_CMD%"=="/unblock-all" goto CLI_UNBLOCK_ALL
if /i "%CLI_CMD%"=="/block-store" goto CLI_BLOCK_STORE
if /i "%CLI_CMD%"=="/restore-store" goto CLI_RESTORE_STORE
if /i "%CLI_CMD%"=="/lock-wallpaper" goto CLI_LOCK_WALLPAPER
if /i "%CLI_CMD%"=="/unlock-wallpaper" goto CLI_UNLOCK_WALLPAPER
if /i "%CLI_CMD%"=="/block-usb" goto CLI_BLOCK_USB
if /i "%CLI_CMD%"=="/allow-usb" goto CLI_ALLOW_USB
if /i "%CLI_CMD%"=="/backup" goto CLI_BACKUP
if /i "%CLI_CMD%"=="/restore-backup" goto CLI_RESTORE_BACKUP
if /i "%CLI_CMD%"=="/lock-screen" goto CLI_LOCK_SCREEN
if /i "%CLI_CMD%"=="/unlock-screen" goto CLI_UNLOCK_SCREEN
if /i "%CLI_CMD%"=="/enable-startup" goto CLI_TASK_ON
if /i "%CLI_CMD%"=="/disable-startup" goto CLI_TASK_OFF
if /i "%CLI_CMD%"=="/reapply" goto CLI_REAPPLY

echo Unknown CLI option: "%CLI_CMD%"
echo Run "%~nx0 /help" to see valid commands.
exit /b 1

:CLI_STATUS
call :REFRESH_STATUS
echo OS Edition       : %WIN_EDITION%
echo Microsoft Store  : %STORE_STATUS%
echo Wallpaper Policy : %WALL_STATUS%
echo Lock Screen      : %LOCKSCR_STATUS%
echo USB Storage      : %USB_STATUS%
echo Backup           : %BACKUP_STATUS%
exit /b 0

:CLI_BLOCK_ALL
set "ANY_ERR=0"
call :DO_BLOCK_STORE
if errorlevel 1 set "ANY_ERR=1"
call :DO_LOCK_AUTO "Fill"
if errorlevel 1 set "ANY_ERR=1"
call :REFRESH_EXPLORER
exit /b %ANY_ERR%

:CLI_UNBLOCK_ALL
set "ANY_ERR=0"
call :DO_RESTORE_STORE
if errorlevel 1 set "ANY_ERR=1"
call :DO_UNLOCK_WALLPAPER
if errorlevel 1 set "ANY_ERR=1"
call :REFRESH_EXPLORER
exit /b %ANY_ERR%

:CLI_BLOCK_STORE
call :DO_BLOCK_STORE
exit /b %errorlevel%

:CLI_RESTORE_STORE
call :DO_RESTORE_STORE
exit /b %errorlevel%

:CLI_LOCK_WALLPAPER
if not "%CLI_ARG3%"=="" goto CLI_STYLE_READY
for %%S in (Fill Fit Stretch Center Tile Span) do if /i "%CLI_ARG2%"=="%%S" set "CLI_ARG3=%%S"
if defined CLI_ARG3 set "CLI_ARG2="
if not defined CLI_ARG3 set "CLI_ARG3=Fill"
:CLI_STYLE_READY
set "STYLE_OK="
for %%S in (Fill Fit Stretch Center Tile Span) do if /i "%CLI_ARG3%"=="%%S" set "STYLE_OK=1"
if not defined STYLE_OK echo Error: Invalid style. Use Fill, Fit, Stretch, Center, Tile or Span.
if not defined STYLE_OK exit /b 1
if "%CLI_ARG2%"=="" goto CLI_LOCK_LOCAL
call :DO_LOCK_WALLPAPER "%CLI_ARG2%" "%CLI_ARG3%"
if errorlevel 1 exit /b 1
call :REFRESH_EXPLORER
exit /b 0

:CLI_LOCK_LOCAL
call :DO_LOCK_AUTO "%CLI_ARG3%"
if errorlevel 1 exit /b 1
call :REFRESH_EXPLORER
exit /b 0

:CLI_UNLOCK_WALLPAPER
call :DO_UNLOCK_WALLPAPER
if errorlevel 1 exit /b 1
call :REFRESH_EXPLORER
exit /b 0

:CLI_BLOCK_USB
call :DO_SET_USB 4
exit /b %errorlevel%

:CLI_ALLOW_USB
call :DO_SET_USB 3
exit /b %errorlevel%

:CLI_RESTORE_BACKUP
set "BK_NAME=%CLI_ARG2%"
call :DO_RESTORE_BACKUP
exit /b %errorlevel%

:CLI_LOCK_SCREEN
call :DO_LOCK_SCREEN
exit /b %errorlevel%

:CLI_UNLOCK_SCREEN
call :DO_UNLOCK_SCREEN
exit /b %errorlevel%

:CLI_TASK_ON
call :DO_TASK_ON
exit /b %errorlevel%

:CLI_TASK_OFF
call :DO_TASK_OFF
exit /b %errorlevel%

:CLI_REAPPLY
call :DO_REAPPLY
exit /b %errorlevel%

:CLI_BACKUP
call :DO_BACKUP
exit /b %errorlevel%

:SHOW_CLI_HELP
echo.
echo Windows Policy Manager v%APP_VER% - Command-Line Usage:
echo   %~nx0                                        Launch interactive menu
echo   %~nx0 /status                                Print current policy status
echo   %~nx0 /block-all                             Block Store + lock image.jpg or default
echo   %~nx0 /unblock-all                           Unblock Store + Unlock wallpaper
echo   %~nx0 /block-store                           Block Microsoft Store (All Users)
echo   %~nx0 /restore-store                         Restore Microsoft Store (All Users)
echo   %~nx0 /lock-wallpaper [ImagePath] [Style]    Lock wallpaper; no path = image.jpg, else default
echo   %~nx0 /unlock-wallpaper                      Unlock wallpaper changing
echo   %~nx0 /block-usb                             Disable USB Mass Storage
echo   %~nx0 /allow-usb                             Enable USB Mass Storage
echo   %~nx0 /backup                                Save a backup
echo   %~nx0 /restore-backup [FolderName]           Restore a backup (latest if no name)
echo   %~nx0 /lock-screen                           Set and lock lock.jpg
echo   %~nx0 /unlock-screen                         Remove the lock screen image
echo   %~nx0 /enable-startup                        Reapply locked wallpaper at startup
echo   %~nx0 /disable-startup                       Stop reapplying at startup
echo.
exit /b 0

:: ============================================================================
::  STATUS DETECTION SUBROUTINE
:: ============================================================================
:REFRESH_STATUS
set "BACKUP_STATUS=NOT SAVED"
for /f "delims=" %%D in ('dir /b /ad /o:n "%BACKUP_ROOT%" 2^>nul ^| findstr /v /b "before-"') do if exist "%BACKUP_ROOT%\%%D\values.json" set "BACKUP_STATUS=SAVED - %%D"
:: Wallpaper status (check HKCU first so HKLM All Users takes precedence)
set "WALL_STATUS=UNLOCKED (Changing Enabled)"
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop" /v NoChangingWallPaper 2>nul | find /i "0x1" >nul && set "WALL_STATUS=LOCKED (Current User Only)"
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop" /v NoChangingWallPaper 2>nul | find /i "0x1" >nul && set "WALL_STATUS=LOCKED (All Users)"

:: Lock Screen status
set "LOCKSCR_STATUS=UNLOCKED"
reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoChangingLockScreen 2>nul | find /i "0x1" >nul && set "LOCKSCR_STATUS=LOCKED (All Users)"

:: USB Mass Storage status
set "USB_STATUS=ALLOWED (Enabled)"
reg query "HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR" /v Start 2>nul | find /i "0x4" >nul && set "USB_STATUS=BLOCKED (Disabled)"

:: Microsoft Store status (Registry Policy + AppLocker + AppIDSvc)
set "STORE_STATUS=UNKNOWN"
for /f "delims=" %%S in ('powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { $regBlock = $false; try { $v = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' -Name RemoveWindowsStore -ErrorAction Stop).RemoveWindowsStore; if ($v -eq 1) { $regBlock = $true } } catch {}; $appBlock = $false; $svcRun = $false; try { $x = [xml](Get-AppLockerPolicy -Local -Xml -ErrorAction Stop); $apx = $null; foreach ($r in $x.AppLockerPolicy.RuleCollection) { if ($r.Type -eq 'Appx') { $apx = $r } }; if ($apx -and $apx.EnforcementMode -eq 'Enabled' -and $apx.OuterXml -match 'WindowsStore') { $appBlock = $true }; $svcRun = ((Get-Service AppIDSvc -ErrorAction SilentlyContinue).Status -eq 'Running') } catch {}; if ($appBlock -and $regBlock) { if ($svcRun) { 'BLOCKED (AppLocker + Registry)' } else { 'BLOCKED (Registry + AppLocker Pending Service)' } } elseif ($appBlock) { if ($svcRun) { 'BLOCKED (AppLocker Only)' } else { 'BLOCKED (AppLocker Set - AppIDSvc Stopped)' } } elseif ($regBlock) { 'BLOCKED (Registry Policy Only)' } else { 'UNBLOCKED (Allowed)' } } catch { 'UNAVAILABLE (Error Checking Status)' }" 2^>nul') do set "STORE_STATUS=%%S"
exit /b 0

:: ============================================================================
::  INTERACTIVE MENU HANDLERS
:: ============================================================================
:BLOCK_BOTH
echo.
call :CONFIRM_YN "Are you sure you want to BLOCK Store AND LOCK wallpaper for ALL users?"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
set "ANY_ERR=0"
call :DO_BLOCK_STORE
if errorlevel 1 set "ANY_ERR=1"
call :DO_LOCK_AUTO "Fill"
if errorlevel 1 set "ANY_ERR=1"
call :REFRESH_EXPLORER
echo.
if "%ANY_ERR%"=="0" (
    echo Finished applying combined block policies. Restart PC for Store rules to take full effect.
) else (
    echo Completed with errors. Review the messages above before restarting.
)
goto RETURN_PAUSE

:UNBLOCK_BOTH
echo.
call :CONFIRM_YN "Are you sure you want to UNBLOCK Store AND UNLOCK wallpaper for ALL users?"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
set "ANY_ERR=0"
call :DO_RESTORE_STORE
if errorlevel 1 set "ANY_ERR=1"
call :DO_UNLOCK_WALLPAPER
if errorlevel 1 set "ANY_ERR=1"
call :REFRESH_EXPLORER
echo.
if "%ANY_ERR%"=="0" (
    echo Finished removing combined block policies. Restart PC to fully restore Store access.
) else (
    echo Completed with warnings or errors. Review the messages above.
)
goto RETURN_PAUSE

:BLOCK_STORE
echo.
call :CONFIRM_YN "Are you sure you want to BLOCK Microsoft Store for ALL users?"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
call :DO_BLOCK_STORE
goto RETURN_PAUSE

:RESTORE_STORE
echo.
call :CONFIRM_YN "Are you sure you want to RESTORE Microsoft Store for ALL users?"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
call :DO_RESTORE_STORE
goto RETURN_PAUSE

:LOCK_WALLPAPER_CUSTOM
echo.
call :CONFIRM_YN "Lock wallpaper for ALL users? (image.jpg if found, else Windows default)"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
call :DO_LOCK_AUTO "Fill"
if not errorlevel 1 call :REFRESH_EXPLORER
goto RETURN_PAUSE

:UNLOCK_WALLPAPER
echo.
call :CONFIRM_YN "Are you sure you want to UNLOCK wallpaper changes for ALL users?"
if errorlevel 1 (
    echo.
    echo Operation cancelled.
    goto RETURN_PAUSE
)
call :DO_UNLOCK_WALLPAPER
if not errorlevel 1 call :REFRESH_EXPLORER
goto RETURN_PAUSE

:TOGGLE_LOCKSCREEN
echo.
reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoChangingLockScreen 2>nul | find /i "0x1" >nul
if errorlevel 1 (
    call :CONFIRM_YN "Lock Screen is currently UNLOCKED. LOCK it for ALL users?"
    if errorlevel 1 (
        echo Operation cancelled.
        goto RETURN_PAUSE
    )
    reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoChangingLockScreen /t REG_DWORD /d 1 /f >nul 2>&1
    if errorlevel 1 (
        echo Error: Failed to lock Lock Screen background.
        call :LOG_EVENT "LOCK_SCREEN" "FAILED"
    ) else (
        echo Success: Lock Screen background is now LOCKED for ALL users.
        call :LOG_EVENT "LOCK_SCREEN" "LOCKED"
    )
) else (
    call :CONFIRM_YN "Lock Screen is currently LOCKED. UNLOCK it for ALL users?"
    if errorlevel 1 (
        echo Operation cancelled.
        goto RETURN_PAUSE
    )
    reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoChangingLockScreen /f >nul 2>&1
    if errorlevel 1 (
        echo Error: Failed to unlock Lock Screen background.
        call :LOG_EVENT "LOCK_SCREEN" "UNLOCK FAILED"
    ) else (
        echo Success: Lock Screen background is now UNLOCKED for ALL users.
        call :LOG_EVENT "LOCK_SCREEN" "UNLOCKED"
    )
)
gpupdate /force >nul 2>&1
goto RETURN_PAUSE

:TOGGLE_USB
echo.
reg query "HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR" /v Start 2>nul | find /i "0x4" >nul
if errorlevel 1 (
    call :CONFIRM_YN "USB Mass Storage is currently ALLOWED. BLOCK USB drives for ALL users?"
    if errorlevel 1 (
        echo Operation cancelled.
        goto RETURN_PAUSE
    )
    call :DO_SET_USB 4
) else (
    call :CONFIRM_YN "USB Mass Storage is currently BLOCKED. ALLOW USB drives for ALL users?"
    if errorlevel 1 (
        echo Operation cancelled.
        goto RETURN_PAUSE
    )
    call :DO_SET_USB 3
)
goto RETURN_PAUSE

:DO_BACKUP_INTERACTIVE
call :DO_BACKUP
goto RETURN_PAUSE

:MENU_RESTORE_BACKUP
echo.
dir /b /ad "%BACKUP_ROOT%" 2>nul
set "BK_NAME="
set /p "BK_NAME=Backup folder name (Enter for latest): "
call :CONFIRM_YN "Restore this backup? Current policy settings will be replaced"
if not errorlevel 1 call :DO_RESTORE_BACKUP
goto RETURN_PAUSE

:MENU_LOCK_SCREEN
echo.
call :CONFIRM_YN "Set lock.jpg as the lock screen for ALL users?"
if not errorlevel 1 call :DO_LOCK_SCREEN
goto RETURN_PAUSE

:MENU_UNLOCK_SCREEN
echo.
call :CONFIRM_YN "Remove the lock screen image?"
if not errorlevel 1 call :DO_UNLOCK_SCREEN
goto RETURN_PAUSE

:MENU_TASK_ON
echo.
call :CONFIRM_YN "Reapply the locked wallpaper at every startup?"
if not errorlevel 1 call :DO_TASK_ON
goto RETURN_PAUSE

:MENU_TASK_OFF
echo.
call :CONFIRM_YN "Stop reapplying at startup?"
if not errorlevel 1 call :DO_TASK_OFF
goto RETURN_PAUSE

:VIEW_LOG
cls
echo =========================================================
echo          ACTIVITY LOG (LAST 20 ENTRIES)
echo =========================================================
if not exist "%LOG_FILE%" (
    echo No activity logged yet.
    echo Log path: "%LOG_FILE%"
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-Content -Path $env:LOG_FILE -Tail 20"
)
echo =========================================================
goto RETURN_PAUSE

:MANUAL_EXPLORER
call :REFRESH_EXPLORER
echo.
echo Policies and desktop refreshed. Sign out and back in if a change is not visible.
goto RETURN_PAUSE

:RESTART_PC
echo.
call :CONFIRM_YN "Are you sure you want to RESTART the PC now? Save all open work first!"
if errorlevel 1 (
    echo.
    echo Restart cancelled.
    goto RETURN_PAUSE
)
call :LOG_EVENT "SYSTEM" "PC Restart initiated"
echo.
echo Restarting PC...
shutdown /r /t 0
exit /b 0

:: ============================================================================
::  CORE ACTION SUBROUTINES
:: ============================================================================
:CONFIRM_YN
set "CONFIRM="
set /p "CONFIRM=%~1 (Y/N): "
setlocal EnableDelayedExpansion
if /i "!CONFIRM!"=="Y" (
    endlocal
    exit /b 0
)
endlocal
exit /b 1

:LOG_EVENT
set "LOG_CAT=%~1"
set "LOG_MSG=%~2"
if not exist "%DATA_DIR%" mkdir "%DATA_DIR%" >nul 2>&1
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'; $line = '[' + $ts + '] [' + $env:USERNAME + '] [' + $env:LOG_CAT + '] ' + $env:LOG_MSG; Add-Content -Path $env:LOG_FILE -Value $line -Encoding ASCII" >nul 2>&1
exit /b 0

:DO_BACKUP
echo.
echo Creating policy backup...
set "WPM_ACTION=backup"
call :RUN_PS
if errorlevel 1 (
    echo Error: Backup failed.
    call :LOG_EVENT "BACKUP" "FAILED"
    exit /b 1
)
call :LOG_EVENT "BACKUP" "Saved policy backup"
exit /b 0

:RUN_PS
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$t = [IO.File]::ReadAllText($env:SELF_FILE); & ([scriptblock]::Create($t.Substring($t.LastIndexOf('#:PSCODE'))))"
exit /b %errorlevel%

:DO_RESTORE_BACKUP
set "WPM_ACTION=find"
set "BK_DIR="
for /f "delims=" %%D in ('powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-ChildItem -LiteralPath $env:BACKUP_ROOT -Directory -ErrorAction SilentlyContinue | Where-Object { (Test-Path (Join-Path $_.FullName 'values.json')) -and ($_.Name -eq $env:BK_NAME -or (-not $env:BK_NAME -and $_.Name -notlike 'before-*')) } | Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName"') do set "BK_DIR=%%D"
if not defined BK_DIR (
    echo Error: No matching backup found. Only backups made by v9.0 can be restored.
    exit /b 1
)
set "RESTORE_DIR=%BK_DIR%"
set "WPM_PREFIX=before-restore_"
call :DO_BACKUP
set "BK_RC=%errorlevel%"
set "WPM_PREFIX="
if not "%BK_RC%"=="0" exit /b 1
call :DO_UNLOCK_WALLPAPER
set "WPM_ACTION=restore"
call :RUN_PS
if errorlevel 1 (
    echo Error: Restore did not complete.
    call :LOG_EVENT "RESTORE" "FAILED"
    exit /b 1
)
call :DO_REAPPLY
if errorlevel 1 exit /b 1
echo Restore complete. Restart the PC.
call :LOG_EVENT "RESTORE" "Completed"
exit /b 0

:DO_REAPPLY
set "WPM_ACTION=wallstate"
set "RE_PATH="
set "RE_STYLE="
for /f "tokens=1,2 delims=|" %%A in ('powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$k = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction SilentlyContinue; $a = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' -ErrorAction SilentlyContinue; if ($a.NoChangingWallPaper -eq 1 -and $k.Wallpaper) { $k.Wallpaper + '|' + @('Center','Tile','Stretch','Fit','Fill','Span')[[int]$k.WallpaperStyle] }"') do (
    set "RE_PATH=%%A"
    set "RE_STYLE=%%B"
)
if not defined RE_PATH exit /b 0
call :DO_LOCK_WALLPAPER "%RE_PATH%" "%RE_STYLE%"
exit /b %errorlevel%

:DO_LOCK_SCREEN
if not exist "%LOCK_IMG%" (
    echo Error: lock.jpg not found. Put it here: "%LOCK_IMG%"
    exit /b 1
)
if not exist "%SYS_WALL_DIR%" mkdir "%SYS_WALL_DIR%" >nul 2>&1
copy /y "%LOCK_IMG%" "%SYS_WALL_DIR%\lock.jpg" >nul 2>&1
if errorlevel 1 (
    echo Error: Could not copy lock.jpg.
    exit /b 1
)
set "WPM_ACTION=lockscreen"
call :RUN_PS
if errorlevel 1 exit /b 1
echo Success: Lock screen image set and locked. Lock or restart the PC to see it.
call :LOG_EVENT "LOCK_SCREEN" "Image set"
exit /b 0

:DO_UNLOCK_SCREEN
set "WPM_ACTION=unlockscreen"
call :RUN_PS
if errorlevel 1 exit /b 1
echo Success: Lock screen image removed.
call :LOG_EVENT "LOCK_SCREEN" "Image removed"
exit /b 0

:DO_TASK_ON
if /i not "%SELF_FILE%"=="%APP_DIR%\WindowsPolicyManager.bat" copy /y "%SELF_FILE%" "%APP_DIR%\WindowsPolicyManager.bat" >nul 2>&1
if errorlevel 1 (
    echo Error: Could not update the script in the protected folder.
    exit /b 1
)
if not exist "%APP_DIR%\WindowsPolicyManager.bat" (
    echo Error: Could not copy the script to the protected folder.
    exit /b 1
)
schtasks /create /tn "%TASK_NAME%" /tr "\"%APP_DIR%\WindowsPolicyManager.bat\" /reapply" /sc onstart /ru SYSTEM /rl highest /f >nul 2>&1
if errorlevel 1 (
    echo Error: Could not create the startup task.
    exit /b 1
)
echo Success: The locked wallpaper will be reapplied at every startup.
call :LOG_EVENT "TASK" "Startup reapply enabled"
exit /b 0

:DO_TASK_OFF
schtasks /delete /tn "%TASK_NAME%" /f >nul 2>&1
if errorlevel 1 (
    echo No startup task was removed.
    exit /b 1
)
echo Success: Startup reapply disabled.
call :LOG_EVENT "TASK" "Startup reapply disabled"
exit /b 0

:DO_BLOCK_STORE
echo.
echo Applying Microsoft Store restriction for ALL Users...

:: Layer 1: Registry Policy (Group Policy equivalent)
reg add "HKLM\SOFTWARE\Policies\Microsoft\WindowsStore" /v RemoveWindowsStore /t REG_DWORD /d 1 /f >nul 2>&1
if errorlevel 1 (
    echo Error: Failed to write the Microsoft Store registry policy.
    call :LOG_EVENT "STORE" "BLOCK failed - registry write"
    exit /b 1
)

:: Layer 2: AppLocker Appx Deny Rule (with -Merge to preserve other collections)
sc.exe config AppIDSvc start= auto >nul 2>&1
if errorlevel 1 (
    reg add "HKLM\SYSTEM\CurrentControlSet\Services\AppIDSvc" /v Start /t REG_DWORD /d 2 /f >nul 2>&1
    if errorlevel 1 (
        echo Warning: Could not set AppIDSvc to Automatic ^(protected service^). Continuing...
    )
)

sc.exe query AppIDSvc 2>nul | find /i "RUNNING" >nul || net start AppIDSvc >nul 2>&1
sc.exe query AppIDSvc 2>nul | find /i "RUNNING" >nul || echo Warning: AppIDSvc is not running. The AppLocker rule is not enforced until it starts.

set "POLICY_XML=%WORK_DIR%\ManageStore_Block.xml"
set "PS_APPLY=%WORK_DIR%\ManageStore_Apply.ps1"

>  "%POLICY_XML%" echo ^<AppLockerPolicy Version="1"^>
>> "%POLICY_XML%" echo   ^<RuleCollection Type="Appx" EnforcementMode="Enabled"^>
>> "%POLICY_XML%" echo     ^<FilePublisherRule Id="a9e18c21-ff8f-43cf-b9fc-db40eed693ba" Name="(Default Rule) All signed packaged apps" Description="Allows members of the Everyone group to run packaged apps that are signed." UserOrGroupSid="S-1-1-0" Action="Allow"^>
>> "%POLICY_XML%" echo       ^<Conditions^>
>> "%POLICY_XML%" echo         ^<FilePublisherCondition PublisherName="*" ProductName="*" BinaryName="*"^>
>> "%POLICY_XML%" echo           ^<BinaryVersionRange LowSection="0.0.0.0" HighSection="*" /^>
>> "%POLICY_XML%" echo         ^</FilePublisherCondition^>
>> "%POLICY_XML%" echo       ^</Conditions^>
>> "%POLICY_XML%" echo     ^</FilePublisherRule^>
>> "%POLICY_XML%" echo     ^<FilePublisherRule Id="b8d29e12-1122-4455-8899-aabbccddeeff" Name="Block Microsoft Store for All Users" Description="Blocks Microsoft Store for everyone including administrators." UserOrGroupSid="S-1-1-0" Action="Deny"^>
>> "%POLICY_XML%" echo       ^<Conditions^>
>> "%POLICY_XML%" echo         ^<FilePublisherCondition PublisherName="CN=Microsoft Corporation, O=Microsoft Corporation, L=Redmond, S=Washington, C=US" ProductName="Microsoft.WindowsStore" BinaryName="*"^>
>> "%POLICY_XML%" echo           ^<BinaryVersionRange LowSection="*" HighSection="*" /^>
>> "%POLICY_XML%" echo         ^</FilePublisherCondition^>
>> "%POLICY_XML%" echo       ^</Conditions^>
>> "%POLICY_XML%" echo     ^</FilePublisherRule^>
>> "%POLICY_XML%" echo   ^</RuleCollection^>
>> "%POLICY_XML%" echo ^</AppLockerPolicy^>

> "%PS_APPLY%" echo trap { Write-Host $_; exit 1 }
>> "%PS_APPLY%" echo Set-AppLockerPolicy -XmlPolicy $env:POLICY_XML -Merge -ErrorAction Stop

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_APPLY%"
set "RC=%errorlevel%"

del /q "%POLICY_XML%" "%PS_APPLY%" >nul 2>&1

gpupdate /force >nul 2>&1

if %RC% neq 0 (
    echo Warning: Registry Store policy applied, but AppLocker failed ^(exit code %RC%^).
    echo Note: Check that Windows is fully updated and AppLocker is available.
    call :LOG_EVENT "STORE" "BLOCK partial (Registry OK, AppLocker failed RC=%RC%)"
    exit /b 1
)

echo Success! Microsoft Store is now blocked for ALL users ^(AppLocker + Registry^).
call :LOG_EVENT "STORE" "BLOCKED (AppLocker + Registry)"
exit /b 0

:DO_RESTORE_STORE
echo.
echo Removing Microsoft Store restriction for ALL Users...

:: Remove Layer 1: Registry Policy
reg delete "HKLM\SOFTWARE\Policies\Microsoft\WindowsStore" /v RemoveWindowsStore /f >nul 2>&1

:: Remove Layer 2: Clear ONLY Appx RuleCollection while preserving Exe/Msi/Script/Dll rules
set "POLICY_XML=%WORK_DIR%\ManageStore_Clear.xml"
set "PS_CLEAR=%WORK_DIR%\ManageStore_Clear.ps1"

>  "%PS_CLEAR%" echo $ErrorActionPreference = 'Stop'
>> "%PS_CLEAR%" echo trap { Write-Host $_; exit 1 }
>> "%PS_CLEAR%" echo [xml]$cur = Get-AppLockerPolicy -Local -Xml -ErrorAction Stop
>> "%PS_CLEAR%" echo $root = $cur.DocumentElement
>> "%PS_CLEAR%" echo foreach ($c in @($root.SelectNodes("RuleCollection[@Type='Appx']"))) {
>> "%PS_CLEAR%" echo   foreach ($r in @($c.SelectNodes("*[@Id='b8d29e12-1122-4455-8899-aabbccddeeff']"))) { [void]$c.RemoveChild($r) }
>> "%PS_CLEAR%" echo   $rest = @($c.SelectNodes('*[@Id]'))
>> "%PS_CLEAR%" echo   if ($rest.Count -eq 0 -or ($rest.Count -eq 1 -and $rest[0].Id -eq 'a9e18c21-ff8f-43cf-b9fc-db40eed693ba')) {
>> "%PS_CLEAR%" echo     $c.RemoveAll(); $c.SetAttribute('Type', 'Appx'); $c.SetAttribute('EnforcementMode', 'NotConfigured')
>> "%PS_CLEAR%" echo   }
>> "%PS_CLEAR%" echo }
>> "%PS_CLEAR%" echo $cur.Save($env:POLICY_XML)
>> "%PS_CLEAR%" echo Set-AppLockerPolicy -XmlPolicy $env:POLICY_XML -ErrorAction Stop
>> "%PS_CLEAR%" echo if (@($root.SelectNodes('RuleCollection/*[@Id]')).Count -gt 0) { exit 2 }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_CLEAR%"
set "RC=%errorlevel%"

del /q "%POLICY_XML%" "%PS_CLEAR%" >nul 2>&1

if "%RC%"=="2" (
    set "RC=0"
    echo Other AppLocker rules exist, so AppIDSvc was left unchanged.
    goto RESTORE_SVC_DONE
)
sc.exe config AppIDSvc start= demand >nul 2>&1
if errorlevel 1 (
    reg add "HKLM\SYSTEM\CurrentControlSet\Services\AppIDSvc" /v Start /t REG_DWORD /d 3 /f >nul 2>&1
)
:RESTORE_SVC_DONE
gpupdate /force >nul 2>&1

if %RC% neq 0 (
    echo Completed with warnings while clearing AppLocker rules ^(exit code %RC%^).
    call :LOG_EVENT "STORE" "RESTORE completed with warnings (RC=%RC%)"
    exit /b 1
) else (
    echo Success! Microsoft Store restrictions cleared for ALL users.
    call :LOG_EVENT "STORE" "RESTORED (Unblocked)"
    exit /b 0
)

:DO_LOCK_AUTO
if exist "%LOCAL_IMG%" goto AUTO_LOCAL
echo image.jpg not found. Using the default Windows wallpaper.
call :DO_LOCK_WALLPAPER "%DEFAULT_WALLPAPER%" "%~1"
exit /b %errorlevel%
:AUTO_LOCAL
call :DO_LOCK_LOCAL "%~1"
exit /b %errorlevel%

:DO_LOCK_LOCAL
if not exist "%LOCAL_IMG%" (
    echo Error: image.jpg not found. Put it here: "%LOCAL_IMG%"
    call :LOG_EVENT "WALLPAPER" "LOCK failed - image.jpg missing"
    exit /b 1
)
if not exist "%SYS_WALL_DIR%" mkdir "%SYS_WALL_DIR%" >nul 2>&1
copy /y "%LOCAL_IMG%" "%SYS_WALL_DIR%\image.jpg" >nul 2>&1
if errorlevel 1 (
    echo Error: Could not copy image.jpg to "%SYS_WALL_DIR%"
    call :LOG_EVENT "WALLPAPER" "LOCK failed - copy error"
    exit /b 1
)
call :DO_LOCK_WALLPAPER "%SYS_WALL_DIR%\image.jpg" "%~1"
exit /b %errorlevel%

:DO_LOCK_WALLPAPER
set "SRC_WALLPAPER=%~1"
set "FIT_STYLE=%~2"
if not defined SRC_WALLPAPER set "SRC_WALLPAPER=%DEFAULT_WALLPAPER%"
if not defined FIT_STYLE set "FIT_STYLE=Fill"

if not exist "%SRC_WALLPAPER%" (
    echo.
    echo Error: Wallpaper target file missing at: "%SRC_WALLPAPER%"
    call :LOG_EVENT "WALLPAPER" "LOCK failed - file missing: %SRC_WALLPAPER%"
    exit /b 1
)

:: Copy custom wallpaper to shared ProgramData path so ALL standard users have read access
set "WALLPAPER_PATH=%SRC_WALLPAPER%"
for %%I in ("%SRC_WALLPAPER%") do set "SRC_EXT=%%~xI"
echo "%SRC_WALLPAPER%" | find /i "%SystemRoot%\Web\Wallpaper" >nul
if errorlevel 1 (
    echo "%SRC_WALLPAPER%" | find /i "%DATA_DIR%" >nul
    if errorlevel 1 (
        if not exist "%DATA_DIR%" mkdir "%DATA_DIR%" >nul 2>&1
        set "WALLPAPER_PATH=%DATA_DIR%\locked_wallpaper%SRC_EXT%"
        copy /y "%SRC_WALLPAPER%" "%DATA_DIR%\locked_wallpaper%SRC_EXT%" >nul 2>&1
        if errorlevel 1 (
            echo Warning: Could not copy wallpaper to shared folder; using original path.
            set "WALLPAPER_PATH=%SRC_WALLPAPER%"
        )
    )
)

:: Map fit style to Policies\System (0-5) and Control Panel\Desktop (0/2/6/10/22 + TileWallpaper)
set "POL_STYLE=4"
set "DSK_STYLE=10"
set "DSK_TILE=0"
if /i "%FIT_STYLE%"=="Center"  ( set "POL_STYLE=0" & set "DSK_STYLE=0"  & set "DSK_TILE=0" )
if /i "%FIT_STYLE%"=="Tile"    ( set "POL_STYLE=1" & set "DSK_STYLE=0"  & set "DSK_TILE=1" )
if /i "%FIT_STYLE%"=="Stretch" ( set "POL_STYLE=2" & set "DSK_STYLE=2"  & set "DSK_TILE=0" )
if /i "%FIT_STYLE%"=="Fit"     ( set "POL_STYLE=3" & set "DSK_STYLE=6"  & set "DSK_TILE=0" )
if /i "%FIT_STYLE%"=="Fill"    ( set "POL_STYLE=4" & set "DSK_STYLE=10" & set "DSK_TILE=0" )
if /i "%FIT_STYLE%"=="Span"    ( set "POL_STYLE=5" & set "DSK_STYLE=22" & set "DSK_TILE=0" )

echo.
echo Applying wallpaper policy to ALL user profiles ^(loaded, offline, and Default^)...

set "PS_WALL=%WORK_DIR%\ManageWallpaper_Lock.ps1"
>  "%PS_WALL%" echo $ErrorActionPreference = 'Stop'
>> "%PS_WALL%" echo trap { Write-Host $_; exit 1 }
>> "%PS_WALL%" echo $WallpaperPath = $env:WALLPAPER_PATH
>> "%PS_WALL%" echo $PolStyle      = $env:POL_STYLE
>> "%PS_WALL%" echo $DskStyle      = $env:DSK_STYLE
>> "%PS_WALL%" echo $DskTile       = $env:DSK_TILE
>> "%PS_WALL%" echo function Ensure-Key($p) { if (-not (Test-Path $p)) { New-Item -Path $p -Force ^| Out-Null } }
>> "%PS_WALL%" echo function Apply-UserHive($hiveRoot, $profDir) {
>> "%PS_WALL%" echo   $ad  = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop'
>> "%PS_WALL%" echo   $sys = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Policies\System'
>> "%PS_WALL%" echo   $dsk = Join-Path $hiveRoot 'Control Panel\Desktop'
>> "%PS_WALL%" echo   Ensure-Key $ad; Ensure-Key $sys; Ensure-Key $dsk
>> "%PS_WALL%" echo   Set-ItemProperty -Path $ad  -Name 'NoChangingWallPaper'  -Value 1 -Type DWord -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $sys -Name 'NoDispBackgroundPage' -Value 1 -Type DWord -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $sys -Name 'Wallpaper'            -Value $WallpaperPath -Type String -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $sys -Name 'WallpaperStyle'       -Value $PolStyle -Type String -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $dsk -Name 'Wallpaper'            -Value $WallpaperPath -Type String -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $dsk -Name 'WallpaperStyle'       -Value $DskStyle -Type String -Force
>> "%PS_WALL%" echo   Set-ItemProperty -Path $dsk -Name 'TileWallpaper'        -Value $DskTile -Type String -Force
>> "%PS_WALL%" echo   if ($profDir -and (Test-Path $profDir)) {
>> "%PS_WALL%" echo     $th = Join-Path $profDir 'AppData\Roaming\Microsoft\Windows\Themes'
>> "%PS_WALL%" echo     $tw = Join-Path $th 'TranscodedWallpaper'
>> "%PS_WALL%" echo     $cf = Join-Path $th 'CachedFiles'
>> "%PS_WALL%" echo     if (Test-Path $th) { Copy-Item -LiteralPath $WallpaperPath -Destination $tw -Force -ErrorAction SilentlyContinue }
>> "%PS_WALL%" echo     if (Test-Path $cf) { Remove-Item -Path (Join-Path $cf '*') -Force -Recurse -ErrorAction SilentlyContinue }
>> "%PS_WALL%" echo   }
>> "%PS_WALL%" echo }
>> "%PS_WALL%" echo $hklmAD  = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop'
>> "%PS_WALL%" echo $hklmSys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
>> "%PS_WALL%" echo $hklmCSP = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
>> "%PS_WALL%" echo Ensure-Key $hklmAD; Ensure-Key $hklmSys; Ensure-Key $hklmCSP
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmAD  -Name 'NoChangingWallPaper'  -Value 1 -Type DWord -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmSys -Name 'NoDispBackgroundPage' -Value 1 -Type DWord -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmSys -Name 'Wallpaper'            -Value $WallpaperPath -Type String -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmSys -Name 'WallpaperStyle'       -Value $PolStyle -Type String -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmCSP -Name 'DesktopImageStatus'   -Value 1 -Type DWord -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmCSP -Name 'DesktopImagePath'     -Value $WallpaperPath -Type String -Force
>> "%PS_WALL%" echo Set-ItemProperty -Path $hklmCSP -Name 'DesktopImageUrl'      -Value $WallpaperPath -Type String -Force
>> "%PS_WALL%" echo $updated = 0
>> "%PS_WALL%" echo $failed = 0
>> "%PS_WALL%" echo $profiles = Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' ^| Where-Object { $_.PSChildName -like 'S-1-5-21-*' -or $_.PSChildName -like 'S-1-12-1-*' }
>> "%PS_WALL%" echo foreach ($p in $profiles) {
>> "%PS_WALL%" echo   $sid = $p.PSChildName
>> "%PS_WALL%" echo   $dir = (Get-ItemProperty -Path $p.PSPath -Name 'ProfileImagePath' -ErrorAction SilentlyContinue).ProfileImagePath
>> "%PS_WALL%" echo   $loadedPath = 'Registry::HKEY_USERS\' + $sid
>> "%PS_WALL%" echo   if (Test-Path $loadedPath) {
>> "%PS_WALL%" echo     try { Apply-UserHive $loadedPath $dir; $updated++ } catch { $failed++; Write-Warning ('Failed loaded profile ' + $sid + ': ' + $_) }
>> "%PS_WALL%" echo   } elseif ($dir -and (Test-Path (Join-Path $dir 'NTUSER.DAT'))) {
>> "%PS_WALL%" echo     $dat = Join-Path $dir 'NTUSER.DAT'
>> "%PS_WALL%" echo     $rcLoad = (Start-Process -FilePath 'reg.exe' -ArgumentList ('load HKU\WPM_TempHive "' + $dat + '"') -Wait -NoNewWindow -PassThru).ExitCode
>> "%PS_WALL%" echo     if ($rcLoad -eq 0) {
>> "%PS_WALL%" echo       try { Apply-UserHive 'Registry::HKEY_USERS\WPM_TempHive' $dir; $updated++ } catch { $failed++; Write-Warning ('Failed offline profile ' + $dir + ': ' + $_) }
>> "%PS_WALL%" echo       finally { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds 250; Start-Process -FilePath 'reg.exe' -ArgumentList @('unload', 'HKU\WPM_TempHive') -Wait -NoNewWindow ^| Out-Null }
>> "%PS_WALL%" echo     } else { $failed++; Write-Warning ('Could not load profile ' + $dir) }
>> "%PS_WALL%" echo   }
>> "%PS_WALL%" echo }
>> "%PS_WALL%" echo $defDat = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
>> "%PS_WALL%" echo if (Test-Path $defDat) {
>> "%PS_WALL%" echo   $rcDef = (Start-Process -FilePath 'reg.exe' -ArgumentList ('load HKU\WPM_TempHive "' + $defDat + '"') -Wait -NoNewWindow -PassThru).ExitCode
>> "%PS_WALL%" echo   if ($rcDef -eq 0) {
>> "%PS_WALL%" echo     try { Apply-UserHive 'Registry::HKEY_USERS\WPM_TempHive' $null } catch {}
>> "%PS_WALL%" echo     finally { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds 250; Start-Process -FilePath 'reg.exe' -ArgumentList @('unload', 'HKU\WPM_TempHive') -Wait -NoNewWindow ^| Out-Null }
>> "%PS_WALL%" echo   }
>> "%PS_WALL%" echo }
>> "%PS_WALL%" echo Write-Output ('Updated ' + $updated + ' user profile(s) + Default User template.')
>> "%PS_WALL%" echo $typeDef = 'using System; using System.Runtime.InteropServices; namespace Win32Api { public class Wallpaper { [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni); } }'
>> "%PS_WALL%" echo if (-not ([System.Management.Automation.PSTypeName]'Win32Api.Wallpaper').Type) { Add-Type -TypeDefinition $typeDef }
>> "%PS_WALL%" echo [Win32Api.Wallpaper]::SystemParametersInfo(0x0014, 0, $WallpaperPath, 0x03) ^| Out-Null
>> "%PS_WALL%" echo if ($failed -gt 0) { exit 2 }

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_WALL%"
set "RC=%errorlevel%"
del /q "%PS_WALL%" >nul 2>&1
if "%RC%"=="2" (
    echo Warning: Wallpaper applied, but one or more user profiles could not be updated.
    call :LOG_EVENT "WALLPAPER" "LOCK partial - some profiles failed"
    exit /b 1
)
if %RC% neq 0 (
    echo.
    echo Error: Failed to apply wallpaper policy ^(PowerShell exit code %RC%^).
    call :LOG_EVENT "WALLPAPER" "LOCK failed (RC=%RC%)"
    exit /b 1
)

echo.
echo Success: Applied wallpaper ^(%FIT_STYLE%^) and locked wallpaper changing for ALL users!
echo Active Image: "%WALLPAPER_PATH%"
echo Note: Other user accounts will show the new wallpaper automatically on next sign-in.
call :LOG_EVENT "WALLPAPER" "LOCKED (%FIT_STYLE%) -> %WALLPAPER_PATH%"
exit /b 0

:DO_UNLOCK_WALLPAPER
echo.
echo Unlocking wallpaper policy across ALL user profiles...

set "PS_UNWALL=%WORK_DIR%\ManageWallpaper_Unlock.ps1"
>  "%PS_UNWALL%" echo $ErrorActionPreference = 'SilentlyContinue'
>> "%PS_UNWALL%" echo $locked = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System').Wallpaper
>> "%PS_UNWALL%" echo function Clear-UserHive($hiveRoot, $profDir) {
>> "%PS_UNWALL%" echo   $ad  = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop'
>> "%PS_UNWALL%" echo   $sys = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Policies\System'
>> "%PS_UNWALL%" echo   Remove-ItemProperty -Path $ad  -Name 'NoChangingWallPaper'  -Force
>> "%PS_UNWALL%" echo   Remove-ItemProperty -Path $sys -Name 'NoDispBackgroundPage' -Force
>> "%PS_UNWALL%" echo   Remove-ItemProperty -Path $sys -Name 'Wallpaper'            -Force
>> "%PS_UNWALL%" echo   Remove-ItemProperty -Path $sys -Name 'WallpaperStyle'       -Force
>> "%PS_UNWALL%" echo   $dsk = Join-Path $hiveRoot 'Control Panel\Desktop'
>> "%PS_UNWALL%" echo   $use = $locked
>> "%PS_UNWALL%" echo   if (-not ($use -and (Test-Path -LiteralPath $use))) { $use = (Get-ItemProperty -Path $dsk).Wallpaper }
>> "%PS_UNWALL%" echo   if (-not ($use -and (Test-Path -LiteralPath $use))) { $use = $env:DEFAULT_WALLPAPER }
>> "%PS_UNWALL%" echo   Set-ItemProperty -Path $dsk -Name 'Wallpaper' -Value $use -Type String -Force
>> "%PS_UNWALL%" echo   Set-ItemProperty -Path $dsk -Name 'WallpaperStyle' -Value '10' -Type String -Force
>> "%PS_UNWALL%" echo   Set-ItemProperty -Path $dsk -Name 'TileWallpaper' -Value '0' -Type String -Force
>> "%PS_UNWALL%" echo   $bg = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers'
>> "%PS_UNWALL%" echo   if (-not (Test-Path $bg)) { New-Item -Path $bg -Force ^| Out-Null }
>> "%PS_UNWALL%" echo   Set-ItemProperty -Path $bg -Name 'BackgroundType' -Value 0 -Type DWord -Force
>> "%PS_UNWALL%" echo   if ($profDir) {
>> "%PS_UNWALL%" echo     $th = Join-Path $profDir 'AppData\Roaming\Microsoft\Windows\Themes'
>> "%PS_UNWALL%" echo     if (Test-Path $th) {
>> "%PS_UNWALL%" echo       Copy-Item -LiteralPath $use -Destination (Join-Path $th 'TranscodedWallpaper') -Force
>> "%PS_UNWALL%" echo       Remove-Item -Path (Join-Path $th 'CachedFiles\*') -Force -Recurse
>> "%PS_UNWALL%" echo     }
>> "%PS_UNWALL%" echo   }
>> "%PS_UNWALL%" echo }
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' -Name 'NoChangingWallPaper' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'NoDispBackgroundPage' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'Wallpaper' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'WallpaperStyle' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' -Name 'LockWallpaper' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' -Name 'Wallpaper' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP' -Name 'DesktopImageStatus' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP' -Name 'DesktopImagePath' -Force
>> "%PS_UNWALL%" echo Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP' -Name 'DesktopImageUrl' -Force
>> "%PS_UNWALL%" echo $cleared = 0
>> "%PS_UNWALL%" echo $failed = 0
>> "%PS_UNWALL%" echo $profiles = Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' ^| Where-Object { $_.PSChildName -like 'S-1-5-21-*' -or $_.PSChildName -like 'S-1-12-1-*' }
>> "%PS_UNWALL%" echo foreach ($p in $profiles) {
>> "%PS_UNWALL%" echo   $sid = $p.PSChildName
>> "%PS_UNWALL%" echo   $dir = (Get-ItemProperty -Path $p.PSPath -Name 'ProfileImagePath').ProfileImagePath
>> "%PS_UNWALL%" echo   $loadedPath = 'Registry::HKEY_USERS\' + $sid
>> "%PS_UNWALL%" echo   if (Test-Path $loadedPath) {
>> "%PS_UNWALL%" echo     Clear-UserHive $loadedPath $dir; $cleared++
>> "%PS_UNWALL%" echo   } elseif ($dir -and (Test-Path (Join-Path $dir 'NTUSER.DAT'))) {
>> "%PS_UNWALL%" echo     $dat = Join-Path $dir 'NTUSER.DAT'
>> "%PS_UNWALL%" echo     $rcLoad = (Start-Process -FilePath 'reg.exe' -ArgumentList ('load HKU\WPM_TempHive "' + $dat + '"') -Wait -NoNewWindow -PassThru).ExitCode
>> "%PS_UNWALL%" echo     if ($rcLoad -eq 0) {
>> "%PS_UNWALL%" echo       try { Clear-UserHive 'Registry::HKEY_USERS\WPM_TempHive' $dir; $cleared++ }
>> "%PS_UNWALL%" echo       finally { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds 250; Start-Process -FilePath 'reg.exe' -ArgumentList @('unload', 'HKU\WPM_TempHive') -Wait -NoNewWindow ^| Out-Null }
>> "%PS_UNWALL%" echo     } else { $failed++; Write-Warning ('Could not load profile ' + $dir) }
>> "%PS_UNWALL%" echo   }
>> "%PS_UNWALL%" echo }
>> "%PS_UNWALL%" echo $defDat = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
>> "%PS_UNWALL%" echo if (Test-Path $defDat) {
>> "%PS_UNWALL%" echo   $rcDef = (Start-Process -FilePath 'reg.exe' -ArgumentList ('load HKU\WPM_TempHive "' + $defDat + '"') -Wait -NoNewWindow -PassThru).ExitCode
>> "%PS_UNWALL%" echo   if ($rcDef -eq 0) {
>> "%PS_UNWALL%" echo     try { Clear-UserHive 'Registry::HKEY_USERS\WPM_TempHive' }
>> "%PS_UNWALL%" echo     finally { [GC]::Collect(); [GC]::WaitForPendingFinalizers(); Start-Sleep -Milliseconds 250; Start-Process -FilePath 'reg.exe' -ArgumentList @('unload', 'HKU\WPM_TempHive') -Wait -NoNewWindow ^| Out-Null }
>> "%PS_UNWALL%" echo   }
>> "%PS_UNWALL%" echo }
>> "%PS_UNWALL%" echo $typeDef = 'using System; using System.Runtime.InteropServices; namespace Win32Api { public class Wallpaper { [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni); } }'
>> "%PS_UNWALL%" echo if (-not ([System.Management.Automation.PSTypeName]'Win32Api.Wallpaper').Type) { Add-Type -TypeDefinition $typeDef }
>> "%PS_UNWALL%" echo $mine = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').Wallpaper
>> "%PS_UNWALL%" echo if ($mine) { [Win32Api.Wallpaper]::SystemParametersInfo(0x0014, 0, $mine, 0x03) ^| Out-Null }
>> "%PS_UNWALL%" echo Write-Output ('Unlocked ' + $cleared + ' user profile(s) + Default User template.')
>> "%PS_UNWALL%" echo if ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop').NoChangingWallPaper -eq 1) { exit 1 }
>> "%PS_UNWALL%" echo if ($failed -gt 0) { exit 2 }
>> "%PS_UNWALL%" echo exit 0

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_UNWALL%"
set "RC=%errorlevel%"
del /q "%PS_UNWALL%" >nul 2>&1
if "%RC%"=="2" (
    echo Warning: One or more user profiles could not be unlocked.
    call :LOG_EVENT "WALLPAPER" "UNLOCK partial - some profiles failed"
    exit /b 1
)
if not "%RC%"=="0" (
    echo Error: Wallpaper unlock failed ^(exit code %RC%^).
    call :LOG_EVENT "WALLPAPER" "UNLOCK failed (RC=%RC%)"
    exit /b 1
)

echo.
echo Success: Wallpaper changing has been unlocked for ALL users!
call :LOG_EVENT "WALLPAPER" "UNLOCKED (All Users + Default)"
exit /b 0

:DO_SET_USB
set "USB_VAL=%~1"
reg add "HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR" /v Start /t REG_DWORD /d %USB_VAL% /f >nul 2>&1
if errorlevel 1 (
    echo Error: Failed to update USB Mass Storage setting.
    call :LOG_EVENT "USB" "FAILED setting Start=%USB_VAL%"
    exit /b 1
)
if "%USB_VAL%"=="4" (
    echo Success: USB Mass Storage is now BLOCKED for all users.
    echo Note: Already-connected drives may remain active until unplugged or restarted.
    call :LOG_EVENT "USB" "BLOCKED (Start=4)"
) else (
    echo Success: USB Mass Storage is now ALLOWED for all users.
    call :LOG_EVENT "USB" "ALLOWED (Start=3)"
)
exit /b 0

:VIEW_DIAGNOSTICS
cls
echo =========================================================
echo          FULL POLICY ^& SYSTEM DIAGNOSTICS
echo =========================================================
echo OS Edition: %WIN_EDITION%
echo.
echo [1] Application Identity Service (AppIDSvc):
sc.exe query AppIDSvc 2>nul | findstr /i "STATE" || echo   (Service not found)
reg query "HKLM\SYSTEM\CurrentControlSet\Services\AppIDSvc" /v Start 2>nul | find /i "Start" || echo   (Start value not found)
echo.
echo [2] Microsoft Store Registry Policy (HKLM):
reg query "HKLM\SOFTWARE\Policies\Microsoft\WindowsStore" /v RemoveWindowsStore 2>nul || echo   (Not set)
echo.
echo [3] AppLocker Appx Policy Summary:
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "try { [xml]$x = Get-AppLockerPolicy -Local -Xml -ErrorAction Stop; $apx = $null; foreach ($rc in $x.AppLockerPolicy.RuleCollection) { if ($rc.Type -eq 'Appx') { $apx = $rc } }; if ($apx) { '  EnforcementMode : ' + $apx.EnforcementMode; '  Rule Count      : ' + $apx.ChildNodes.Count; foreach ($r in $apx.ChildNodes) { '    - [' + $r.Action + '] ' + $r.Name } } else { '  (No Appx RuleCollection configured)' } } catch { '  (AppLocker unavailable or error)' }"
echo.
echo [4] Wallpaper Policy Keys:
echo   HKLM ActiveDesktop Lock:
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop" /v NoChangingWallPaper 2>nul || echo     (Not set)
echo   HKLM Enforced Wallpaper:
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v Wallpaper 2>nul || echo     (Not set)
echo   HKCU ActiveDesktop Lock:
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop" /v NoChangingWallPaper 2>nul || echo     (Not set)
echo   HKCU Current Wallpaper:
reg query "HKCU\Control Panel\Desktop" /v Wallpaper 2>nul || echo     (Not set)
echo.
echo [5] Lock Screen ^& USB Storage:
reg query "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" /v NoChangingLockScreen 2>nul || echo   Lock Screen Policy: (Not set)
reg query "HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR" /v Start 2>nul || echo   USBSTOR Start: (Not found)
echo =========================================================
goto RETURN_PAUSE

:REFRESH_EXPLORER
echo.
echo Updating system policies and refreshing the desktop...
gpupdate /force >nul 2>&1
RUNDLL32.EXE USER32.DLL,UpdatePerUserSystemParameters 1, True >nul 2>&1
exit /b 0

:RETURN_PAUSE
echo.
pause
goto MENU

:EXIT_CLEAN
echo.
echo Exiting...
exit /b 0

#:PSCODE
$ErrorActionPreference = 'Stop'
trap { Write-Host $_; exit 1 }
$win = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion'
$per = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization'
$csp = "$win\PersonalizationCSP"
$svc = 'HKLM:\SYSTEM\CurrentControlSet\Services'
$items = @(
  @('HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore', 'RemoveWindowsStore'),
  @("$win\Policies\ActiveDesktop", 'NoChangingWallPaper'),
  @("$win\Policies\System", 'NoDispBackgroundPage'),
  @("$win\Policies\System", 'Wallpaper'),
  @("$win\Policies\System", 'WallpaperStyle'),
  @($per, 'NoChangingLockScreen'),
  @($per, 'LockScreenImage'),
  @($csp, 'DesktopImageStatus'), @($csp, 'DesktopImagePath'), @($csp, 'DesktopImageUrl'),
  @($csp, 'LockScreenImageStatus'), @($csp, 'LockScreenImagePath'), @($csp, 'LockScreenImageUrl'),
  @("$svc\USBSTOR", 'Start'),
  @("$svc\AppIDSvc", 'Start')
)
function Set-Value($path, $name, $value, $type) {
  if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
  New-ItemProperty -Path $path -Name $name -Value $value -PropertyType $type -Force | Out-Null
}
function Remove-Value($path, $name) {
  $k = Get-Item -Path $path -ErrorAction SilentlyContinue
  if ($k -and ($k.GetValueNames() -contains $name)) { Remove-ItemProperty -Path $path -Name $name -Force }
}
switch ($env:WPM_ACTION) {
  'backup' {
    $dir = Join-Path $env:BACKUP_ROOT ($env:WPM_PREFIX + (Get-Date -Format 'yyyy-MM-dd_HHmmss_fff'))
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $vals = foreach ($i in $items) {
      $k = Get-Item -Path $i[0] -ErrorAction SilentlyContinue
      $v = $null; $type = $null
      if ($k -and ($k.GetValueNames() -contains $i[1])) {
        $v = $k.GetValue($i[1]); $type = "$($k.GetValueKind($i[1]))"
        if ($i[1] -in 'Wallpaper', 'LockScreenImage', 'LockScreenImagePath' -and (Test-Path -LiteralPath $v)) {
          Copy-Item -LiteralPath $v -Destination (Join-Path $dir ($i[1] + '.img')) -Force
        }
      }
      @{ p = $i[0]; n = $i[1]; v = $v; t = $type }
    }
    try { Get-AppLockerPolicy -Local -Xml | Set-Content -Path (Join-Path $dir 'AppLocker_Backup.xml') -Encoding UTF8 }
    catch { Write-Host 'Warning: AppLocker rules could not be saved. The rest of the backup continues.' }
    ConvertTo-Json -InputObject @($vals) | Set-Content -Path (Join-Path $dir 'values.json') -Encoding UTF8
    Write-Host "Backup saved to: $dir"
  }
  'restore' {
    $dir = $env:RESTORE_DIR
    $vals = Get-Content -Raw -Path (Join-Path $dir 'values.json') | ConvertFrom-Json
    $xml = Join-Path $dir 'AppLocker_Backup.xml'
    if (Test-Path -LiteralPath $xml) { Set-AppLockerPolicy -XmlPolicy $xml }
    else { Write-Host 'Warning: this backup has no AppLocker rules, so they were not changed.' }
    foreach ($x in $vals) {
      try {
        if ($null -eq $x.t) { Remove-Value $x.p $x.n } else { Set-Value $x.p $x.n $x.v $x.t }
      } catch {
        if ($x.p -notlike '*AppIDSvc') { throw }
        Write-Host 'Note: the AppIDSvc start type is protected and was not changed.'
      }
      $img = Join-Path $dir ($x.n + '.img')
      if ($x.t -and (Test-Path -LiteralPath $img)) {
        New-Item -ItemType Directory -Path (Split-Path $x.v) -Force | Out-Null
        Copy-Item -LiteralPath $img -Destination $x.v -Force
      }
    }
  }
  'lockscreen' {
    $f = Join-Path $env:SYS_WALL_DIR 'lock.jpg'
    Set-Value $per 'LockScreenImage' $f 'String'
    Set-Value $per 'NoChangingLockScreen' 1 'DWord'
    Set-Value $csp 'LockScreenImagePath' $f 'String'
    Set-Value $csp 'LockScreenImageUrl' $f 'String'
    Set-Value $csp 'LockScreenImageStatus' 1 'DWord'
  }
  'unlockscreen' {
    Remove-Value $per 'LockScreenImage'
    Remove-Value $per 'NoChangingLockScreen'
    foreach ($n in 'LockScreenImagePath', 'LockScreenImageUrl', 'LockScreenImageStatus') { Remove-Value $csp $n }
  }
  default { exit 1 }
}
exit 0
