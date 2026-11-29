using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace StudentManagement.Setup
{
    internal static class Program
    {
        private const string ProductName = "Student Desk";
        private const string ExeName = "StudentManagement.Desktop.exe";

        [STAThread]
        private static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            try
            {
                var payload = FindLatestVersionFolder(AppContext.BaseDirectory);
                var installDir = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "StudentDesk");

                Directory.CreateDirectory(installDir);
                CopyDirectory(payload, installDir);

                var exe = Path.Combine(installDir, ExeName);
                if (!File.Exists(exe))
                    throw new FileNotFoundException("Installed application was not found.", exe);

                CreateDesktopShortcut(exe, installDir);
                Process.Start(new ProcessStartInfo { FileName = exe, UseShellExecute = true, WorkingDirectory = installDir });
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    ex.Message + "\n\nKeep setup.exe, StudentManagement.Desktop.application, index.html, and the Application Files folder together.",
                    ProductName + " Setup",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
            }
        }

        private static string FindLatestVersionFolder(string setupDir)
        {
            var appFiles = Path.Combine(setupDir, "Application Files");
            if (!Directory.Exists(appFiles))
                throw new DirectoryNotFoundException("Application Files folder was not found next to setup.exe.");

            var latest = Directory.GetDirectories(appFiles)
                .Select(d => new DirectoryInfo(d))
                .Select(d => new
                {
                    Dir = d,
                    Payload = ResolvePayload(d)
                })
                .Where(x => x.Payload != null)
                .OrderByDescending(x => ParseRevision(x.Dir.Name))
                .FirstOrDefault();

            if (latest is null)
                throw new DirectoryNotFoundException("No version folder was found under Application Files.");

            return latest.Payload!;
        }

        private static string? ResolvePayload(DirectoryInfo versionDir)
        {
            var resources = Path.Combine(versionDir.FullName, "Resources");
            if (File.Exists(Path.Combine(resources, ExeName)))
                return resources;
            if (File.Exists(Path.Combine(versionDir.FullName, ExeName)))
                return versionDir.FullName;
            return null;
        }

        private static int ParseRevision(string folderName)
        {
            var i = folderName.LastIndexOf('_');
            if (i < 0 || i == folderName.Length - 1)
                return 0;
            return int.TryParse(folderName.Substring(i + 1), out var n) ? n : 0;
        }

        private static void CopyDirectory(string source, string dest)
        {
            foreach (var dir in Directory.GetDirectories(source, "*", SearchOption.AllDirectories))
                Directory.CreateDirectory(dir.Replace(source, dest));

            foreach (var file in Directory.GetFiles(source, "*", SearchOption.AllDirectories))
            {
                var target = file.Replace(source, dest);
                Directory.CreateDirectory(Path.GetDirectoryName(target)!);
                File.Copy(file, target, overwrite: true);
            }
        }

        private static void CreateDesktopShortcut(string exePath, string workingDir)
        {
            var desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            var linkPath = Path.Combine(desktop, ProductName + ".lnk");
            var shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType is null)
                return;

            dynamic shell = Activator.CreateInstance(shellType)!;
            dynamic shortcut = shell.CreateShortcut(linkPath);
            shortcut.TargetPath = exePath;
            shortcut.WorkingDirectory = workingDir;
            shortcut.Description = ProductName;
            shortcut.Save();
        }
    }
}
