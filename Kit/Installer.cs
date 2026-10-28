// MT5 Kit Installer: installs the kit embedded in this exe (make-kit.ps1
// builds both) into the MT5 terminals ticked in the list.
//
// For each ticked terminal it copies the kit files the terminal doesn't have
// yet; files it already has are left alone unless "replace files that
// differ" is ticked. A program's .ex5 is never compared, since each terminal
// compiles its own. Every program that got a file is compiled with that
// terminal's MetaEditor64.exe so the .ex5 matches its build; if that fails
// (an older build), the kit's .ex5 is put back.
//
// Terminals are the data folders under %APPDATA%\MetaQuotes\Terminal, which
// MT5 makes the first time a terminal starts, and portable installs (MQL5
// inside the install folder). MT4 is skipped. A data folder dropped onto the
// exe (or given on the command line) is listed too.
//
// C# 5 only: it is compiled with the csc.exe that ships with Windows.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Windows.Forms;

[assembly: AssemblyTitle("MT5 Kit Installer")]
[assembly: AssemblyProduct("MT5 Kit Installer")]

class Terminal
{
   public string Name;
   public string Mql5;
   public string Editor;                          // null when there's no MetaEditor64.exe
   public List<string> Missing = new List<string>();
   public List<string> Differ  = new List<string>();
   public int Present;
}

static class Kit
{
   public static string Dir;                      // temp folder the embedded kit is unpacked to
   public static string Mql5;
   public static List<string> Files = new List<string>();      // relative to MQL5
   public static HashSet<string> Programs = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
   public static string Info = "";                // first line of kit.txt

   public static void Unpack()
   {
      Dir  = Path.Combine(Path.GetTempPath(), "MT5Kit_" + Guid.NewGuid().ToString("N"));
      Mql5 = Path.Combine(Dir, "MQL5");
      using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream("kit.zip"))
      using (ZipArchive zip = new ZipArchive(s, ZipArchiveMode.Read))
      {
         foreach (ZipArchiveEntry e in zip.Entries)
         {
            string rel = e.FullName.Replace('/', '\\');
            if (rel.EndsWith("\\")) continue;
            string dst = Path.Combine(Dir, rel);
            Directory.CreateDirectory(Path.GetDirectoryName(dst));
            using (Stream src = e.Open())
            using (FileStream f = File.Create(dst))
               src.CopyTo(f);
         }
      }
      foreach (string f in Directory.GetFiles(Mql5, "*", SearchOption.AllDirectories))
         Files.Add(f.Substring(Mql5.Length + 1));
      Files.Sort(StringComparer.OrdinalIgnoreCase);
      // programs: a .mq5 with its compiled .ex5 beside it
      foreach (string rel in Files)
         if (rel.EndsWith(".mq5", StringComparison.OrdinalIgnoreCase) && Files.Contains(Path.ChangeExtension(rel, ".ex5")))
            Programs.Add(rel);
      string txt = Path.Combine(Dir, "kit.txt");
      if (File.Exists(txt)) Info = File.ReadAllLines(txt)[0];
   }

   public static void Cleanup()
   {
      try { if (Dir != null) Directory.Delete(Dir, true); } catch { }
   }

   // the program a compiled file belongs to, or null
   public static string ProgramOfEx5(string rel)
   {
      if (!rel.EndsWith(".ex5", StringComparison.OrdinalIgnoreCase)) return null;
      string mq5 = Path.ChangeExtension(rel, ".mq5");
      return Programs.Contains(mq5) ? mq5 : null;
   }

   // what a file belongs to, for the log: a program (X.mq5 + X.ex5 = X),
   // a program's own folder (Experts\QuickLot Panel\), or a template
   public static string ItemName(string rel)
   {
      string[] parts = rel.Split('\\');
      if (parts[0] != "Profiles" && parts.Length > 2) return parts[0] + "\\" + parts[1] + "\\";
      if (rel.EndsWith(".mq5", StringComparison.OrdinalIgnoreCase) || rel.EndsWith(".ex5", StringComparison.OrdinalIgnoreCase))
         return rel.Substring(0, rel.Length - 4);
      return rel;
   }

   public static List<string> Items(IEnumerable<string> rels)
   {
      List<string> items = new List<string>();
      foreach (string rel in rels)
      {
         string item = ItemName(rel);
         if (!items.Contains(item)) items.Add(item);
      }
      return items;
   }
}

static class Mt5
{
   static string Editor(string install)
   {
      string editor = Path.Combine(install, "MetaEditor64.exe");
      return File.Exists(editor) ? editor : null;
   }

