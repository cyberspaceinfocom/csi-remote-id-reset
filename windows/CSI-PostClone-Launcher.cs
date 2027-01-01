using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;

namespace CSIPostCloneToolkit
{
    internal static class Program
    {
        [STAThread]
        private static int Main()
        {
            string tempScript = Path.Combine(Path.GetTempPath(), "CSI-PostClone-Toolkit-" + Guid.NewGuid().ToString("N") + ".ps1");
            try
            {
                Assembly asm = Assembly.GetExecutingAssembly();
                using (Stream stream = asm.GetManifestResourceStream("CSI-PostClone-Toolkit.ps1"))
                {
                    if (stream == null)
                    {
                        throw new InvalidOperationException("Embedded toolkit resource not found.");
                    }
                    using (StreamReader reader = new StreamReader(stream, Encoding.UTF8))
                    {
                        File.WriteAllText(tempScript, reader.ReadToEnd(), Encoding.UTF8);
                    }
                }

                ProcessStartInfo psi = new ProcessStartInfo
                {
                    FileName = "powershell.exe",
                    Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + tempScript + "\"",
                    UseShellExecute = false,
                    CreateNoWindow = true
                };

                using (Process proc = Process.Start(psi))
                {
                    if (proc != null)
                    {
                        proc.WaitForExit();
                        return proc.ExitCode;
                    }
                }
                return 0;
            }
            catch (Exception ex)
            {
                System.Windows.Forms.MessageBox.Show(
                    "Failed to launch CSI Post-Clone Toolkit:\n\n" + ex.Message,
                    "CSI Post-Clone Toolkit",
                    System.Windows.Forms.MessageBoxButtons.OK,
                    System.Windows.Forms.MessageBoxIcon.Error
                );
                return 1;
            }
            finally
            {
                try
                {
                    if (File.Exists(tempScript))
                    {
                        File.Delete(tempScript);
                    }
                }
                catch { }
            }
        }
    }
}
