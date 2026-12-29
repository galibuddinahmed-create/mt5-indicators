//+------------------------------------------------------------------+
//|                                                     SesChart.mq5 |
//|  Integrated, lightweight chart overlay for all SES templates:    |
//|   - Immediate OnInit draw + single throttled 1s timer budget     |
//|   - Unified top-right card: Auto CSM/FMM/IMM + live countdown    |
//|   - Compact native top-left card + muted 1-click x close         |
//|   - QuickLot 2.00 instant standby (7701) + anchor GVs            |
//|   - 2-point Y-interpolated right-edge pivot/RN labels            |
//|   - Pure native MT5 objects: zero CCanvas, zero burst timer      |
//|  Display-only: zero signal math, zero alerts, zero CSV writes.   |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "2.07"
#property description "Clean native SES chart overlay: compact CSM/FMM/IMM & QuickLot cards + live countdown + Daily Pivots + Round Numbers + trigger-wick AlertStopLine."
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
input int                 InpCoilMins      = 120;            // Show COIL alert within N min (0 = off)
input int                 InpNewsBeforeMin = 60;             // Red news warning: min before (0 = off)
input int                 InpNewsAfterMin  = 10;             // Red news warning: min after

//--- Daily Pivots & Round Numbers
input group "=== Daily Pivots & Round Numbers ==="
input ENUM_SCH_PIVOT_MODE InpPivotMode     = SCH_PIVOT_FIBONACCI; // Pivot formula
input ENUM_SCH_PIVOT_VIEW InpPivotView     = SCH_VIEW_TODAY;      // View (Today or Last N days)
input int                 InpPivotDays     = 5;                   // Days to draw (Last N days view)
input bool                InpShowLevel3    = true;                // Show R3 / S3
input bool                InpShowLabels    = true;                // Show pivot level labels
input bool                InpShowPrices    = true;                // Include prices on pivot labels
input bool                InpShowBias      = true;                // Show daily bias (top-left)
input bool                InpShowYesterday = true;                // Show yesterday H / L / C
input bool                InpShowRound     = true;                // Show round numbers (00 / 50)
input bool                InpShowHalf      = true;                // Include 50 levels
input double              InpRoundDist     = 0.0;                 // Override round step (0 = saved / auto)
input bool                InpShowRoundBox  = true;                // Show round step edit box
input bool                InpShowCloseBtn    = true;              // Show Close chart button
input bool                InpShowQuickLotBtn = true;              // Show QuickLot EA button
input bool                InpScaleFix        = true;              // Auto-enable Scale Fix (free vertical dragging)

//--- Alert Stop Line (trigger candle wick stop on SES alert candle only)
input group "=== Alert Stop Line ==="
input bool                InpSlM5          = true;                // Show on M5
input bool                InpSlM6          = true;                // Show on M6
input bool                InpSlM10         = true;                // Show on M10
input bool                InpSlAllTf       = true;                // Show on all timeframes
input int                 InpSlBars        = 1;                   // Candles in stop (1 = trigger candle wick)
input int                 InpSlBufferPts   = 0;                   // Extra buffer in points (0 = exact wick)
input int                 InpSlBarsSpan    = 2;                   // Line width in bars across alert candle
input color               InpSlSellColor   = C'240,84,84';        // SELL stop line color (trigger high)
input color               InpSlBuyColor    = C'86,156,255';       // BUY stop line color (trigger low)

bool     g_booted        = false;
bool     g_scaleFixDone  = false;
int      g_scaleFixTries = 0;
int      g_clrCheckLeft  = 5;
datetime g_lastBar0      = 0;
int      g_chartW        = 0;
int      g_chartH        = 0;

//+------------------------------------------------------------------+
//| Repair MT5's ChartApplyTemplate() candle-colour swap bug         |
//| (Bar up & Bear candle crossed -> turquoise bodies + red outlines |
//| on every candle) in-place without reloading the template.        |
//+------------------------------------------------------------------+
bool SchFixCandleColors()
  {
   if(g_clrCheckLeft <= 0)
      return(false);
   g_clrCheckLeft--;

   long up   = ChartGetInteger(0, CHART_COLOR_CHART_UP);
   long down = ChartGetInteger(0, CHART_COLOR_CHART_DOWN);
   long bull = ChartGetInteger(0, CHART_COLOR_CANDLE_BULL);
   long bear = ChartGetInteger(0, CHART_COLOR_CANDLE_BEAR);
   if(up >= 0 && down >= 0 && bull >= 0 && bear >= 0 && up == bull && down == bear && bull != bear)
      return(false);

   // Standard SES turquoise bull / red bear palette (matches SES Chart (clean).tpl)
   const long defBull = 13749760;
   const long defBear = 255;
   long useBull = (up == defBull && down == defBear) ? up : defBull;
   long useBear = (up == defBull && down == defBear) ? down : defBear;

   ChartSetInteger(0, CHART_COLOR_CHART_UP,    useBull);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, useBull);
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN,  useBear);
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, useBear);
   return(true);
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
   if(g_scaleFixTries >= 10)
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

   // Enable CHART_SCALEFIX first, then set bounds; do not mark done until a
   // subsequent tick reads back CHART_SCALEFIX != 0 (prevents ChartApplyTemplate
   // from overwriting scale_fix=0 after OnInit).
   g_scaleFixTries++;
   ChartSetInteger(0, CHART_SCALEFIX, true);
   ChartSetDouble(0, CHART_FIXED_MIN, pMin);
   ChartSetDouble(0, CHART_FIXED_MAX, pMax);
   return(true);
  }

