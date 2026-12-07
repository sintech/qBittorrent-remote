; SPDX-License-Identifier: GPL-2.0-or-later

Unicode true
ManifestDPIAwareness PerMonitorV2,System
SetCompressor /SOLID LZMA
RequestExecutionLevel user

!include MUI2.nsh
!include LogicLib.nsh
!include FileFunc.nsh
!include Sections.nsh
!include WinVer.nsh
!include x64.nsh

!define APP_NAME "qBittorrent Remote"
!define APP_EXE "qbittorrent-remote.exe"
!define RUN_KEY "Software\Microsoft\Windows\CurrentVersion\Run"
!define STARTUP_COMMAND '$\"$INSTDIR\${APP_EXE}$\"'
!define INSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\qBittorrent Remote"
!define CAPABILITIES "Software\qBittorrent\qBittorrent-remote\Capabilities"
!define CLASSES "Software\Classes"
!define TORRENT_ID "qBittorrent.Remote.Torrent"
!define MAGNET_ID "qBittorrent.Remote.Magnet"
!define OPEN_COMMAND '$\"$INSTDIR\${APP_EXE}$\" -- $\"%1$\"'
!define APP_ICON "${__FILEDIR__}\..\..\src\remote\assets\qbittorrent-remote.ico"

Name "${APP_NAME} ${REMOTE_VERSION} x64"
OutFile "${SETUP_FILE}"
InstallDir "$LOCALAPPDATA\Programs\${APP_NAME}"
InstallDirRegKey HKCU "${INSTALL_KEY}" "InstallLocation"
VIProductVersion "${REMOTE_VERSION}.0"
VIAddVersionKey "ProductName" "${APP_NAME}"
VIAddVersionKey "FileDescription" "${APP_NAME} Setup"
VIAddVersionKey "FileVersion" "${REMOTE_VERSION}"
VIAddVersionKey "ProductVersion" "${REMOTE_VERSION}"
VIAddVersionKey "LegalCopyright" "Copyright (C) The qBittorrent and qBittorrent Remote contributors"

!define MUI_ABORTWARNING
!define MUI_ICON "${APP_ICON}"
!define MUI_UNICON "${APP_ICON}"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP_EXE}"
!define MUI_FINISHPAGE_RUN_NOTCHECKED

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${__FILEDIR__}\license.txt"
!insertmacro MUI_PAGE_COMPONENTS
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE ValidateInstallDirectory
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

!addplugindir /x86-unicode "${PLUGIN_DIR}"

Var PreviousDir

Function ValidateInstallDirectory
  ${If} $PreviousDir != ""
  ${AndIf} $PreviousDir != $INSTDIR
    MessageBox MB_OK|MB_ICONEXCLAMATION "Uninstall the existing copy before choosing another folder. Your profiles and settings will be kept." /SD IDOK
    SetErrorLevel 1
    Abort
  ${EndIf}
  ${If} $PreviousDir == ""
  ${AndIf} ${FileExists} "$INSTDIR\*.*"
    FindFirst $0 $1 "$INSTDIR\*"
    ${While} $1 != ""
      ${If} $1 != "."
      ${AndIf} $1 != ".."
        FindClose $0
        MessageBox MB_OK|MB_ICONEXCLAMATION "Choose an empty folder for ${APP_NAME}." /SD IDOK
        SetErrorLevel 1
        Abort
      ${EndIf}
      FindNext $0 $1
    ${EndWhile}
    FindClose $0
  ${EndIf}
FunctionEnd

!macro CheckRunning
  ${If} ${FileExists} "$INSTDIR\${APP_EXE}"
    ${Do}
      FindProcDLL::FindProc "$INSTDIR\${APP_EXE}"
      ${If} $R0 == 0
        ${ExitDo}
      ${EndIf}
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "Close ${APP_NAME} before continuing." /SD IDCANCEL IDRETRY +3
      SetErrorLevel 1
      Abort
    ${Loop}
  ${EndIf}
!macroend

Section "${APP_NAME} (required)" MainSection
  SectionIn RO
  Call ValidateInstallDirectory
  !insertmacro CheckRunning
  ${If} $PreviousDir != ""
    ; Use the old manifest to remove dependencies that changed between versions.
    SetOutPath "$TEMP"
    ClearErrors
    ExecWait '"$PreviousDir\uninstall.exe" /S _?=$PreviousDir' $0
    ${If} ${Errors}
    ${OrIf} $0 != 0
      MessageBox MB_OK|MB_ICONSTOP "Could not remove the previous installation." /SD IDOK
      SetErrorLevel 1
      Abort
    ${EndIf}
    Delete "$PreviousDir\uninstall.exe"
  ${EndIf}

  SetOutPath "$INSTDIR"
  File /r "${PAYLOAD_DIR}\*"
  WriteUninstaller "$INSTDIR\uninstall.exe"

  WriteRegStr HKCU "${INSTALL_KEY}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKCU "${INSTALL_KEY}" "DisplayVersion" "${REMOTE_VERSION}"
  WriteRegStr HKCU "${INSTALL_KEY}" "DisplayIcon" '"$INSTDIR\${APP_EXE}",0'
  WriteRegStr HKCU "${INSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${INSTALL_KEY}" "Publisher" "qBittorrent Remote contributors"
  WriteRegStr HKCU "${INSTALL_KEY}" "URLInfoAbout" "https://github.com/sintech/qBittorrent-remote"
  WriteRegStr HKCU "${INSTALL_KEY}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${INSTALL_KEY}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${INSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${INSTALL_KEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  WriteRegDWORD HKCU "${INSTALL_KEY}" "EstimatedSize" $0
SectionEnd

