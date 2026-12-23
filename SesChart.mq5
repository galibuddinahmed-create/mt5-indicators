//+------------------------------------------------------------------+
//|                                                     SesChart.mq5 |
//|  Integrated, lightweight chart overlay for all SES templates:    |
//|   - Hybrid A CCanvas rounded dark-slate cards (QuickLot parity)  |
//|   - Immediate OnInit draw + shared burst ms timer state machine  |
//|   - Unified top-right card: Auto CSM/FMM/IMM + live countdown    |
//|   - Compact top-left card + 1-click × close + QuickLot toggle    |
//|   - Pooled native right-edge level labels + 2-bar AlertStopLine  |
//|  Display-only: zero signal math, zero alerts, zero CSV writes.   |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.46"
#property description "Unified fast SES chart overlay: CCanvas rounded CSM/FMM/IMM panel + countdown + Daily Pivots + Round Numbers + price pills + 2-bar AlertStopLine + QuickLot loader."
#property indicator_chart_window
#property indicator_plots 0

#include <SesChartCore.mqh>
#include <SesChartCountdown.mqh>
#include <SesChartStopLine.mqh>
#include <SesChartPivots.mqh>
#include <SesChartPanel.mqh>
#include <SesChartQuickLot.mqh>

//--- Panel & Countdown
input group "=== Panel & Countdown ==="
input ENUM_SCH_PANEL_MODE InpPanelMode     = SCH_PANEL_AUTO; // Panel mode (Auto = CSM on FX, IMM on Indices)
input double              InpMinSpread     = 1.0;            // CSM minimum spread highlight
input int                 InpPanelX        = 10;             // Panel right margin (px)
input int                 InpPanelY        = 18;             // Panel top margin (px)
input int                 InpPanelFont     = 9;              // Panel font size
input bool                InpCdNextToBar   = true;           // Also show countdown next to live candle
input int                 InpCdOffset      = 25;             // Countdown gap right of candle (px)
input int                 InpCdWarnSec     = 30;             // Countdown warning threshold (seconds)
input bool                InpEnableHotkeys = false;          // Enable hotkeys (Q=QuickLot, M=Mode, Z=Zen, R=Scale)

//--- Daily Pivots & Round Numbers
input group "=== Daily Pivots & Round Numbers ==="
input ENUM_SCH_PIVOT_MODE InpPivotMode     = SCH_PIVOT_FIBONACCI; // Pivot formula
input ENUM_SCH_PIVOT_VIEW InpPivotView     = SCH_VIEW_TODAY;      // View (Today or Last N days)
input int                 InpPivotDays     = 5;                   // Days to draw (Last N days view)
input bool                InpShowLevel3    = true;                // Show R3 / S3
input bool                InpShowLabels    = true;                // Show pivot level labels
input bool                InpShowPrices    = true;                // Include prices on pivot labels
input bool                InpShowBias      = true;                // Show daily bias (top-left)
input bool                InpShowYesterday = true;                // Show yesterday C (or H/L/C when PDH/PDL off)
input bool                InpShowPdhPdl    = true;                // Draw yesterday's high (PDH) & low (PDL) lines
input color               InpPdhPdlColor   = C'215,150,255';      // PDH / PDL line & label color
input bool                InpShowRound     = true;                // Show round numbers (00 / 50)
input bool                InpShowHalf      = true;                // Include 50 levels
input double              InpRoundDist     = 0.0;                 // Override round step (0 = saved / auto)
input bool                InpShowRoundBox  = true;                // Show round step edit box
input bool                InpShowCloseBtn    = true;              // Show Close chart button
input bool                InpShowQuickLotBtn = true;              // Show QuickLot EA button
input bool                InpScaleFix        = true;              // Auto-enable Scale Fix (free vertical dragging)

//--- Alert Stop Line (2-candle swing stop on SES alert candle only)
input group "=== Alert Stop Line ==="
input bool                InpSlM5          = true;                // Show on M5
input bool                InpSlM6          = true;                // Show on M6
input bool                InpSlM10         = true;                // Show on M10
input bool                InpSlAllTf       = true;                // Show on all timeframes
input int                 InpSlLookback    = 2;                   // Candles in swing stop (2 = alert + prev)
input int                 InpSlBufferPts   = 0;                   // Extra buffer in points (0 = exact wick)
input int                 InpSlBarsSpan    = 2;                   // Line width in bars across alert candle
input color               InpSlSellColor   = C'240,84,84';        // SELL stop line color (2-bar high)
input color               InpSlBuyColor    = C'86,156,255';       // BUY stop line color (2-bar low)