   // MT5 data folders: the ones MT5 made under %APPDATA% (origin.txt names
   // the install folder), portable installs, and the folders given on the
   // command line (dropped onto the exe). MT4 has terminal.exe and MQL4, so
   // neither check matches it. Installs that were never started have no
   // data folder yet; they and unusable folders go to notes.
   public static List<Terminal> Find(List<string> notes, string[] extra)
   {
      List<Terminal> list = new List<Terminal>();
      foreach (string folder in extra)
      {
         string dir = folder.TrimEnd('\\');
         if (Path.GetFileName(dir).Equals("MQL5", StringComparison.OrdinalIgnoreCase)) dir = Path.GetDirectoryName(dir);
         if (!Directory.Exists(Path.Combine(dir, "MQL5"))) { notes.Add(folder + ": no MQL5 folder in it, so it is not an MT5 data folder."); continue; }
         string origin = Path.Combine(dir, "origin.txt");
         Terminal t = new Terminal();
         t.Name   = Path.GetFileName(dir);
         t.Mql5   = Path.Combine(dir, "MQL5");
         t.Editor = Editor(File.Exists(origin) ? File.ReadAllText(origin).Trim() : dir);
         list.Add(t);
      }
      HashSet<string> installed = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
      string root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), @"MetaQuotes\Terminal");
      if (Directory.Exists(root))
      {
         foreach (string dir in Directory.GetDirectories(root))
         {
            string origin = Path.Combine(dir, "origin.txt");
            string mql5   = Path.Combine(dir, "MQL5");
            if (!File.Exists(origin) || !Directory.Exists(Path.Combine(mql5, "Indicators"))) continue;
            string install = File.ReadAllText(origin).Trim().TrimEnd('\\');
            installed.Add(install);
            Terminal t = new Terminal();
            t.Name   = Path.GetFileName(install);
            t.Mql5   = mql5;
            t.Editor = Editor(install);
            list.Add(t);
         }
      }

      List<string> roots = new List<string>();
      foreach (string r in new string[] { Environment.GetEnvironmentVariable("ProgramW6432"),
                                          Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                                          Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86) })
         if (!string.IsNullOrEmpty(r) && Directory.Exists(r) && !roots.Contains(r)) roots.Add(r);
      foreach (string r in roots)
      {
         string[] dirs;
         try { dirs = Directory.GetDirectories(r); } catch { continue; }
         foreach (string dir in dirs)
         {
            if (!File.Exists(Path.Combine(dir, "terminal64.exe")) || installed.Contains(dir.TrimEnd('\\'))) continue;
            string mql5 = Path.Combine(dir, "MQL5");
            if (Directory.Exists(Path.Combine(mql5, "Indicators")))
            {
               Terminal t = new Terminal();
               t.Name   = Path.GetFileName(dir) + " (portable)";
               t.Mql5   = mql5;
               t.Editor = Editor(dir);
               list.Add(t);
            }
            else notes.Add(Path.GetFileName(dir) + ": never started, so it has no data folder yet. Start it once, then open this again.");
         }
      }
      return list;
   }

   static string Hash(string path)
   {
      using (SHA256 sha = SHA256.Create())
      using (FileStream f = File.OpenRead(path))
         return Convert.ToBase64String(sha.ComputeHash(f));
   }

   // what the terminal lacks (Missing) and has in another version (Differ)
   public static void Scan(Terminal t)
   {
      t.Missing.Clear();
      t.Differ.Clear();
      t.Present = 0;
      foreach (string rel in Kit.Files)
      {
         string dst = Path.Combine(t.Mql5, rel);
         if (!File.Exists(dst)) { t.Missing.Add(rel); continue; }
         string src = Path.Combine(Kit.Mql5, rel);
         if (Kit.ProgramOfEx5(rel) != null || Hash(src) == Hash(dst)) t.Present++;
         else t.Differ.Add(rel);
      }
   }

   // compiles with MetaEditor; returns its "Result: ..." line
   public static string Compile(string editor, string mq5)
   {
      string log = Path.ChangeExtension(mq5, ".log");
      if (File.Exists(log)) File.Delete(log);
      ProcessStartInfo psi = new ProcessStartInfo(editor, "/compile:\"" + mq5 + "\" /log");
      psi.UseShellExecute = true;
      psi.WindowStyle     = ProcessWindowStyle.Hidden;
      using (Process p = Process.Start(psi))
      {
         if (!p.WaitForExit(180000))
         {
            try { p.Kill(); } catch { }
            return "MetaEditor didn't finish in 3 minutes";
         }
      }
      string result = "no compile log written";
      if (File.Exists(log))
         foreach (string line in File.ReadAllLines(log, Encoding.Unicode))
            if (line.StartsWith("Result:")) result = line;
      return result;
   }
}

class MainForm : Form
{
   List<Terminal> terminals = new List<Terminal>();
   List<string> notes = new List<string>();       // terminals not listed, and why
   string[] extra;                                // data folders from the command line
   bool busy;                                     // installing: the window can't close
   CheckedListBox list   = new CheckedListBox();
   CheckBox       update = new CheckBox();
   TextBox        log    = new TextBox();
   Button         install = new Button();
   Button         close   = new Button();

