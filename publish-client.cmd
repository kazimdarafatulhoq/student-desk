@echo off
setlocal
cd /d "%~dp0"

echo Publishing Student Desk client installer...
dotnet publish "src\StudentManagement.Desktop\StudentManagement.Desktop.csproj" -c Release /p:PublishProfile=ClientInstaller
if errorlevel 1 (
  echo Publish failed.
  exit /b 1
)

echo.
echo Output folder:
echo   artifacts\publish\
echo     setup.exe
echo     StudentManagement.Desktop.application
echo     index.html
echo     Application Files\StudentManagement.Desktop_1_0_0_N\
echo.
echo Copy that whole folder to the client PC and run setup.exe
endlocal