bool     g_booted       = false;
bool     g_scaleFixDone = false;
datetime g_lastBar0     = 0;
int      g_chartW       = 0;
int      g_chartH       = 0;
int      g_timerMode    = 0;   // 0=unset, 1=1s idle, 2=200ms close-snap, 3=33ms anim
ulong    g_last1sMs     = 0;

//+------------------------------------------------------------------+
//| Shared burst ms timer state machine (MT5 allows 1 timer/program) |
//+------------------------------------------------------------------+
void SchSyncTimer()
  {
   int want = 1;
   if(SchPnIsAnimating())
      want = 3;
   else if(SchCdNeedsFastTimer())
      want = 2;

   if(want == g_timerMode)
      return;
   bool ok = false;
   if(want == 3)
      ok = EventSetMillisecondTimer(33);
   else if(want == 2)
      ok = EventSetMillisecondTimer(200);
   else
      ok = EventSetTimer(1);
   if(ok)
      g_timerMode = want;
  }

//+------------------------------------------------------------------+
//| Sync QuickLot wake anchor (handles stacked narrow charts) and    |
//| floating countdown card-avoid rectangles.                        |
//+------------------------------------------------------------------+
void SchSyncLayout()
  {
   int pvR = SchPvRight();
   int pvB = SchPvBottom();
   int pnL = SchPnLeft();
   int pnB = SchPnBottom();
   int gap = SchS(6);

   int qlX = SchS(10);
   int qlY = SchPnIsStacked() ? (pnB + gap) : (pvB + gap);
   if(qlY < SchS(InpPanelY) + gap)
      qlY = SchS(InpPanelY) + gap;
   SchPvSetQlAnchor(qlX, qlY);

   SchCdSetAvoidRects(pvR, pvB, (pnL > 0 ? pnL : -1), (pnL > 0 ? pnB : -1));
  }