//+------------------------------------------------------------------+
void SchSyncQlAnchor()
  {
   int ay = SchPnIsStacked() ? (SchPnBottom() + SchS(5)) : (SchPvBottom() + SchS(5));
   SchPvSetQlAnchor(SchS(10), ay);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "SesChart");
   SchQlCleanupTemp();
   SchDeleteAll();

   g_chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   g_chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);

   SchCdInit(InpCdNextToBar, InpCdOffset, InpCdWarnSec, 10, clrSilver, SCH_CLR_BEAR);
   SchSlInit(InpSlM5, InpSlM6, InpSlM10, InpSlAllTf,
             InpSlBars, InpSlBufferPts, InpSlBarsSpan,
             InpSlSellColor, InpSlBuyColor, STYLE_SOLID, 2);
   SchPvInit(InpPivotMode, InpPivotView, InpPivotDays, InpShowLevel3,
             InpShowLabels, InpShowPrices, InpShowBias, InpShowYesterday,
             8, clrGold, SCH_CLR_BEAR, SCH_CLR_BULL,
             InpShowRound, InpShowHalf, InpRoundDist, InpShowRoundBox, InpShowCloseBtn,
             InpShowQuickLotBtn, InpPanelY);
   SchPnInit(InpPanelMode, InpPanelX, InpPanelY, InpPanelFont, InpMinSpread, g_chartW,
             InpCoilMins, InpNewsBeforeMin, InpNewsAfterMin);

   // Immediate UI paint (countdown BEFORE panel so header never flashes --:--)
   datetime curBar0 = iTime(_Symbol, _Period, 0);
   datetime curD1   = iTime(_Symbol, PERIOD_D1, 0);
   SchSlUpdate(curBar0);
   SchPvUpdate(true, curBar0, curD1, g_chartW, g_chartH);
   SchCdUpdate(curBar0, g_chartW, g_chartH, true);
   SchPnUpdate(true, g_chartW);
   SchSyncQlAnchor();
   g_booted        = true;
   g_scaleFixDone  = false;
   g_scaleFixTries = 0;
   g_clrCheckLeft  = 5;
   g_lastBar0      = curBar0;
   SchFixCandleColors();
   ChartRedraw(0);
   EventSetTimer(1);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   SchPnDeinit(reason);
   SchDeleteAll();
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   datetime curBar0 = iTime(_Symbol, _Period, 0);
   datetime curD1   = iTime(_Symbol, PERIOD_D1, 0);
   bool dirty = false;

   bool slChg = SchSlUpdate(curBar0);
   if(slChg)                                                   dirty = true;
   int prevPvR = SchPvRight(), prevPvB = SchPvBottom();
   if(SchPvUpdate(false, curBar0, curD1, g_chartW, g_chartH))  dirty = true;
   if(SchCdUpdate(curBar0, g_chartW, g_chartH, false))         dirty = true;
   bool pvGeomChg = (SchPvRight() != prevPvR || SchPvBottom() != prevPvB);
   if(SchPnUpdate(slChg, g_chartW))                            dirty = true;
   else if(pvGeomChg && SchPnLayout(g_chartW))                 dirty = true;
   if(dirty)                                                   SchSyncQlAnchor();
   if(SchFixCandleColors())                                    dirty = true;
   if(SchApplyScaleFix())                                      dirty = true;

   if(dirty)
      ChartRedraw(0);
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
   int prevPvR = SchPvRight(), prevPvB = SchPvBottom();
   if(SchPvUpdate(false, bar0, curD1, g_chartW, g_chartH)) dirty = true;
   if(SchCdUpdate(bar0, g_chartW, g_chartH, false))        dirty = true;
   if((SchPvRight() != prevPvR || SchPvBottom() != prevPvB) && SchPnLayout(g_chartW))
      dirty = true;
   if(dirty)                                               SchSyncQlAnchor();
   if(SchApplyScaleFix())                                  dirty = true;
   if(dirty)
      ChartRedraw(0);

   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      g_chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      g_chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
     }

   datetime curBar0 = (id == CHARTEVENT_CHART_CHANGE || id == CHARTEVENT_OBJECT_ENDEDIT)
                      ? iTime(_Symbol, _Period, 0) : g_lastBar0;
   bool dirty = false;
   if(SchPnOnEvent(id, sparam, g_chartW))                        dirty = true;
   int prevPvR = SchPvRight(), prevPvB = SchPvBottom();
   if(SchPvOnEvent(id, sparam, curBar0, g_chartW, g_chartH))     dirty = true;
   if((SchPvRight() != prevPvR || SchPvBottom() != prevPvB) && SchPnLayout(g_chartW))
      dirty = true;
   if(dirty)                                                     SchSyncQlAnchor();
   if(id == CHARTEVENT_CHART_CHANGE && SchCdUpdate(curBar0, g_chartW, g_chartH, false))
      dirty = true;

   if(dirty)
      ChartRedraw(0);
  }
//+------------------------------------------------------------------+