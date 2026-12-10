; Külden Doğan: Arkon'un Öfkesi — Inno Setup kurulum betiği
; Derleme: önce Godot ile build/KuldenDogan.exe dışa aktarılır, sonra:
;   ISCC.exe installer\setup.iss
; Çıktı: build\Kulden-Dogan-Setup.exe

#define AppName "Külden Doğan: Arkon'un Öfkesi"
; Sürüm, yayın betiğinden /DAppVersion=x.y.z ile verilebilir
#ifndef AppVersion
  #define AppVersion "1.1.0"
#endif
#define AppExe "KuldenDogan.exe"
; Kısayol ve klasör adlarında ":" kullanılamaz
#define ShortName "Külden Doğan - Arkon'un Öfkesi"

[Setup]
AppId={{7E3B2A61-5C1D-4F7A-9B6E-2D8C4A1F0E55}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Külden Doğan
DefaultDirName={autopf}\Kulden Dogan
DefaultGroupName={#ShortName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=..\build
OutputBaseFilename=Kulden-Dogan-Setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
; Otomatik güncelleme: açık oyunu kapatıp üzerine kurar
CloseApplications=force
RestartApplications=no
UsePreviousAppDir=yes
UsePreviousTasks=yes

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\{#AppExe}"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; DestName: "BENIOKU.md"; Flags: ignoreversion

[Icons]
Name: "{group}\{#ShortName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\{cm:UninstallProgram,{#ShortName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#ShortName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
; Sessiz kurulum (otomatik güncelleme) bitince oyunu yeniden aç
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: WizardSilent
