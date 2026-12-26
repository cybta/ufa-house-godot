[Setup]
AppId={{E0080E1E-2828-4208-B3ED-0AF0F30FC879}
AppName=theHouses
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersion}.0
DefaultDirName={localappdata}\Programs\theHouses
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=Output
OutputBaseFilename=theHousesSetup-{#AppVersion}
Compression=lzma2/fast
WizardStyle=modern
UninstallDisplayIcon={app}\theHouses.exe

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[InstallDelete]
Type: files; Name: "{userprograms}\Ufa House.lnk"; Check: IsLegacyUpgrade
Type: files; Name: "{userdesktop}\Ufa House.lnk"; Check: IsLegacyUpgrade

[Files]
Source: "build\theHouses.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\theHouses.pck"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\theHouses"; Filename: "{app}\theHouses.exe"
Name: "{userdesktop}\theHouses"; Filename: "{app}\theHouses.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\theHouses.exe"; Description: "Launch theHouses"; Flags: nowait postinstall skipifsilent

[Code]
function IsLegacyUpgrade: Boolean;
begin
  Result := FileExists(ExpandConstant('{app}\UfaHouse.exe'));
end;
