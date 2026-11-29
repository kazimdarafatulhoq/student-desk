; Inno Setup 6 script — builds StudentDeskSetup.exe for client PCs.
; Run installer\Publish-ClientSetup.ps1 (it publishes the app, then this script).

#define MyAppName "Student Desk"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Fouzdarhat Safiria Dakhil Madrasah"
#define MyAppExeName "StudentManagement.Desktop.exe"

[Setup]
AppId={{8C3E5A1B-6F21-4D9A-9E44-A1B2C3D4E5F6}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\StudentDesk
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=..\artifacts\installer
OutputBaseFilename=StudentDeskSetup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=admin
UninstallDisplayIcon={app}\{#MyAppExeName}
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a Desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: checkedonce

[Files]
Source: "..\artifacts\client\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall {#MyAppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

[Code]
var
  SqlPage: TInputQueryWizardPage;

procedure InitializeWizard;
begin
  SqlPage := CreateInputQueryPage(wpSelectDir,
    'SQL Server',
    'This PC will connect to the school database.',
    'Enter the SQL Server used by Student Desk. Use the server PC name or IP. Leave as localhost if SQL Server is on this same PC.');
  SqlPage.Add('SQL Server name or IP:', False);
  SqlPage.Add('SQL User:', False);
  SqlPage.Add('SQL Password:', True);
  SqlPage.Values[0] := 'localhost';
  SqlPage.Values[1] := 'sa';
end;

function XmlEscape(const Value: String): String;
begin
  Result := Value;
  StringChangeEx(Result, '&', '&amp;', True);
  StringChangeEx(Result, '<', '&lt;', True);
  StringChangeEx(Result, '>', '&gt;', True);
  StringChangeEx(Result, '"', '&quot;', True);
end;

procedure WriteAppConfig;
var
  CfgPath: String;
  Server, UserName, Password, Cs: String;
  Lines: TArrayOfString;
begin
  Server := Trim(SqlPage.Values[0]);
  UserName := Trim(SqlPage.Values[1]);
  Password := SqlPage.Values[2];
  if Server = '' then
    Server := 'localhost';
  if UserName = '' then
    UserName := 'sa';

  Cs := 'Data Source=' + Server +
        ';Initial Catalog=StudentManagementSDB;User Id=' + UserName +
        ';Password=' + Password +
        ';TrustServerCertificate=True;MultipleActiveResultSets=True;';
  Cs := XmlEscape(Cs);

  SetArrayLength(Lines, 17);
  Lines[0] := '<?xml version="1.0" encoding="utf-8" ?>';
  Lines[1] := '<configuration>';
  Lines[2] := '  <connectionStrings>';
  Lines[3] := '    <add name="StudentManagementDb"';
  Lines[4] := '         connectionString="' + Cs + '"';
  Lines[5] := '         providerName="System.Data.SqlClient" />';
  Lines[6] := '    <add name="StudentManagementSDB"';
  Lines[7] := '         connectionString="' + Cs + '"';
  Lines[8] := '         providerName="System.Data.SqlClient" />';
  Lines[9] := '  </connectionStrings>';
  Lines[10] := '  <appSettings>';
  Lines[11] := '    <add key="InstitutionName" value="Fouzdarhat Safiria Dakhil Madrasah" />';
  Lines[12] := '    <add key="InstitutionCampus" value="Fouzdarhat, Chittagong, Bangladesh, 4317" />';
  Lines[13] := '    <add key="AcademicSession" value="2025-2026" />';
  Lines[14] := '    <add key="OfflineMode" value="false" />';
  Lines[15] := '  </appSettings>';
  Lines[16] := '</configuration>';

  CfgPath := ExpandConstant('{app}\StudentManagement.Desktop.dll.config');
  SaveStringsToFile(CfgPath, Lines, False);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    WriteAppConfig;
end;
