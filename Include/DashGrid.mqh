//+------------------------------------------------------------------+
//|                                                     DashGrid.mqh |
//|   Shared 3x2 dock layout helper for the Single-Chart SES         |
//|   Command Center dashboard.                                      |
//|                                                                  |
//|   Slot 1 (TL): SmaEngulfScanner      (31% x 50%)                 |
//|   Slot 2 (TM): SesCompanion          (31% x 50%)                 |
//|   Slot 3 (TR): CurrencyStrengthMatrix (38% x 50%)                |
//|   Slot 4 (BL): FXVolIndex            (31% x 50%)                 |
//|   Slot 5 (BM): FxMomentumMatrix_H1   (31% x 50%)                 |
//|   Slot 6 (BR): IndexMomentumMatrix   (38% x 50%)                 |
//|                                                                  |
//|   When InpDashSlot == DASH_OFF (0), indicators run standalone    |
//|   with their original layout and behaviour untouched.            |
//+------------------------------------------------------------------+
#ifndef __DASH_GRID_MQH__
#define __DASH_GRID_MQH__

#define DASH_PAD 6
#define DASH_GAP 6

enum ENUM_DASH_SLOT
  {
   DASH_OFF = 0,   // Standalone (off)
   DASH_TL  = 1,   // Top-Left (Slot 1: SES)
   DASH_TM  = 2,   // Top-Middle (Slot 2: SCP)
   DASH_TR  = 3,   // Top-Right (Slot 3: CSM)
   DASH_BL  = 4,   // Bottom-Left (Slot 4: FXV)
   DASH_BM  = 5,   // Bottom-Middle (Slot 5: FMM)
   DASH_BR  = 6    // Bottom-Right (Slot 6: IMM)
  };

//+------------------------------------------------------------------+
//| Compute the exact pixel rectangle (CORNER_LEFT_UPPER) for slot   |
//| 1..6 on a chart of size chartW x chartH.                         |
//+------------------------------------------------------------------+
bool DashTileRect(const int slot, const int chartW, const int chartH,
                  int &x, int &y, int &w, int &h)
  {
   if(slot < DASH_TL || slot > DASH_BR || chartW < 400 || chartH < 200)
      return(false);

   int availW = MathMax(300, chartW - 2 * DASH_PAD - 2 * DASH_GAP);
   int availH = MathMax(160, chartH - 2 * DASH_PAD - DASH_GAP);

   int w0 = (int)MathFloor(availW * 0.31);
   int w1 = (int)MathFloor(availW * 0.31);
   int w2 = availW - w0 - w1;

   int h0 = availH / 2;
   int h1 = availH - h0;

   int col = (slot - 1) % 3;
   int row = (slot - 1) / 3;

   if(col == 0)      { x = DASH_PAD; w = w0; }
   else if(col == 1) { x = DASH_PAD + w0 + DASH_GAP; w = w1; }
   else              { x = DASH_PAD + w0 + DASH_GAP + w1 + DASH_GAP; w = w2; }

   if(row == 0)      { y = DASH_PAD; h = h0; }
   else              { y = DASH_PAD + h0 + DASH_GAP; h = h1; }

   return(true);
  }

//+------------------------------------------------------------------+
//| Pick the largest font size <= baseFont (down to minFont) whose   |
//| targetCols monospace characters fit inside availW pixels at the  |
//| current Windows DPI scaling.                                     |
//+------------------------------------------------------------------+
int DashFitFont(const int baseFont, const int availW, const double targetCols,
                const string fontName = "Consolas", const int minFont = 6)
  {
   int fs = MathMax(minFont, baseFont);
   if(availW <= 0 || targetCols <= 0.0)
      return(fs);

   int dpi = (int)TerminalInfoInteger(TERMINAL_SCREEN_DPI);
   if(dpi <= 0)
      dpi = 96;

   while(fs > minFont)
     {
      uint tw = 0, th = 0;
      double cw = 0.0;
      TextSetFont(fontName, -fs * 10);
      if(TextGetSize("0000000000", tw, th) && tw > 0)
         cw = tw / 10.0;
      else
         cw = (fs * dpi / 72.0) * 0.55;

      if(targetCols * cw <= (double)availW)
         break;
      fs--;
     }
   return(fs);
  }