   public MainForm(string[] extra)
   {
      this.extra = extra;
      Text = "MT5 Kit Installer";
      Font = new Font("Segoe UI", 9f);
      AutoScaleMode = AutoScaleMode.None;
      // the screen's DPI; the form's own CreateGraphics would make its window
      // at the default size and centre it at that size
      float k;
      using (Graphics g = Graphics.FromHwnd(IntPtr.Zero)) k = g.DpiX / 96f;
      ClientSize  = new Size((int)(600 * k), (int)(460 * k));
      MinimumSize = new Size((int)(420 * k), (int)(360 * k));
      Rectangle work = Screen.FromPoint(Cursor.Position).WorkingArea;
      Size = new Size(Math.Min(Width, work.Width), Math.Min(Height, work.Height));
      StartPosition = FormStartPosition.Manual;
      Location = new Point(work.X + (work.Width - Width) / 2, work.Y + (work.Height - Height) / 2);

      TableLayoutPanel layout = new TableLayoutPanel();
      layout.Dock = DockStyle.Fill;
      layout.Padding = new Padding((int)(10 * k));
      layout.ColumnCount = 1;
      layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
      for (int i = 0; i < 6; i++) layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
      layout.RowStyles[2] = new RowStyle(SizeType.Percent, 45);
      layout.RowStyles[4] = new RowStyle(SizeType.Percent, 55);

      Label info = new Label();
      info.AutoSize = true;
      info.Text = Kit.Info;
      Label pick = new Label();
      pick.AutoSize = true;
      pick.Margin = new Padding(0, (int)(8 * k), 0, (int)(4 * k));
      pick.Text = "Tick the MT5 terminals to install into:";

      list.Dock = DockStyle.Fill;
      list.CheckOnClick = true;
      list.IntegralHeight = false;

      update.AutoSize = true;
      update.Text = "Also replace files that differ from the kit (older versions, edited templates)";
      update.Margin = new Padding(0, (int)(6 * k), 0, (int)(6 * k));

      log.Dock = DockStyle.Fill;
      log.Multiline = true;
      log.ReadOnly = true;
      log.ScrollBars = ScrollBars.Vertical;
      log.Font = new Font("Consolas", 9f);
      log.BackColor = SystemColors.Window;

      FlowLayoutPanel buttons = new FlowLayoutPanel();
      buttons.AutoSize = true;
      buttons.Dock = DockStyle.Fill;
      buttons.FlowDirection = FlowDirection.RightToLeft;
      buttons.Margin = new Padding(0, (int)(8 * k), 0, 0);
      install.Text = "Install";
      close.Text = "Close";
      foreach (Button b in new Button[] { close, install })
      {
         b.AutoSize = true;
         b.Padding = new Padding((int)(10 * k), (int)(2 * k), (int)(10 * k), (int)(2 * k));
         buttons.Controls.Add(b);
      }
      AcceptButton = install;
      CancelButton = close;
      install.Click += delegate { Install(); };
      close.Click   += delegate { Close(); };

      layout.Controls.Add(info, 0, 0);
      layout.Controls.Add(pick, 0, 1);
      layout.Controls.Add(list, 0, 2);
      layout.Controls.Add(update, 0, 3);
      layout.Controls.Add(log, 0, 4);
      layout.Controls.Add(buttons, 0, 5);
      Controls.Add(layout);

      Load += delegate { Rescan(true); };
      FormClosing += delegate(object s, FormClosingEventArgs e) { if (busy) e.Cancel = true; };
   }

   void Write(string line)
   {
      if (InvokeRequired) { BeginInvoke(new Action<string>(Write), line); return; }
      log.AppendText(line + Environment.NewLine);
   }

   // finds the terminals and shows what each lacks; first time, ticks the ones with something to install
   void Rescan(bool first)
   {
      Cursor = Cursors.WaitCursor;
      List<string> ticked = new List<string>();
      foreach (int i in list.CheckedIndices) ticked.Add(terminals[i].Name);
      notes.Clear();
      terminals = Mt5.Find(notes, extra);
      list.Items.Clear();
      foreach (Terminal t in terminals)
      {
         Mt5.Scan(t);
         string state = t.Missing.Count == 0 ? "up to date" : Kit.Items(t.Missing).Count + " to install";
         if (t.Differ.Count > 0) state += ", " + Kit.Items(t.Differ).Count + " differ";
         bool tick = first ? t.Missing.Count > 0 : ticked.Contains(t.Name);
         list.Items.Add(t.Name + "   (" + state + ")", tick);
      }
      if (first)
      {
         if (terminals.Count == 0) Write("No MT5 terminals found. Start each MT5 once so it makes its data folder, then open this again.");
         foreach (string n in notes) Write(n);
      }
      Cursor = Cursors.Default;
   }

