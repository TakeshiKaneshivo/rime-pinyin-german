// ============================================================================
// RimeStatusOSD - Lightweight Liquid Glass Pure-Text Status Pill for Windows
// 100% replicates macOS Squirrel's clean centered status capsule
// (中 / en / EN / de / DE) without Weasel's hardcoded SM_CXICON side icon.
//
// Build (zero external dependencies, uses Windows built-in .NET 4.x csc.exe):
//   csc /nologo /target:winexe /optimize+ /r:System.dll /r:System.Core.dll
//       /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:Accessibility.dll
//       /r:%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF\WindowsBase.dll
//       /r:%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF\UIAutomationClient.dll
//       /r:%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF\UIAutomationTypes.dll
//       /out:RimeStatusOSD.exe RimeStatusOSD.cs
// ============================================================================

using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Automation;
using System.Windows.Automation.Text;
using System.Windows.Forms;
using Accessibility;
using Microsoft.Win32;

namespace RimeStatusOSD
{
    internal static class NativeMethods
    {
        public const int WS_EX_TOPMOST = 0x00000008;
        public const int WS_EX_TRANSPARENT = 0x00000020;
        public const int WS_EX_TOOLWINDOW = 0x00000080;
        public const int WS_EX_LAYERED = 0x00080000;
        public const int WS_EX_NOACTIVATE = 0x08000000;

        public const int SW_SHOWNOACTIVATE = 4;
        public const int SW_HIDE = 0;
        public const int ULW_ALPHA = 0x00000002;
        public const byte AC_SRC_OVER = 0x00;
        public const byte AC_SRC_ALPHA = 0x01;
        public const int WM_MOUSEACTIVATE = 0x0021;
        public const int MA_NOACTIVATE = 3;

        public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
        public const uint SWP_NOSIZE = 0x0001;
        public const uint SWP_NOMOVE = 0x0002;
        public const uint SWP_NOACTIVATE = 0x0010;
        public const uint SWP_SHOWWINDOW = 0x0040;

        public static readonly IntPtr DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = new IntPtr(-4);

        [StructLayout(LayoutKind.Sequential)]
        public struct POINT
        {
            public int X;
            public int Y;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct SIZE
        {
            public int cx;
            public int cy;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT
        {
            public int Left;
            public int Top;
            public int Right;
            public int Bottom;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct BLENDFUNCTION
        {
            public byte BlendOp;
            public byte BlendFlags;
            public byte SourceConstantAlpha;
            public byte AlphaFormat;
        }

        [StructLayout(LayoutKind.Sequential)]
        public struct GUITHREADINFO
        {
            public int cbSize;
            public int flags;
            public IntPtr hwndActive;
            public IntPtr hwndFocus;
            public IntPtr hwndCapture;
            public IntPtr hwndMenuOwner;
            public IntPtr hwndMoveSize;
            public IntPtr hwndCaret;
            public RECT rcCaret;
        }

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetProcessDpiAwarenessContext(IntPtr value);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetProcessDPIAware();

        [DllImport("user32.dll")]
        public static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint processId);

        [DllImport("user32.dll")]
        public static extern bool GetGUIThreadInfo(uint idThread, ref GUITHREADINFO lpgui);

        [DllImport("user32.dll")]
        public static extern bool ClientToScreen(IntPtr hWnd, ref POINT lpPoint);

        [DllImport("user32.dll")]
        public static extern bool GetCursorPos(out POINT lpPoint);

        [DllImport("user32.dll")]
        public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern bool UpdateLayeredWindow(
            IntPtr hwnd, IntPtr hdcDst, ref POINT pptDst, ref SIZE psize,
            IntPtr hdcSrc, ref POINT pptSrc, int crKey, ref BLENDFUNCTION pblend, int dwFlags);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern IntPtr GetDC(IntPtr hWnd);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);

        [DllImport("gdi32.dll", SetLastError = true)]
        public static extern IntPtr CreateCompatibleDC(IntPtr hDC);

        [DllImport("gdi32.dll", SetLastError = true)]
        public static extern bool DeleteDC(IntPtr hdc);

        [DllImport("gdi32.dll", SetLastError = true)]
        public static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);

