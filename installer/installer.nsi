; Per-user installer: no administrator rights. Built by scripts/dist.ps1.
Unicode true
!include "MUI2.nsh"

!define NAME "Santo André em jogo"
!define EXE "SantoAndreEmJogo.exe"
!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\SantoAndreEmJogo"

Name "${NAME}"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\SantoAndreEmJogo"
InstallDirRegKey HKCU "${UNINSTALL_KEY}" "InstallLocation"
RequestExecutionLevel user
SetCompressor /SOLID lzma
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "FileDescription" "Instalador de ${NAME}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Licença MIT"

!define MUI_ICON "..\client\icon.ico"
!define MUI_UNICON "..\client\icon.ico"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${SOURCE}\LICENSE.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

; A running game would keep old files in place and mix versions.
!macro RequireGameClosed
  ${If} ${FileExists} "$INSTDIR\${EXE}"
    ClearErrors
    FileOpen $0 "$INSTDIR\${EXE}" a
    ${If} ${Errors}
      MessageBox MB_OK|MB_ICONSTOP "Feche o ${NAME} e tente de novo." /SD IDOK
      SetErrorLevel 2
      Abort
    ${EndIf}
    FileClose $0
  ${EndIf}
!macroend

Section "Jogo"
  !insertmacro RequireGameClosed
  SetOutPath "$INSTDIR"
  File "${SOURCE}\*.*"
  WriteUninstaller "$INSTDIR\Desinstalar.exe"
  CreateShortcut "$SMPROGRAMS\${NAME}.lnk" "$INSTDIR\${EXE}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\${EXE}"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Desinstalar.exe"'
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
SectionEnd

; Removes only what was installed. Anything else in the folder stays.
Section "Uninstall"
  !insertmacro RequireGameClosed
  Delete "$INSTDIR\${EXE}"
  Delete "$INSTDIR\SantoAndreEmJogo.pck"
  Delete "$INSTDIR\santo_andre_bridge.dll"
  Delete "$INSTDIR\santo-andre-server.exe"
  Delete "$INSTDIR\santo-andre-atualizador.exe"
  Delete "$INSTDIR\santo-andre-web.pak"
  Delete "$INSTDIR\*.antigo"
  Delete "$INSTDIR\atualizacao.log"
  Delete "$INSTDIR\LICENSE.txt"
  Delete "$INSTDIR\LICENCAS-DE-TERCEIROS.txt"
  Delete "$INSTDIR\GUIA-DE-REDE.txt"
  Delete "$INSTDIR\Desinstalar.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${NAME}.lnk"
  DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