//+------------------------------------------------------------------+
//| True when cursor (mx, my) lies inside tile rectangle (x,y,w,h).  |
//+------------------------------------------------------------------+
bool DashHitTile(const int mx, const int my,
                 const int x, const int y, const int w, const int h)
  {
   return(mx >= x && mx < x + w && my >= y && my < y + h);
  }

//+------------------------------------------------------------------+
//| Extract cursor (x, y) from CHARTEVENT_MOUSE_WHEEL lparam, with   |
//| fallback to last CHARTEVENT_MOUSE_MOVE coordinates.              |
//+------------------------------------------------------------------+
void DashWheelXY(const long lparam, const int lastMx, const int lastMy,
                 int &x, int &y)
  {
   int wx = (int)(short)lparam;
   int wy = (int)(short)(lparam >> 16);
   if(wx == 0 && wy == 0 && (lastMx > 0 || lastMy > 0))
     {
      x = lastMx;
      y = lastMy;
     }
   else
     {
      x = wx;
      y = wy;
     }
  }

//+------------------------------------------------------------------+
//| Read chart dimensions and return false during transient tiny     |
//| sizes (window minimize / layout init / shutdown).                |
//+------------------------------------------------------------------+
bool DashChartSize(int &cw, int &ch)
  {
   cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   return(cw >= 400 && ch >= 200);
  }

//+------------------------------------------------------------------+
//| Effective chart size for docked tiles with 1.2 s shrink debounce |
//| so transient window-restore / popup-close frames never squash    |
//| the 3x2 grid into an overlapping half-height layout.             |
//| Initial sizing and growing apply immediately (0 ms lag).         |
//+------------------------------------------------------------------+
bool DashEffectiveSize(const int slot, const int lastW, const int lastH,
                       int &outW, int &outH)
  {
   static int   s_pendW  = 0;
   static int   s_pendH  = 0;
   static ulong s_pendMs = 0;

   int cw = 0, ch = 0;
   if(!DashChartSize(cw, ch))
     {
      s_pendW = 0; s_pendH = 0; s_pendMs = 0;
      if(lastW >= 400 && lastH >= 200)
        {
         outW = lastW; outH = lastH;
         return(true);
        }
      return(false);
     }
   if(slot == DASH_OFF || lastW <= 0 || lastH <= 0)
     {
      s_pendW = 0; s_pendH = 0; s_pendMs = 0;
      outW = cw; outH = ch;
      return(true);
     }
   bool bigShrink = (cw < (int)(lastW * 0.90) || ch < (int)(lastH * 0.90));
   if(!bigShrink)
     {
      s_pendW = 0; s_pendH = 0; s_pendMs = 0;
      outW = cw; outH = ch;
      return(true);
     }
   ulong now = GetTickCount64();
   if(cw == s_pendW && ch == s_pendH)
     {
      if(now - s_pendMs >= 1200)
        {
         s_pendW = 0; s_pendH = 0; s_pendMs = 0;
         outW = cw; outH = ch;
         return(true);
        }
     }
   else
     {
      s_pendW  = cw;
      s_pendH  = ch;
      s_pendMs = now;
     }
   outW = lastW;
   outH = lastH;
   return(true);
  }

//+------------------------------------------------------------------+
//| True when docked and the debounced chart size differs from       |
//| (lastW, lastH).                                                  |
//+------------------------------------------------------------------+
bool DashNeedsResize(const int slot, const int lastW, const int lastH)
  {
   if(slot == DASH_OFF)
      return(false);
   int ew = 0, eh = 0;
   if(!DashEffectiveSize(slot, lastW, lastH, ew, eh))
      return(false);
   return(ew != lastW || eh != lastH);
  }

//+------------------------------------------------------------------+
//| Shared chart event setup for docked tiles: enables move/wheel/   |
//| delete events and turns off chart mouse-scrolling without any    |
//| per-tile hover fighting. Only Slot 1 hides price/date scales.    |
//+------------------------------------------------------------------+
void DashInitChart(const int slot)
  {
   if(slot == DASH_OFF)
      return;
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);
   ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
   if(slot == DASH_TL)
     {
      ChartSetInteger(0, CHART_SHOW_PRICE_SCALE, false);
      ChartSetInteger(0, CHART_SHOW_DATE_SCALE, false);
      ChartRedraw(0);
     }
  }

#endif // __DASH_GRID_MQH__
//+------------------------------------------------------------------+
