//+------------------------------------------------------------------+
//|                                                     SesChart.mq5 |
//|  Integrated, lightweight chart overlay for all SES templates:    |
//|   - Single 1s timer & single dirty-flag ChartRedraw budget       |
//|   - Deferred first draw (candles paint immediately on chart open)|
//|   - Unified top-right card: Auto CSM/FMM/IMM + live countdown    |
//|   - Pooled Daily Pivots (Fib/Classic/Cam), Bias, Round Numbers   |
//|   - Pooled 2-candle AlertStopLine (all timeframes by default)    |
//|  Display-only: zero signal math, zero alerts, zero CSV writes.   |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.08"
#property description "Unified fast SES chart overlay: Auto CSM/FMM/IMM panel + countdown + Daily Pivots + Round Numbers + 2-bar AlertStopLine."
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
input bool                InpShowPdhPdl    = true;                // Draw yesterday's high (PDH) & low (PDL) lines
input color               InpPdhPdlColor   = C'215,150,255';      // PDH / PDL line & label color
input bool                InpShowRound     = true;                // Show round numbers (00 / 50)
input bool                InpShowHalf      = true;                // Include 50 levels
input double              InpRoundDist     = 0.0;                 // Override round step (0 = saved / auto)
input bool                InpShowRoundBox  = true;                // Show round step edit box
input bool                InpShowCloseBtn    = true;                // Show Close chart button
input bool                InpShowQuickLotBtn = true;                // Show QuickLot EA button below Close chart

//--- Alert Stop Line (2-candle swing stop on SES alert candle only)
input group "=== Alert Stop Line ==="
input bool                InpSlM5          = true;                // Show on M5
input bool                InpSlM6          = true;                // Show on M6
input bool                InpSlM10         = true;                // Show on M10
input bool                InpSlAllTf       = true;                // Show on all timeframes
input int                 InpSlLookback    = 2;                   // Candles in swing stop (2 = alert + prev)
input int                 InpSlBufferPts   = 0;                   // Extra buffer in points (0 = exact wick)
input int                 InpSlBarsSpan    = 1;                   // Line width in bars across alert candle
input color               InpSlSellColor   = clrOrangeRed;        // SELL stop line color (2-bar high)
input color               InpSlBuyColor    = clrDodgerBlue;       // BUY stop line color (2-bar low)

bool     g_booted   = false;
datetime g_lastBar0 = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "SesChart");
   SchQlCleanupTemp();
   SchDeleteAll();

   SchCdInit(InpCdNextToBar, InpCdOffset, InpCdWarnSec, 10, clrSilver, clrOrangeRed);
   SchSlInit(InpSlM5, InpSlM6, InpSlM10, InpSlAllTf,
             InpSlLookback, InpSlBufferPts, InpSlBarsSpan,
             InpSlSellColor, InpSlBuyColor, STYLE_SOLID, 2);
   SchPvInit(InpPivotMode, InpPivotView, InpPivotDays, InpShowLevel3,
             InpShowLabels, InpShowPrices, InpShowBias, InpShowYesterday,
             8, clrGold, C'240,84,84', C'38,208,124',
             InpShowRound, InpShowHalf, InpRoundDist, InpShowRoundBox, InpShowCloseBtn,
             InpShowPdhPdl, InpPdhPdlColor, InpShowQuickLotBtn);
   SchPnInit(InpPanelMode, InpPanelX, InpPanelY, InpPanelFont, InpMinSpread);

   g_booted   = false;
   g_lastBar0 = 0;
   EventSetTimer(1);
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   SchPnDeinit();
   SchDeleteAll();
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   bool force = !g_booted;
   g_booted   = true;

   bool dirty = false;
   bool slChg = SchSlUpdate();
   if(SchCdUpdate())             dirty = true;
   if(slChg)                     dirty = true;
   if(SchPvUpdate(force))        dirty = true;
   if(SchPnUpdate(force || slChg)) dirty = true;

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

   // Fast exit on intrabar ticks: OnTimer handles the 1s redraw budget
   datetime bar0 = time[rates_total - 1];
   if(g_booted && bar0 == g_lastBar0 && prev_calculated == rates_total)
      return(rates_total);

   g_lastBar0 = bar0;
   if(!g_booted)
      return(rates_total);

   bool dirty = false;
   if(SchSlUpdate())      dirty = true;
   if(SchPvUpdate(false)) dirty = true;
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
   bool dirty = false;
   if(SchPnOnEvent(id, sparam)) dirty = true;
   if(SchPvOnEvent(id, sparam)) dirty = true;
   if(id == CHARTEVENT_CHART_CHANGE && SchCdUpdate()) dirty = true;

   if(dirty)
      ChartRedraw(0);
  }
//+------------------------------------------------------------------+