        [DllImport("gdi32.dll", SetLastError = true)]
        public static extern bool DeleteObject(IntPtr hObject);

        [DllImport("user32.dll")]
        public static extern uint GetDpiForWindow(IntPtr hwnd);

        [DllImport("shcore.dll")]
        public static extern int GetDpiForMonitor(IntPtr hmonitor, int dpiType, out uint dpiX, out uint dpiY);

        [DllImport("user32.dll")]
        public static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

        [DllImport("user32.dll")]
        public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

        [DllImport("oleacc.dll")]
        public static extern int AccessibleObjectFromWindow(
            IntPtr hwnd, uint dwId, ref Guid riid,
            [MarshalAs(UnmanagedType.Interface)] out object ppvObject);

        public const uint OBJID_CARET = 0xFFFFFFF8;
        public static Guid IID_IAccessible = new Guid("618736E0-3C3D-11CF-810C-00AA00389B71");

        public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern IntPtr FindWindow(string lpClassName, string lpWindowName);

        [DllImport("user32.dll")]
        public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        public static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

        [DllImport("user32.dll")]
        public static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll", SetLastError = true)]
        public static extern IntPtr SendMessageTimeout(
            IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam,
            uint fuFlags, uint uTimeout, out IntPtr lpdwResult);

        public const uint WM_NULL = 0x0000;
        public const uint SMTO_ABORTIFHUNG = 0x0002;
        public const uint MONITOR_DEFAULTTONEAREST = 2;
    }

    internal sealed class StatusPillForm : Form
    {
        private const int HOLD_MS = 650;
        private const int FADE_STEP_MS = 16;
        private const int FADE_DURATION_MS = 160;
        private static readonly string[] StatusLabels = { "简", "繁", "en", "EN", "de", "DE" };

        private readonly System.Windows.Forms.Timer _holdTimer;
        private readonly System.Windows.Forms.Timer _fadeTimer;
        private readonly System.Windows.Forms.Timer _guardTimer;

        private Bitmap _currentBitmap;
        private Point _currentLocation;
        private int _fadeElapsed;
        private string _fontFamilyName;

        public StatusPillForm()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            TopMost = true;

            _fontFamilyName = ResolveFontFamily();

            _holdTimer = new System.Windows.Forms.Timer { Interval = HOLD_MS };
            _holdTimer.Tick += OnHoldElapsed;

            _fadeTimer = new System.Windows.Forms.Timer { Interval = FADE_STEP_MS };
            _fadeTimer.Tick += OnFadeTick;

            _guardTimer = new System.Windows.Forms.Timer { Interval = 25 };
            _guardTimer.Tick += OnGuardTick;

            // Force handle creation once so BeginInvoke is always safe
            var _ = Handle;
            NativeMethods.ShowWindow(Handle, NativeMethods.SW_HIDE);
        }

        protected override bool ShowWithoutActivation
        {
            get { return true; }
        }

