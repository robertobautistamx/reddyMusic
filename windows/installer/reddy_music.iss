; Script de Inno Setup para generar el instalador .exe de Reddy Music (Windows x64)
; Requisitos previos:
;   1. Ejecutar: flutter build windows --release
;   2. Compilar este script con Inno Setup (iscc windows\installer\reddy_music.iss)

#define MyAppName "Reddy Music"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Reddy Music"
#define MyAppExeName "reddy_music.exe"

[Setup]
AppId={{B48A1E92-6F1D-4E53-9A4C-2F84D6E1C901}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
AllowNoIcons=yes
OutputDir=..\..\dist
OutputBaseFilename=ReddyMusic-Setup-{#MyAppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Incluye el ejecutable, Flutter engine, plugins nativos y libmpv dinámica (LGPL v3).
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