Section "Start menu shortcut"
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
SectionEnd

Section /o "Desktop shortcut"
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
SectionEnd

Section /o "Start ${APP_NAME} on Windows start up" StartupSection
  WriteRegStr HKCU "${RUN_KEY}" "${APP_NAME}" "${STARTUP_COMMAND}"
SectionEnd

Section "Register as an option for .torrent files and magnet links"
  ; Keep these identifiers in sync with src/remote/activation.cpp.
  WriteRegStr HKCU "${CLASSES}\${TORRENT_ID}" "" "BitTorrent file (${APP_NAME})"
  WriteRegStr HKCU "${CLASSES}\${TORRENT_ID}\DefaultIcon" "" '"$INSTDIR\${APP_EXE}",-102'
  WriteRegStr HKCU "${CLASSES}\${TORRENT_ID}\shell\open\command" "" "${OPEN_COMMAND}"
  WriteRegStr HKCU "${CLASSES}\.torrent\OpenWithProgids" "${TORRENT_ID}" ""
  WriteRegStr HKCU "${CLASSES}\Applications\${APP_EXE}" "FriendlyAppName" "${APP_NAME}"
  WriteRegStr HKCU "${CLASSES}\Applications\${APP_EXE}\SupportedTypes" ".torrent" ""
  WriteRegStr HKCU "${CLASSES}\Applications\${APP_EXE}\shell\open\command" "" "${OPEN_COMMAND}"

  WriteRegStr HKCU "${CLASSES}\${MAGNET_ID}" "" "Magnet link (${APP_NAME})"
  WriteRegStr HKCU "${CLASSES}\${MAGNET_ID}" "URL Protocol" ""
  WriteRegStr HKCU "${CLASSES}\${MAGNET_ID}\DefaultIcon" "" '"$INSTDIR\${APP_EXE}",-101'
  WriteRegStr HKCU "${CLASSES}\${MAGNET_ID}\shell\open\command" "" "${OPEN_COMMAND}"
  ClearErrors
  ReadRegStr $0 HKCU "${CLASSES}\magnet" "URL Protocol"
  ${If} ${Errors}
    WriteRegStr HKCU "${CLASSES}\magnet" "URL Protocol" ""
  ${EndIf}
  WriteRegStr HKCU "${CLASSES}\magnet\OpenWithProgids" "${MAGNET_ID}" ""

  WriteRegStr HKCU "${CAPABILITIES}" "ApplicationName" "${APP_NAME}"
  WriteRegStr HKCU "${CAPABILITIES}" "ApplicationDescription" "qBittorrent desktop remote client"
  WriteRegStr HKCU "${CAPABILITIES}" "ApplicationIcon" '"$INSTDIR\${APP_EXE}",-101'
  WriteRegStr HKCU "${CAPABILITIES}\FileAssociations" ".torrent" "${TORRENT_ID}"
  WriteRegStr HKCU "${CAPABILITIES}\URLAssociations" "magnet" "${MAGNET_ID}"
  WriteRegStr HKCU "Software\RegisteredApplications" "${APP_NAME}" "${CAPABILITIES}"
  System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
SectionEnd

Function .onInit
  SetShellVarContext current
  SetRegView 64
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWaaS} 1809
    MessageBox MB_OK|MB_ICONSTOP "${APP_NAME} requires 64-bit Windows 10 (version 1809) or later." /SD IDOK
    SetErrorLevel 1
    Quit
  ${EndIf}
  ReadRegStr $PreviousDir HKCU "${INSTALL_KEY}" "InstallLocation"
  ${If} ${FileExists} "$PreviousDir\uninstall.exe"
    ReadRegStr $0 HKCU "${RUN_KEY}" "${APP_NAME}"
    ${If} $0 == '$\"$PreviousDir\${APP_EXE}$\"'
      !insertmacro SelectSection ${StartupSection}
    ${EndIf}
  ${Else}
    StrCpy $PreviousDir ""
  ${EndIf}
FunctionEnd

Function .onInstSuccess
  SetErrorLevel 0
FunctionEnd

Function un.onInit
  SetShellVarContext current
  SetRegView 64
FunctionEnd

Section "Uninstall"
  !insertmacro CheckRunning
  ReadRegStr $0 HKCU "${RUN_KEY}" "${APP_NAME}"
  ${If} $0 == "${STARTUP_COMMAND}"
    DeleteRegValue HKCU "${RUN_KEY}" "${APP_NAME}"
  ${EndIf}
  ReadRegStr $0 HKCU "${CLASSES}\${TORRENT_ID}\shell\open\command" ""
  ${If} $0 == "${OPEN_COMMAND}"
    DeleteRegValue HKCU "Software\RegisteredApplications" "${APP_NAME}"
    DeleteRegKey HKCU "${CAPABILITIES}"
    DeleteRegKey HKCU "${CLASSES}\${TORRENT_ID}"
    DeleteRegKey HKCU "${CLASSES}\${MAGNET_ID}"
    DeleteRegKey HKCU "${CLASSES}\Applications\${APP_EXE}"
    DeleteRegValue HKCU "${CLASSES}\.torrent\OpenWithProgids" "${TORRENT_ID}"
    DeleteRegValue HKCU "${CLASSES}\magnet\OpenWithProgids" "${MAGNET_ID}"
    System::Call 'shell32::SHChangeNotify(i 0x08000000, i 0, p 0, p 0)'
  ${EndIf}
  DeleteRegKey HKCU "${INSTALL_KEY}"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"
  Delete "$DESKTOP\${APP_NAME}.lnk"

  SetOutPath "$TEMP"
  !include "${REMOVE_PAYLOAD}"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