        protected override CreateParams CreateParams
        {
            get
            {
                var cp = base.CreateParams;
                cp.ExStyle |= NativeMethods.WS_EX_LAYERED
                            | NativeMethods.WS_EX_TRANSPARENT
                            | NativeMethods.WS_EX_TOPMOST
                            | NativeMethods.WS_EX_TOOLWINDOW
                            | NativeMethods.WS_EX_NOACTIVATE;
                return cp;
            }
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == NativeMethods.WM_MOUSEACTIVATE)
            {
                m.Result = (IntPtr)NativeMethods.MA_NOACTIVATE;
                return;
            }
            base.WndProc(ref m);
        }

        private static string ResolveFontFamily()
        {
            var preferred = new[] { "Noto Sans SC", "PingFang SC", "Microsoft YaHei UI", "Segoe UI" };
            using (var col = new InstalledFontCollection())
            {
                foreach (var name in preferred)
                {
                    foreach (var fam in col.Families)
                    {
                        if (string.Equals(fam.Name, name, StringComparison.OrdinalIgnoreCase))
                            return fam.Name;
                    }
                }
            }
            return "Segoe UI";
        }

        private static bool IsSystemDarkMode()
        {
            try
            {
                using (var key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                {
                    if (key != null)
                    {
                        var val = key.GetValue("AppsUseLightTheme");
                        if (val is int)
                            return ((int)val) == 0;
                    }
                }
            }
            catch
            {
                // Ignore registry read error, default to light
            }
            return false;
        }

        private static float GetDpiScaleAt(Point pt)
        {
            try
            {
                var npt = new NativeMethods.POINT { X = pt.X, Y = pt.Y };
                var hMon = NativeMethods.MonitorFromPoint(npt, NativeMethods.MONITOR_DEFAULTTONEAREST);
                if (hMon != IntPtr.Zero)
                {
                    uint dx, dy;
                    if (NativeMethods.GetDpiForMonitor(hMon, 0, out dx, out dy) == 0 && dx >= 96)
                        return dx / 96.0f;
                }
            }
            catch
            {
                // Fallback on older Windows
            }
            return 1.0f;
        }

        private struct AnchorInfo
        {
            public Point Point;
            public int LineHeight;
            public bool FromCaret;
        }

        private static bool IsReasonableCaretRect(int left, int top, int width, int height, Rectangle fgRect)
        {
            if (height <= 0 || height > 220)
                return false;
            if (left == 0 && top == 0 && width == 0)
                return false;
            if (fgRect.Width > 0 && fgRect.Height > 0)
            {
                Rectangle expanded = Rectangle.Inflate(fgRect, 40, 40);
                if (!expanded.Contains(left, top))
                    return false;
            }
            return true;
        }

        private static bool TryGetWin32Caret(IntPtr fg, uint tid, Rectangle fgRect, out Rectangle caretScreenRect)
        {
            caretScreenRect = Rectangle.Empty;
            try
            {
                var gti = new NativeMethods.GUITHREADINFO();
                gti.cbSize = Marshal.SizeOf(typeof(NativeMethods.GUITHREADINFO));
                if (NativeMethods.GetGUIThreadInfo(tid, ref gti) && gti.hwndCaret != IntPtr.Zero)
                {
                    int w = gti.rcCaret.Right - gti.rcCaret.Left;
                    int h = gti.rcCaret.Bottom - gti.rcCaret.Top;
                    var pt = new NativeMethods.POINT { X = gti.rcCaret.Left, Y = gti.rcCaret.Top };
                    if (NativeMethods.ClientToScreen(gti.hwndCaret, ref pt) &&
                        IsReasonableCaretRect(pt.X, pt.Y, w, h, fgRect))
                    {
                        caretScreenRect = new Rectangle(pt.X, pt.Y, Math.Max(1, w), h);
                        return true;
                    }
                }
            }
            catch { }
            return false;
        }

        private static bool TryGetMsaaCaret(IntPtr targetHwnd, Rectangle fgRect, out Rectangle caretScreenRect)
        {
            caretScreenRect = Rectangle.Empty;
            if (targetHwnd == IntPtr.Zero)
                return false;
            object obj = null;
            try
            {
                Guid iid = NativeMethods.IID_IAccessible;
                int hr = NativeMethods.AccessibleObjectFromWindow(targetHwnd, NativeMethods.OBJID_CARET, ref iid, out obj);
                if (hr == 0 && obj is IAccessible)
                {
                    var acc = (IAccessible)obj;
                    int left, top, width, height;
                    acc.accLocation(out left, out top, out width, out height, 0);
                    if (IsReasonableCaretRect(left, top, width, height, fgRect))
                    {
                        caretScreenRect = new Rectangle(left, top, Math.Max(1, width), height);
                        return true;
                    }
                }
            }
            catch { }
            finally
            {
                if (obj != null && Marshal.IsComObject(obj))
                {
                    try { Marshal.ReleaseComObject(obj); } catch { }
                }
            }
            return false;
        }

        private static bool TryGetUiaCaret(Rectangle fgRect, out Rectangle caretScreenRect)
        {
            caretScreenRect = Rectangle.Empty;
            try
            {
                var el = AutomationElement.FocusedElement;
                if (el == null)
                    return false;

                object patternObj;
                if (el.TryGetCurrentPattern(TextPattern.Pattern, out patternObj))
                {
                    var tp = (TextPattern)patternObj;
                    TextPatternRange[] selection = tp.GetSelection();
                    if (selection != null && selection.Length > 0)
                    {
                        TextPatternRange range = selection[0];
                        System.Windows.Rect[] rects = range.GetBoundingRectangles();

                        // Collapsed caret often yields empty rects; probe adjacent character/line on a clone
                        if (rects == null || rects.Length == 0)
                        {
                            try
                            {
                                TextPatternRange clone = range.Clone();
                                if (clone.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -1) != 0)
                                    rects = clone.GetBoundingRectangles();
                                if (rects == null || rects.Length == 0)
                                {
                                    clone = range.Clone();
                                    if (clone.MoveEndpointByUnit(TextPatternRangeEndpoint.End, TextUnit.Character, 1) != 0)
                                        rects = clone.GetBoundingRectangles();
                                }
                                if (rects == null || rects.Length == 0)
                                {
                                    clone = range.Clone();
                                    clone.ExpandToEnclosingUnit(TextUnit.Line);
                                    rects = clone.GetBoundingRectangles();
                                }
                            }
                            catch { }
                        }

                        if (rects != null && rects.Length > 0)
                        {
                            System.Windows.Rect r = rects[rects.Length - 1];
                            if (!double.IsNaN(r.Left) && !double.IsInfinity(r.Left) &&
                                !double.IsNaN(r.Top) && !double.IsInfinity(r.Top))
                            {
                                int left = (int)Math.Round(r.Left + (r.Width > 0 && r.Width < 40 ? r.Width : 0));
                                int top = (int)Math.Round(r.Top);
                                int w = Math.Max(1, (int)Math.Round(r.Width));
                                int h = (int)Math.Round(r.Height);
                                if (IsReasonableCaretRect(left, top, w, h, fgRect))
                                {
                                    caretScreenRect = new Rectangle(left, top, w, h);
                                    return true;
                                }
                            }
                        }
                    }
                }

                // Fallback for empty single-line inputs (e.g., browser address bar / search input)
                System.Windows.Rect br = el.Current.BoundingRectangle;
                if (!br.IsEmpty && br.Height > 10 && br.Height <= 72 && br.Width > 20)
                {
                    int left = (int)Math.Round(br.Left + 8);
                    int top = (int)Math.Round(br.Top);
                    int h = (int)Math.Round(br.Height);
                    if (IsReasonableCaretRect(left, top, 1, h, fgRect))
                    {
                        caretScreenRect = new Rectangle(left, top, 1, h);
                        return true;
                    }
                }
            }
            catch { }
            return false;
        }

        private static AnchorInfo GetAnchorInfo()
        {
            IntPtr fg = NativeMethods.GetForegroundWindow();
            Rectangle fgRect = Rectangle.Empty;
            if (fg != IntPtr.Zero)
            {
                NativeMethods.RECT wr;
                if (NativeMethods.GetWindowRect(fg, out wr))
                    fgRect = new Rectangle(wr.Left, wr.Top, wr.Right - wr.Left, wr.Bottom - wr.Top);

                uint pid;
                uint tid = NativeMethods.GetWindowThreadProcessId(fg, out pid);

                Rectangle caretRect;
                // Level 1: Classic Win32 Caret (fastest)
                if (TryGetWin32Caret(fg, tid, fgRect, out caretRect))
                    return new AnchorInfo { Point = new Point(caretRect.Left, caretRect.Bottom), LineHeight = caretRect.Height, FromCaret = true };

                // Guard against hung foreground apps blocking cross-process MSAA/UIA COM calls
                IntPtr pingRes;
                bool responsive = NativeMethods.SendMessageTimeout(
                    fg, NativeMethods.WM_NULL, IntPtr.Zero, IntPtr.Zero,
                    NativeMethods.SMTO_ABORTIFHUNG, 30, out pingRes) != IntPtr.Zero;

                if (responsive)
                {
                    // Level 2: MSAA OBJID_CARET (Chromium / Electron / VS Code / Firefox / JetBrains / WeChat)
                    IntPtr focusHwnd = fg;
                    try
                    {
                        var gti = new NativeMethods.GUITHREADINFO();
                        gti.cbSize = Marshal.SizeOf(typeof(NativeMethods.GUITHREADINFO));
                        if (NativeMethods.GetGUIThreadInfo(tid, ref gti) && gti.hwndFocus != IntPtr.Zero)
                            focusHwnd = gti.hwndFocus;
                    }
                    catch { }

                    if (TryGetMsaaCaret(focusHwnd, fgRect, out caretRect) ||
                        (focusHwnd != fg && TryGetMsaaCaret(fg, fgRect, out caretRect)))
                        return new AnchorInfo { Point = new Point(caretRect.Left, caretRect.Bottom), LineHeight = caretRect.Height, FromCaret = true };

                    // Level 3: UI Automation TextPattern (modern UWP / Notepad / Office / Edge / Electron)
                    if (TryGetUiaCaret(fgRect, out caretRect))
                        return new AnchorInfo { Point = new Point(caretRect.Left, caretRect.Bottom), LineHeight = caretRect.Height, FromCaret = true };
                }
            }

            // Level 4: Final fallback to mouse cursor when no text caret exists
            NativeMethods.POINT cursor;
            if (NativeMethods.GetCursorPos(out cursor))
                return new AnchorInfo { Point = new Point(cursor.X + 12, cursor.Y + 18), LineHeight = 20, FromCaret = false };

            return new AnchorInfo { Point = new Point(100, 100), LineHeight = 20, FromCaret = false };
        }

        private static bool IsWeaselPanelVisible()
        {
            try
            {
                // WeaselServer owns a fixed IPC window ("WeaselIPCWindow_1.0") and a dynamic ATL:* candidate panel
                IntPtr ipcHwnd = NativeMethods.FindWindow("WeaselIPCWindow_1.0", null);
                if (ipcHwnd == IntPtr.Zero)
                    return false;

                uint weaselPid;
                NativeMethods.GetWindowThreadProcessId(ipcHwnd, out weaselPid);
                if (weaselPid == 0)
                    return false;

                bool visible = false;
                var cls = new StringBuilder(64);
                NativeMethods.EnumWindows((hWnd, lParam) =>
                {
                    if (!NativeMethods.IsWindowVisible(hWnd))
                        return true;
                    uint pid;
                    NativeMethods.GetWindowThreadProcessId(hWnd, out pid);
                    if (pid != weaselPid)
                        return true;
                    cls.Clear();
                    if (NativeMethods.GetClassName(hWnd, cls, cls.Capacity) > 0 &&
                        cls.ToString().StartsWith("ATL:", StringComparison.Ordinal))
                    {
                        visible = true;
                        return false;
                    }
                    return true;
                }, IntPtr.Zero);
                return visible;
            }
            catch
            {
                return false;
            }
        }

        public void HideImmediately()
        {
            _holdTimer.Stop();
            _fadeTimer.Stop();
            _guardTimer.Stop();
            _fadeElapsed = 0;
            NativeMethods.ShowWindow(Handle, NativeMethods.SW_HIDE);
        }

        private void OnGuardTick(object sender, EventArgs e)
        {
            if (IsWeaselPanelVisible())
            {
                HideImmediately();
            }
        }

        public void ShowStatus(string text)
        {
            if (string.IsNullOrWhiteSpace(text))
                return;

            text = text.Trim();

            _holdTimer.Stop();
            _fadeTimer.Stop();
            _guardTimer.Stop();
            _fadeElapsed = 0;

            if (IsWeaselPanelVisible())
            {
                NativeMethods.ShowWindow(Handle, NativeMethods.SW_HIDE);
                return;
            }

            AnchorInfo anchor = GetAnchorInfo();
            float scale = GetDpiScaleAt(anchor.Point);
            bool dark = IsSystemDarkMode();

            Bitmap bmp = RenderPillBitmap(text, scale, dark);

            // Clamp within monitor working area
            Rectangle work = Screen.FromPoint(anchor.Point).WorkingArea;
            int gap = (int)Math.Round(6 * scale);
            int x = anchor.Point.X;
            int y = anchor.FromCaret ? (anchor.Point.Y + gap) : anchor.Point.Y;
            if (x + bmp.Width > work.Right - 6) x = work.Right - bmp.Width - 6;
            if (x < work.Left + 6) x = work.Left + 6;
            if (y + bmp.Height > work.Bottom - 6)
                y = anchor.FromCaret
                    ? (anchor.Point.Y - anchor.LineHeight - bmp.Height - gap)
                    : (anchor.Point.Y - bmp.Height - (int)(24 * scale));
            if (y < work.Top + 6) y = work.Top + 6;

            if (_currentBitmap != null)
                _currentBitmap.Dispose();
            _currentBitmap = bmp;
            _currentLocation = new Point(x, y);

            ApplyLayeredBitmap(_currentBitmap, _currentLocation, 255);
            NativeMethods.SetWindowPos(
                Handle,
                NativeMethods.HWND_TOPMOST,
                x, y, bmp.Width, bmp.Height,
                NativeMethods.SWP_NOACTIVATE | NativeMethods.SWP_SHOWWINDOW);

            _holdTimer.Start();
            _guardTimer.Start();
        }

        private Bitmap RenderPillBitmap(string text, float scale, bool dark)
        {
            float fontPx = 14.5f * scale; // Aligns with 11pt DirectWrite (~14.7px)
            float padX = 10.0f * scale;
            float padY = 4.0f * scale;
            float minW = 32.0f * scale;
            float radius = 9.0f * scale;
            float borderW = Math.Max(1.0f, 1.0f * scale);

            int width, height;
            RectangleF textBounds;

            using (var family = new FontFamily(_fontFamilyName))
            using (var sf = (StringFormat)StringFormat.GenericTypographic.Clone())
            using (var tmpPath = new GraphicsPath())
            {
                sf.FormatFlags |= StringFormatFlags.NoWrap;
                // Measure exact glyph visual bounds for pixel-perfect centering
                tmpPath.AddString(text, family, (int)FontStyle.Regular, fontPx, PointF.Empty, sf);
                textBounds = tmpPath.GetBounds();
                if (textBounds.Width <= 0 || textBounds.Height <= 0)
                {
                    textBounds = new RectangleF(0, 0, fontPx, fontPx);
                }

                // Size every standard status pill for the widest label. Longer messages can still grow.
                float contentW = Math.Max(fontPx, textBounds.Width);
                foreach (string label in StatusLabels)
                {
                    tmpPath.Reset();
                    tmpPath.AddString(label, family, (int)FontStyle.Regular, fontPx, PointF.Empty, sf);
                    contentW = Math.Max(contentW, tmpPath.GetBounds().Width);
                }

                float baseH = fontPx * 1.18f;
                float contentH = Math.Max(baseH, textBounds.Height);
                width = (int)Math.Ceiling(Math.Max(minW, contentW + padX * 2.0f + borderW * 2.0f));
                height = (int)Math.Ceiling(contentH + padY * 2.0f + borderW * 2.0f);
            }

            var bmp = new Bitmap(width, height, PixelFormat.Format32bppPArgb);
            using (var g = Graphics.FromImage(bmp))
            {
                g.SmoothingMode = SmoothingMode.HighQuality;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                g.Clear(Color.Transparent);

                // Liquid Glass colors synced with weasel.custom.yaml (ABGR -> ARGB, 98% opacity)
                Color backColor = dark
                    ? Color.FromArgb(0xFA, 0x16, 0x18, 0x1E)
                    : Color.FromArgb(0xFA, 0xF8, 0xF9, 0xFB);
                Color borderColor = dark
                    ? Color.FromArgb(0x3B, 0xFF, 0xFF, 0xFF)
                    : Color.FromArgb(0xE0, 0xCA, 0xD0, 0xD8);
                Color textColor = dark
                    ? Color.FromArgb(0xEA, 0xF5, 0xF6, 0xFA)
                    : Color.FromArgb(0xE8, 0x12, 0x12, 0x16);

                float inset = borderW / 2.0f;
                var pillRect = new RectangleF(inset, inset, width - borderW - 0.5f, height - borderW - 0.5f);

                using (GraphicsPath pillPath = CreateRoundedRect(pillRect, radius))
                using (var backBrush = new SolidBrush(backColor))
                using (var borderPen = new Pen(borderColor, borderW))
                {
                    g.FillPath(backBrush, pillPath);
                    g.DrawPath(borderPen, pillPath);
                }

                // Draw perfectly centered glyph path
                using (var family = new FontFamily(_fontFamilyName))
                using (var sf = (StringFormat)StringFormat.GenericTypographic.Clone())
                using (var glyphPath = new GraphicsPath())
                using (var textBrush = new SolidBrush(textColor))
                {
                    sf.FormatFlags |= StringFormatFlags.NoWrap;
                    glyphPath.AddString(text, family, (int)FontStyle.Regular, fontPx, PointF.Empty, sf);
                    RectangleF gb = glyphPath.GetBounds();
                    if (gb.Width > 0 && gb.Height > 0)
                    {
                        float dx = (width - gb.Width) / 2.0f - gb.X;
                        float dy = (height - gb.Height) / 2.0f - gb.Y;
                        using (var mat = new Matrix())
                        {
                            mat.Translate(dx, dy);
                            glyphPath.Transform(mat);
                        }
                        g.FillPath(textBrush, glyphPath);
                    }
                }
            }

            return bmp;
        }

        private static GraphicsPath CreateRoundedRect(RectangleF rect, float radius)
        {
            float d = Math.Min(radius * 2.0f, Math.Min(rect.Width, rect.Height));
            var path = new GraphicsPath();
            path.AddArc(rect.X, rect.Y, d, d, 180, 90);
            path.AddArc(rect.Right - d, rect.Y, d, d, 270, 90);
            path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0, 90);
            path.AddArc(rect.X, rect.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }

        private void ApplyLayeredBitmap(Bitmap bitmap, Point location, byte opacity)
        {
            IntPtr screenDc = NativeMethods.GetDC(IntPtr.Zero);
            IntPtr memDc = NativeMethods.CreateCompatibleDC(screenDc);
            IntPtr hBitmap = IntPtr.Zero;
            IntPtr oldBitmap = IntPtr.Zero;

            try
            {
                hBitmap = bitmap.GetHbitmap(Color.FromArgb(0));
                oldBitmap = NativeMethods.SelectObject(memDc, hBitmap);

                var size = new NativeMethods.SIZE { cx = bitmap.Width, cy = bitmap.Height };
                var srcPt = new NativeMethods.POINT { X = 0, Y = 0 };
                var dstPt = new NativeMethods.POINT { X = location.X, Y = location.Y };
                var blend = new NativeMethods.BLENDFUNCTION
                {
                    BlendOp = NativeMethods.AC_SRC_OVER,
                    BlendFlags = 0,
                    SourceConstantAlpha = opacity,
                    AlphaFormat = NativeMethods.AC_SRC_ALPHA
                };

                NativeMethods.UpdateLayeredWindow(
                    Handle, screenDc, ref dstPt, ref size,
                    memDc, ref srcPt, 0, ref blend, NativeMethods.ULW_ALPHA);
            }
            finally
            {
                if (oldBitmap != IntPtr.Zero) NativeMethods.SelectObject(memDc, oldBitmap);
                if (hBitmap != IntPtr.Zero) NativeMethods.DeleteObject(hBitmap);
                NativeMethods.DeleteDC(memDc);
                NativeMethods.ReleaseDC(IntPtr.Zero, screenDc);
            }
        }

        private void OnHoldElapsed(object sender, EventArgs e)
        {
            _holdTimer.Stop();
            _fadeElapsed = 0;
            _fadeTimer.Start();
        }

        private void OnFadeTick(object sender, EventArgs e)
        {
            _fadeElapsed += FADE_STEP_MS;
            if (_fadeElapsed >= FADE_DURATION_MS || _currentBitmap == null)
            {
                _fadeTimer.Stop();
                _guardTimer.Stop();
                NativeMethods.ShowWindow(Handle, NativeMethods.SW_HIDE);
                return;
            }

            double t = 1.0 - ((double)_fadeElapsed / FADE_DURATION_MS);
            byte alpha = (byte)Math.Max(0, Math.Min(255, (int)(255.0 * t * t)));
            ApplyLayeredBitmap(_currentBitmap, _currentLocation, alpha);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                _holdTimer.Dispose();
                _fadeTimer.Dispose();
                _guardTimer.Dispose();
                if (_currentBitmap != null)
                {
                    _currentBitmap.Dispose();
                    _currentBitmap = null;
                }
            }
            base.Dispose(disposing);
        }
    }

    internal static class Program
    {
        private const string PIPE_NAME = "RimeStatusOSD";
        private const string MUTEX_NAME = "Local\\RimeStatusOSD_SingleInstance";

        [STAThread]
        private static void Main(string[] args)
        {
            // Enable Per-Monitor DPI Awareness V2
            try
            {
                if (!NativeMethods.SetProcessDpiAwarenessContext(NativeMethods.DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2))
                    NativeMethods.SetProcessDPIAware();
            }
            catch
            {
                try { NativeMethods.SetProcessDPIAware(); } catch { }
            }

            bool replaceExisting = false;
            bool exitOnly = false;
            string sendMessage = null;

            for (int i = 0; i < args.Length; i++)
            {
                if (string.Equals(args[i], "--replace", StringComparison.OrdinalIgnoreCase))
                    replaceExisting = true;
                else if (string.Equals(args[i], "--exit", StringComparison.OrdinalIgnoreCase))
                    exitOnly = true;
                else if (string.Equals(args[i], "--show", StringComparison.OrdinalIgnoreCase) && i + 1 < args.Length)
                    sendMessage = args[++i];
            }

            if (exitOnly)
            {
                SendToPipe("__EXIT__");
                return;
            }

            if (sendMessage != null)
            {
                SendToPipe(sendMessage);
                return;
            }

            if (replaceExisting)
            {
                SendToPipe("__EXIT__");
                Thread.Sleep(150);
            }

            bool createdNew;
            using (var mutex = new Mutex(true, MUTEX_NAME, out createdNew))
            {
                if (!createdNew)
                {
                    if (!replaceExisting)
                        return;
                    // Wait briefly for old instance to release mutex
                    try
                    {
                        if (!mutex.WaitOne(1500))
                            return;
                    }
                    catch (AbandonedMutexException) { }
                }

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);

                using (var form = new StatusPillForm())
                using (var stopEvent = new ManualResetEventSlim(false))
                {
                    // Run 2 concurrent listener instances so rapid toggles never hit ERROR_PIPE_BUSY
                    for (int i = 0; i < 2; i++)
                    {
                        var serverThread = new Thread(() => PipeServerLoop(form, stopEvent))
                        {
                            IsBackground = true,
                            Name = "RimeStatusOSD.PipeServer." + i
                        };
                        serverThread.Start();
                    }

                    Application.Run();
                    stopEvent.Set();
                }
            }
        }

        private static void SendToPipe(string payload)
        {
            try
            {
                using (var client = new NamedPipeClientStream(".", PIPE_NAME, PipeDirection.Out))
                {
                    client.Connect(150);
                    byte[] bytes = Encoding.UTF8.GetBytes(payload + "\n");
                    client.Write(bytes, 0, bytes.Length);
                    client.Flush();
                }
            }
            catch
            {
                // Ignore if no server running
            }
        }

        private static void PipeServerLoop(StatusPillForm form, ManualResetEventSlim stopEvent)
        {
            while (!stopEvent.IsSet)
            {
                try
                {
                    using (var server = new NamedPipeServerStream(
                        PIPE_NAME,
                        PipeDirection.In,
                        4,
                        PipeTransmissionMode.Byte,
                        PipeOptions.None))
                    {
                        server.WaitForConnection();
                        using (var reader = new StreamReader(server, Encoding.UTF8, false, 128, true))
                        {
                            string line = reader.ReadLine();
                            if (string.IsNullOrEmpty(line))
                                continue;

                            line = line.Trim();
                            if (line == "__EXIT__")
                            {
                                stopEvent.Set();
                                try
                                {
                                    form.BeginInvoke((Action)(() => Application.ExitThread()));
                                }
                                catch { }
                                return;
                            }

                            if (line == "__HIDE__")
                            {
                                try
                                {
                                    form.BeginInvoke((Action)(() => form.HideImmediately()));
                                }
                                catch { }
                                continue;
                            }

                            string text = line;
                            try
                            {
                                form.BeginInvoke((Action)(() => form.ShowStatus(text)));
                            }
                            catch { }
                        }
                    }
                }
                catch
                {
                    if (!stopEvent.IsSet)
                        Thread.Sleep(50);
                }
            }
        }
    }
}
