using System; using System.Diagnostics; using System.Drawing; using System.IO; using System.Reflection;
using System.Security.Principal; using System.Text; using System.Threading; using System.Windows.Forms;
using Microsoft.Win32;

class App : Form {
    static string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"WindowsPolicyManager\Portable");
    static string Bat { get { return Path.Combine(Dir, "WindowsPolicyManager.bat"); } }
    TextBox log; PictureBox thumb; Label chosen;
    static string Active { get { return Path.Combine(Dir, "image.jpg"); } } FlowLayoutPanel side; bool busy;

    [STAThread] static void Main(string[] args) {
        Application.EnableVisualStyles();
        bool preview = args.Length > 0 && args[0] == "/preview";
        if (!preview && !new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator)) {
            try { Process.Start(new ProcessStartInfo(Application.ExecutablePath) { Verb = "runas", UseShellExecute = true }); }
            catch (Exception) { MessageBox.Show("Administrator rights are required."); }
            return;
        }
        if (!preview) try { Extract(); } catch (Exception e) { MessageBox.Show("Cannot prepare files: " + e.Message); return; }
        Application.Run(new App(preview));
    }

    static void Extract() {
        Directory.CreateDirectory(Dir);
        using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("wpm.bat"))
        using (var f = File.Create(Bat)) s.CopyTo(f);
        foreach (var n in new[] { "image.jpg", "lock.jpg" }) {
            var src = Path.Combine(Application.StartupPath, n); var dst = Path.Combine(Dir, n);
            if (File.Exists(src)) File.Copy(src, dst, true); else File.Delete(dst);
        }
    }

    App(bool preview) {
        Text = "Windows Policy Manager 9.9 (Portable)"; ClientSize = new Size(940, 660); MinimumSize = new Size(820, 500);
        Font = new Font("Segoe UI", 9f); StartPosition = FormStartPosition.CenterScreen;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch (Exception) { }
        log = new TextBox { Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Both, WordWrap = false, Dock = DockStyle.Fill, Font = new Font("Consolas", 9.5f), BackColor = Color.FromArgb(24, 24, 32), ForeColor = Color.Gainsboro };
        side = new FlowLayoutPanel { Dock = DockStyle.Left, Width = 340, FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true, Padding = new Padding(8) };
        var head = new Label { Dock = DockStyle.Top, Height = 56, Text = "Windows Policy Manager\nDeveloper GitHub: manispaces    |    Use at your own risk", ForeColor = Color.White, BackColor = Color.FromArgb(0, 90, 158), TextAlign = ContentAlignment.MiddleCenter, Font = new Font("Segoe UI", 11f, FontStyle.Bold) };
        Controls.Add(log); Controls.Add(side); Controls.Add(head);

        Group("Wallpaper picture", Color.FromArgb(180, 90, 0));
        chosen = new Label { Width = 300, Height = 34 };
        thumb = new PictureBox { Width = 300, Height = 140, SizeMode = PictureBoxSizeMode.Zoom, BorderStyle = BorderStyle.FixedSingle };
        side.Controls.Add(chosen); side.Controls.Add(thumb);
        Btn("Choose picture...", ChoosePicture);
        ShowPicture();
        Group("Store and wallpaper", Color.FromArgb(0, 102, 140));
        Cmd("Block Store + lock wallpaper", "/block-all"); Cmd("Unblock Store + unlock wallpaper", "/unblock-all");
        Cmd("Block Microsoft Store", "/block-store"); Cmd("Restore Microsoft Store", "/restore-store");
        Cmd("Lock wallpaper", "/lock-wallpaper");
        Cmd("Unlock wallpaper", "/unlock-wallpaper");
        Group("Lock screen and USB", Color.FromArgb(128, 40, 128));
        Btn("Lock / unlock lock screen changes", ToggleLockScreen); Btn("Choose picture for lock screen...", PickLockScreen);
        Cmd("Remove lock screen picture", "/unlock-screen"); Cmd("Block USB storage", "/block-usb"); Cmd("Allow USB storage", "/allow-usb");
        Group("Check, backup and system", Color.FromArgb(30, 110, 40));
        Cmd("Show status", "/status"); Cmd("Save a backup", "/backup"); Cmd("Restore latest backup", "/restore-backup");
        Cmd("Reapply wallpaper at startup: ON", "/enable-startup"); Cmd("Reapply wallpaper at startup: OFF", "/disable-startup");
        Btn("View log", ShowLog);
        Btn("Restart PC", delegate { if (Ask("Restart the PC now? Unsaved work will be lost.")) try { Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "shutdown.exe"), "/r /t 0") { UseShellExecute = false, CreateNoWindow = true }); }
            catch (Exception e) { Write("Error: could not restart. " + e.Message); } });

        FormClosing += (s, e) => { if (busy) { e.Cancel = true; MessageBox.Show("Please wait for the current task to finish."); } };
        if (preview) { side.Enabled = false; Write("Preview mode: buttons are disabled."); } else Shown += (s, e) => Run("/status");
    }

    void Group(string text, Color c) { side.Controls.Add(new Label { Text = text, Width = 300, Height = 26, ForeColor = c, Font = new Font("Segoe UI", 10f, FontStyle.Bold), TextAlign = ContentAlignment.BottomLeft }); }
    void Btn(string text, Action act) { var b = new Button { Text = text, Width = 300, Height = 30 }; b.Click += (s, e) => act(); side.Controls.Add(b); }
    void Cmd(string text, string args) { Btn(text, delegate { if (args == "/status" || Ask(text + "?")) Run(args); }); }
    bool Ask(string q) { return MessageBox.Show(q, "Confirm", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2) == DialogResult.Yes; }
    void Write(string s) { log.AppendText(s + Environment.NewLine); }

    string Pick() { using (var d = new OpenFileDialog { Filter = "Pictures|*.jpg;*.jpeg;*.png;*.bmp" }) return d.ShowDialog() == DialogResult.OK ? d.FileName : null; }
    void ShowPicture() {
        var old = thumb.Image; thumb.Image = null; if (old != null) old.Dispose();
        bool has = File.Exists(Active);
        chosen.Text = has ? "Your picture will be used when you lock the wallpaper." : "No picture chosen. The Windows default will be used.";
        if (has) try { thumb.Image = Image.FromStream(new MemoryStream(File.ReadAllBytes(Active))); }
        catch (Exception) { chosen.Text = "The picture cannot be read. Choose another one."; }
    }
    void ChoosePicture() {
        var p = Pick(); if (p == null) return;
        try {
            byte[] jpg;
            using (var img = Image.FromFile(p)) using (var m = new MemoryStream()) { img.Save(m, System.Drawing.Imaging.ImageFormat.Jpeg); jpg = m.ToArray(); }
            File.WriteAllBytes(Active, jpg);
            Write("Picture chosen. Click 'Lock wallpaper' or 'Block Store + lock wallpaper' to apply it.");
        } catch (Exception e) { Write("Error: could not use that picture. " + e.Message); }
        ShowPicture();
    }
    void PickLockScreen() {
        var p = Pick(); if (p == null || !Ask("Set this lock screen picture for all users?")) return;
        try { using (var img = Image.FromFile(p)) using (var m = new MemoryStream()) { img.Save(m, System.Drawing.Imaging.ImageFormat.Jpeg); File.WriteAllBytes(Path.Combine(Dir, "lock.jpg"), m.ToArray()); } Run("/lock-screen"); } catch (Exception e) { Write("Error: " + e.Message); }
    }
    void ToggleLockScreen() {
        try {
            using (var root = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, Environment.Is64BitOperatingSystem ? RegistryView.Registry64 : RegistryView.Default))
            using (var k = root.CreateSubKey(@"SOFTWARE\Policies\Microsoft\Windows\Personalization")) {
                bool locked = Convert.ToInt32(k.GetValue("NoChangingLockScreen", 0)) == 1;
                if (!Ask("Lock screen changes are " + (locked ? "LOCKED. Unlock them?" : "UNLOCKED. Lock them?"))) return;
                if (locked) k.DeleteValue("NoChangingLockScreen"); else k.SetValue("NoChangingLockScreen", 1, RegistryValueKind.DWord);
                Write("Lock screen changes are now " + (locked ? "unlocked." : "locked."));
            }
        } catch (Exception e) { Write("Error: " + e.Message); }
    }
    void ShowLog() {
        var f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), @"WindowsPolicyManager\PolicyManager.log");
        try { Write(File.Exists(f) ? File.ReadAllText(f) : "No log yet."); } catch (Exception e) { Write("Error: " + e.Message); }
    }

    void Run(string args) {
        if (busy) return;
        busy = true; side.Enabled = false; UseWaitCursor = true; Write(""); Write("> " + args);
        new Thread(() => {
            string result;
            try {
                var si = new ProcessStartInfo("cmd.exe", "/d /s /c \"\"" + Bat + "\" " + args + "\"") { UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true, RedirectStandardInput = true };
                using (var p = new Process { StartInfo = si }) {
                    DataReceivedEventHandler h = (s, e) => { if (e.Data != null) try { BeginInvoke((Action)(() => Write(e.Data))); } catch (Exception) { } };
                    p.OutputDataReceived += h; p.ErrorDataReceived += h; p.Start(); p.StandardInput.Close();
                    p.BeginOutputReadLine(); p.BeginErrorReadLine();
                    // timed wait: a restarted Explorer may keep the output pipe open
                    p.WaitForExit(int.MaxValue); Thread.Sleep(500);
                    result = p.ExitCode == 0 ? "Done." : "Finished with errors (code " + p.ExitCode + ").";
                }
            } catch (Exception e) { result = "Error: " + e.Message; }
            BeginInvoke((Action)(() => { Write(result); busy = false; side.Enabled = true; UseWaitCursor = false; }));
        }) { IsBackground = true }.Start();
    }
}