   void Install()
   {
      List<Terminal> picked = new List<Terminal>();
      foreach (int i in list.CheckedIndices) picked.Add(terminals[i]);
      if (picked.Count == 0) { MessageBox.Show(this, "Tick at least one terminal.", Text); return; }
      bool replace = update.Checked;

      busy = true;
      install.Enabled = close.Enabled = list.Enabled = update.Enabled = false;
      log.Clear();
      Thread worker = new Thread(delegate()
      {
         bool problems = false, copiedAny = false, newService = false;
         foreach (Terminal t in picked)
         {
            try
            {
               if (!Run(t, replace, ref copiedAny, ref newService)) problems = true;
            }
            catch (Exception ex)
            {
               Write("    ! " + ex.Message);
               problems = true;
            }
         }
         Write("");
         if (copiedAny) Write("Restart MT5 (or right-click the Navigator > Refresh) to see the new files; new templates show after a restart.");
         if (newService) Write("Services start by hand once: Navigator > Services > right-click the service > Start.");
         Write(problems ? "Finished with problems (see above)." : "Done.");
         BeginInvoke(new Action(delegate
         {
            busy = false;
            Rescan(false);
            install.Enabled = close.Enabled = list.Enabled = update.Enabled = true;
            MessageBox.Show(this, problems ? "Finished with problems. See the log." : "Done.", Text,
                            MessageBoxButtons.OK, problems ? MessageBoxIcon.Warning : MessageBoxIcon.Information);
         }));
      });
      worker.IsBackground = true;
      worker.Start();
   }

   // installs into one terminal; false when something failed
   bool Run(Terminal t, bool replace, ref bool copiedAny, ref bool newService)
   {
      Mt5.Scan(t);
      List<string> copy = new List<string>(t.Missing);
      if (replace) copy.AddRange(t.Differ);
      Write(t.Name + (copy.Count == 0 ? ": nothing to install" : ":"));
      foreach (string rel in copy)
      {
         string dst = Path.Combine(t.Mql5, rel);
         Directory.CreateDirectory(Path.GetDirectoryName(dst));
         File.Copy(Path.Combine(Kit.Mql5, rel), dst, true);
         if (rel.StartsWith("Services\\")) newService = true;
      }
      foreach (string item in Kit.Items(copy)) Write("    + " + item);
      if (!replace && t.Differ.Count > 0)
         foreach (string item in Kit.Items(t.Differ)) Write("    ~ " + item + " differs from the kit, left alone");
      if (copy.Count > 0) copiedAny = true;

      // compile the programs that got a file, with this terminal's MetaEditor
      List<string> toCompile = new List<string>();
      foreach (string rel in copy)
      {
         string prog = Kit.Programs.Contains(rel) ? rel : Kit.ProgramOfEx5(rel);
         if (prog != null && !toCompile.Contains(prog)) toCompile.Add(prog);
      }
      if (toCompile.Count == 0) return true;
      if (t.Editor == null)
      {
         Write("    no MetaEditor64.exe here, so the kit's .ex5 files are used as they are");
         return true;
      }
      bool ok = true;
      int compiled = 0;
      foreach (string prog in toCompile)
      {
         string mq5 = Path.Combine(t.Mql5, prog);
         string result = Mt5.Compile(t.Editor, mq5);
         if (result.StartsWith("Result: 0 errors")) { compiled++; continue; }
         // a failed compile deletes the .ex5; the kit's one may still run here
         File.Copy(Path.Combine(Kit.Mql5, Path.ChangeExtension(prog, ".ex5")), Path.ChangeExtension(mq5, ".ex5"), true);
         Write("    ! " + Kit.ItemName(prog) + ": " + result + ". Kept the kit's .ex5; if it won't load, update MT5 (Help > Check Desktop Updates) and install again.");
         ok = false;
      }
      if (compiled > 0) Write("    compiled " + compiled + " program(s) with 0 errors");
      return ok;
   }
}

static class Program
{
   [DllImport("user32.dll")]
   static extern bool SetProcessDPIAware();

   [STAThread]
   static void Main(string[] args)
   {
      try { SetProcessDPIAware(); } catch { }
      Application.EnableVisualStyles();
      Application.SetCompatibleTextRenderingDefault(false);
      try
      {
         Kit.Unpack();
         Application.Run(new MainForm(args));
      }
      catch (Exception ex)
      {
         MessageBox.Show(ex.Message, "MT5 Kit Installer", MessageBoxButtons.OK, MessageBoxIcon.Error);
      }
      finally
      {
         Kit.Cleanup();
      }
   }
}
