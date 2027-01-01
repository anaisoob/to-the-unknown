; Windows installer of the game (Inno Setup 6.3 or newer), made by tools/export.sh from
; build/windows:
;   ISCC.exe /DAppVersion=0.1.0 /DSourceDir=<build>\windows /DOutputDir=<build> windows-installer.iss
; It asks first: for the current user only (no administrator, into
; %LOCALAPPDATA%\Programs\To The Unknown, the default) or for all users (administrator, into
; C:\Program Files\To The Unknown); /CURRENTUSER or /ALLUSERS choose without asking. A Start
; menu entry, an optional desktop icon and an uninstaller. A new version installs over the
; old one. Saved games and settings are not in the game's folder (Godot keeps them in
; %APPDATA%\to-the-unknown) and stay.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\build"
#endif

[Setup]
; the same AppId for every version: Windows sees an update, not a second game
AppId={{97C460F0-1F1D-4864-A6C3-B5D6E33C5903}
AppName=To The Unknown
AppVersion={#AppVersion}
AppVerName=To The Unknown {#AppVersion}
AppPublisher=anaisoob
AppPublisherURL=https://github.com/anaisoob/to-the-unknown
AppSupportURL=https://github.com/anaisoob/to-the-unknown/issues
DefaultDirName={autopf}\To The Unknown
DefaultGroupName=To The Unknown
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\gen\gui\icon.ico
UninstallDisplayIcon={app}\ToTheUnknown.exe
; no LicenseFile page: nobody has to accept a free licence to play; the texts are installed
; beside the game (LICENSE.txt, licenses)
OutputDir={#OutputDir}
; with the version, as the other downloads (tools/package.sh, tools/release_names.py)
OutputBaseFilename=ToTheUnknown-{#AppVersion}-windows-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "de"; MessagesFile: "compiler:Languages\German.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\ToTheUnknown.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\ToTheUnknown.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\licenses\*"; DestDir: "{app}\licenses"; Flags: ignoreversion recursesubdirs

[InstallDelete]
; files of an older version that this one no longer has
Type: filesandordirs; Name: "{app}\licenses"

[Icons]
Name: "{autoprograms}\To The Unknown"; Filename: "{app}\ToTheUnknown.exe"
Name: "{autodesktop}\To The Unknown"; Filename: "{app}\ToTheUnknown.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\ToTheUnknown.exe"; Description: "{cm:LaunchProgram,To The Unknown}"; Flags: nowait postinstall skipifsilent