//+------------------------------------------------------------------+
//| Enable CHART_SCALEFIX once MT5 frames the symbol's real candles  |
//| (avoids hardcoded template bounds and lets you drag up/down).    |
//+------------------------------------------------------------------+
bool SchApplyScaleFix()
  {
   if(!InpScaleFix || g_scaleFixDone)
      return(false);
   if(ChartGetInteger(0, CHART_SCALEFIX, 0) != 0 || ChartGetInteger(0, CHART_SCALEFIX_11, 0) != 0)
     {
      g_scaleFixDone = true;
      return(false);
     }
   int visBars = (int)ChartGetInteger(0, CHART_VISIBLE_BARS, 0);
   if(visBars < 5)
      return(false);
   double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   if(pMax <= pMin || (pMax - pMin) <= _Point)
      return(false);

   int firstVis = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   int refBar   = MathMax(0, firstVis - visBars / 2);
   double px    = iClose(_Symbol, _Period, refBar);
   if(px <= 0.0)
      return(false);
   double span = pMax - pMin;
   if(px < pMin - span * 0.1 || px > pMax + span * 0.1)
      return(false);

   if(ChartSetInteger(0, CHART_SCALEFIX_11, false) &&
      ChartSetDouble(0, CHART_FIXED_MIN, pMin) &&
      ChartSetDouble(0, CHART_FIXED_MAX, pMax) &&
      ChartSetInteger(0, CHART_SCALEFIX, true))
     {
      g_scaleFixDone = true;
      return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Re-center Scale Fix around currently visible bars (hotkey 'R')   |
//+------------------------------------------------------------------+
bool SchRecenterScaleFix()
  {
   int visBars  = (int)ChartGetInteger(0, CHART_VISIBLE_BARS, 0);
   int firstVis = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   if(visBars < 2 || firstVis < 0)
      return(false);

   int startBar = MathMax(0, firstVis - visBars + 1);
   int count    = MathMin(visBars, firstVis - startBar + 1);
   if(count < 1)
      return(false);

   int hiIdx = iHighest(_Symbol, _Period, MODE_HIGH, count, startBar);
   int loIdx = iLowest(_Symbol, _Period, MODE_LOW, count, startBar);
   if(hiIdx < 0 || loIdx < 0)
      return(false);

   double hi = iHigh(_Symbol, _Period, hiIdx);
   double lo = iLow(_Symbol, _Period, loIdx);
   if(hi <= lo)
      return(false);

   double pad  = (hi - lo) * 0.12;
   double pMin = lo - pad;
   double pMax = hi + pad;
   if(ChartSetInteger(0, CHART_SCALEFIX_11, false) &&
      ChartSetDouble(0, CHART_FIXED_MIN, pMin) &&
      ChartSetDouble(0, CHART_FIXED_MAX, pMax) &&
      ChartSetInteger(0, CHART_SCALEFIX, true))
     {
      g_scaleFixDone = true;
      return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "SesChart");
   SchQlCleanupTemp();
   SchDeleteAll();

   g_chartW    = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   g_chartH    = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   g_timerMode = 0;
   g_last1sMs  = GetTickCount64();

   SchCdInit(InpCdNextToBar, InpCdOffset, InpCdWarnSec, 10, SCH_CLR_MUTED, SCH_CLR_BEAR);
   SchSlInit(InpSlM5, InpSlM6, InpSlM10, InpSlAllTf,
             InpSlLookback, InpSlBufferPts, InpSlBarsSpan,
             InpSlSellColor, InpSlBuyColor, STYLE_SOLID, 2);
   SchPvInit(InpPivotMode, InpPivotView, InpPivotDays, InpShowLevel3,
             InpShowLabels, InpShowPrices, InpShowBias, InpShowYesterday,
             8, clrGold, SCH_CLR_BEAR, SCH_CLR_BULL,
             InpShowRound, InpShowHalf, InpRoundDist, InpShowRoundBox, InpShowCloseBtn,
             InpShowPdhPdl, InpPdhPdlColor, InpShowQuickLotBtn, InpPanelY, InpEnableHotkeys);
   SchPnInit(InpPanelMode, InpPanelX, InpPanelY, InpPanelFont, InpMinSpread, g_chartW);
   SchPnSetZen(SchPvIsZen());

   // Immediate UI paint (refresh countdown text before panel header, then position bar label)
   datetime curBar0 = iTime(_Symbol, _Period, 0);
   datetime curD1   = iTime(_Symbol, PERIOD_D1, 0);
   SchSlUpdate(curBar0);
   SchCdUpdateTime(curBar0, true);
   SchPvUpdate(true, curBar0, curD1, g_chartW, g_chartH);
   SchPnUpdate(true, g_chartW);
   SchSyncLayout();
   SchCdUpdate(curBar0, g_chartW, g_chartH, true);

   g_booted       = true;
   g_scaleFixDone = false;
   g_lastBar0     = curBar0;
   SchApplyScaleFix();
   ChartRedraw(0);
   SchSyncTimer();
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   g_timerMode = 0;
   SchPvDeinit(reason);
   SchPnDeinit(reason);
   SchDeleteAll();
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   ulong nowMs = GetTickCount64();
   bool dirty = false;

   bool wasAnim = SchPnIsAnimating();
   if(wasAnim)
     {
      if(SchPnStepAnim())
         dirty = true;
     }

   datetime curBar0 = iTime(_Symbol, _Period, 0);
   bool run1s = (g_timerMode <= 1 || (nowMs - g_last1sMs) >= 1000);
   if(run1s)
     {
      g_last1sMs = nowMs;
      datetime curD1 = iTime(_Symbol, PERIOD_D1, 0);
      bool slChg = SchSlUpdate(curBar0);
      if(slChg)                                                   dirty = true;
      if(SchCdUpdate(curBar0, g_chartW, g_chartH, false))         dirty = true;
      if(SchPvUpdate(false, curBar0, curD1, g_chartW, g_chartH))  dirty = true;
      if(SchPnUpdate(slChg, g_chartW))                            dirty = true;
      if(!SchPnIsAnimating())
         SchSyncLayout();
      if(SchApplyScaleFix())                                      dirty = true;
     }
   else if(g_timerMode == 2)
     {
      // 200 ms close-snap inside final 5 s of candle (both bar label & header)
      if(SchCdUpdate(curBar0, g_chartW, g_chartH, false))         dirty = true;
      if(SchPnUpdate(false, g_chartW))                            dirty = true;
     }

   if(wasAnim && !SchPnIsAnimating())
     {
      SchSyncLayout();
      if(SchCdUpdate(curBar0, g_chartW, g_chartH, false))         dirty = true;
     }

   if(dirty)
      ChartRedraw(0);
   SchSyncTimer();
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(rates_total <= 0)
      return(0);

   datetime bar0 = time[rates_total - 1];
   if(g_booted && bar0 == g_lastBar0 && prev_calculated == rates_total)
      return(rates_total);

   g_lastBar0 = bar0;
   if(!g_booted)
      return(rates_total);

   datetime curD1 = iTime(_Symbol, PERIOD_D1, 0);
   bool dirty = false;
   if(SchSlUpdate(bar0))                                   dirty = true;
   if(SchPvUpdate(false, bar0, curD1, g_chartW, g_chartH)) dirty = true;
   if(SchApplyScaleFix())                                  dirty = true;
   if(dirty)
     {
      g_last1sMs = GetTickCount64();
      ChartRedraw(0);
     }

   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_CUSTOM + 7702)
     {
      bool b1 = SchPvBringToFront();
      bool b2 = SchPnBringToFront();
      if(b1 || b2)
        {
         EventChartCustom(0, 7703, 0, 0, "");
         ChartRedraw(0);
        }
      return;
     }

   if(id == CHARTEVENT_CHART_CHANGE)
     {
      g_chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      g_chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
      SchPvEnsureCanvas();
      SchPnEnsureCanvas();
     }

   datetime curBar0 = (id == CHARTEVENT_CHART_CHANGE || id == CHARTEVENT_OBJECT_ENDEDIT || id == CHARTEVENT_KEYDOWN)
                      ? iTime(_Symbol, _Period, 0) : g_lastBar0;
   bool dirty = false;

   // Always pass Esc to pivots so edit focus clears even when hotkeys are disabled
   if(id == CHARTEVENT_KEYDOWN && lparam == 27)
     {
      if(SchPvOnEvent(id, sparam, curBar0, g_chartW, g_chartH, lparam))
         dirty = true;
     }
   else if(InpEnableHotkeys && id == CHARTEVENT_KEYDOWN && !SchPvIsEditFocused())
     {
      bool noMod = (TerminalInfoInteger(TERMINAL_KEYSTATE_CONTROL) >= 0 &&
                    TerminalInfoInteger(TERMINAL_KEYSTATE_MENU) >= 0 &&
                    TerminalInfoInteger(TERMINAL_KEYSTATE_SHIFT) >= 0);
      if(noMod)
        {
         if(lparam == 'Q')
           {
            if(InpShowQuickLotBtn && !SchQlIsReloading())
              {
               SchSyncLayout();
               if(SchPvOnEvent(CHARTEVENT_OBJECT_CLICK, "SCH_PV_QL", curBar0, g_chartW, g_chartH))
                  dirty = true;
              }
           }
         else if(lparam == 'M')
           {
            SchPnCycleMode();
            dirty = true;
           }
         else if(lparam == 'Z')
           {
            if(SchPvOnKey(lparam))
              {
               SchPnSetZen(SchPvIsZen());
               SchSyncLayout();
               SchCdUpdate(curBar0, g_chartW, g_chartH, true);
               dirty = true;
              }
           }
         else if(lparam == 'R')
           {
            if(SchRecenterScaleFix())
               dirty = true;
           }
        }
     }

   if(SchPnOnEvent(id, sparam, g_chartW))                              dirty = true;
   if(SchPvOnEvent(id, sparam, curBar0, g_chartW, g_chartH, lparam))   dirty = true;

   if(id == CHARTEVENT_CHART_CHANGE || dirty)
     {
      if(!SchPnIsAnimating())
         SchSyncLayout();
      if(id == CHARTEVENT_CHART_CHANGE && SchCdUpdate(curBar0, g_chartW, g_chartH, false))
         dirty = true;
     }

   if(dirty)
      ChartRedraw(0);
   SchSyncTimer();
  }
//+------------------------------------------------------------------+
