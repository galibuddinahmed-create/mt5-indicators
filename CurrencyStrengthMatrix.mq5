//+------------------------------------------------------------------+
//|                                       CurrencyStrengthMatrix.mq5  |
//|   Relative Currency Strength Matrix + Potential Trades           |
//|   v2.91  MARKET line: the 28 pairs' activity vs usual            |
//|   Panel 1: per-currency strength (log-return, ATR-normalized,    |
//|            MTF-blended, z-scored, ranked), then a MARKET line:    |
//|            QUIET / NORMAL / ACTIVE from candle size vs usual.     |
//|   Panel 2: POTENTIAL TRADES - every strong(+) vs weak(-) pair    |
//|            with gap >= InpMinSpread: the furthest daily pivot     |
//|            hit today in the trade direction (DailyPivots math),   |
//|            ADX and ATR-stretch; the move state is in the tooltip  |
//|   v2.92  publishes POTENTIAL TRADES as terminal global variables |
//|            CSM_L_<PAIR> (+1 buy, -1 sell, 0 not listed) and the  |
//|            heartbeat CSM_L_TIME, read by SmaEngulfScanner.        |
//|   v3.00  SGD and XAU (gold) as two more rows, measured against   |
//|            the 8 with missing pairs filled from crosses          |
//|            (Include\CurrencyStrengthExtra.mqh). The 8's values   |
//|            and their list rows don't change.                     |
//|   v3.01  POTENTIAL TRADES scrolls (mouse wheel over it, or the   |
//|            page arrows) when longer than the strength column.    |
//|   v3.10  ZAR and MXN too (USDZAR, EURZAR, USDMXN, EURMXN; the    |
//|            rest filled through USD), the same way as SGD / XAU.  |
//|   v3.11  ZAR and MXN removed again (Galib's request).            |
//|   v3.20  XAG (silver) too, from XAGUSD (the rest filled through  |
//|            USD), the same way as SGD / XAU.                      |
//|   v3.30  MXN again (USDMXN, EURMXN; the rest filled through       |
//|            USD), as in 3.10, without ZAR (Galib's request).       |
//|   v3.40  InpMinRawSd (0.50): soft floor on cross-currency SD      |
//|            before z-scoring, shrinking scores toward 0 on quiet   |
//|            sideways days so pairs drop off POTENTIAL TRADES.      |
//|   v3.50  Visual redesign matching SmaEngulfScanner 1.62: dark     |
//|            slate chrome, status & BUY/SELL/pivot pills, improved  |
//|            diverging strength/weakness bar graph (recessed tracks,|
//|            +/-50% grid ticks, zero axis, luminous bar tips, top/  |
//|            bottom rank emphasis), clickable top signal card, mini |
//|            market activity gauge, and click-anywhere trade rows.  |
//|   Strength engine: Include\CurrencyStrengthCore.mqh (shared with |
//|   PairStrengthSpread so both show the same numbers).             |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "3.51"
#define   CSM_VERSION "3.51"
#property indicator_chart_window
#property indicator_plots 0

//--- which timeframe(s) the strength is measured on
enum ENUM_CS_TF_MODE
  {
   CS_TF_FIXED = 0,   // Fixed: Primary (+ Confirmation) TF settings
   CS_TF_CHART = 1    // Chart timeframe (follows the chart)
  };

//--- strength inputs
input ENUM_CS_TF_MODE   InpTFMode         = CS_TF_FIXED; // Strength timeframe
input int               InpROCPeriod      = 14;          // Return lookback (bars)
input ENUM_TIMEFRAMES   InpTimeframe      = PERIOD_H1;   // Primary timeframe (Fixed mode)
input bool              InpUseMTF         = true;        // Blend a confirmation timeframe (Fixed mode)
input ENUM_TIMEFRAMES   InpConfirmTF      = PERIOD_H4;   // Confirmation timeframe (Fixed mode)
input double            InpPrimaryWeight  = 0.65;        // Weight on primary TF (0..1)
input bool              InpVolNormalize   = true;        // ATR-normalize returns
input int               InpATRPeriod      = 14;          // ATR period for normalization
input bool              InpZScoreScale    = true;        // Scale output to bounded z-score
input double            InpScaleCap       = 10.0;        // Output clamp (+/-)
input double            InpMinRawSd       = 0.50;        // Min raw cross-currency SD before z-scoring (0 = off; dampens quiet days)
input int               InpSmoothPeriod   = 3;           // EMA smoothing on strength (bars)
input bool              InpExtraCcy       = true;        // Add SGD, gold, silver and MXN (missing pairs filled from crosses)
//--- move scanner inputs
input bool              InpShowScanner    = true;        // Show POTENTIAL TRADES list
input double            InpMinSpread      = 1.0;         // Potential trade: min strength gap (strong - weak)
input int               InpScanCount      = 0;           // Max pairs to list (0 = all)
input int               InpListRows       = 0;           // Rows shown, scroll for more (0 = as tall as the strength column)
input int               InpADXPeriod      = 14;          // ADX period (trend strength)
input double            InpADXTrend       = 23.0;        // ADX >= this = trending
input int               InpADXSlope       = 3;           // Bars to gauge ADX rising
input int               InpExtEMA         = 50;          // EMA period (extension anchor)
input double            InpStretchEarly   = 1.5;         // <= ATR-stretch = early/room
input double            InpStretchMax     = 3.0;         // > ATR-stretch = extended/revert
//--- market activity inputs
input bool              InpShowActivity   = true;        // Show MARKET activity line
input ENUM_TIMEFRAMES   InpActTF          = PERIOD_M15;  // Activity: timeframe
input int               InpActBars        = 4;           // Activity: recent closed bars (4 x M15 = last hour)
input int               InpActBaseBars    = 480;         // Activity: usual = average of this many bars (480 x M15 = 1 week)
input double            InpActQuiet       = 75.0;        // Activity: QUIET below this % of usual
input double            InpActBusy        = 125.0;       // Activity: ACTIVE above this % of usual
input int               InpActRollover    = 75;          // Activity: skip bars this many min after server midnight (rollover; 0 = off)
//--- open-chart button
input ENUM_TIMEFRAMES   InpOpenTF         = PERIOD_CURRENT; // OPEN button: chart timeframe
input string            InpOpenTemplate   = "regular currency pair ltf (clean)"; // OPEN button: template for new charts ("" = none)
#include <DashGrid.mqh>

//--- display inputs
input ENUM_DASH_SLOT    InpDashSlot       = DASH_OFF;    // Dashboard slot (0 = standalone)
input int               InpRefreshSeconds = 5;           // Recalc throttle (seconds)
input string            InpSuffix         = "";          // Broker symbol suffix e.g. ".m"
input int               InpPanelX         = 10;          // Panel left edge (px)
input int               InpPanelY         = 22;          // Panel top edge (px)
input int               InpFontSize       = 10;          // Font size
input color             InpHeaderColor    = clrGold;     // Header text color
input color             InpBgColor        = C'22,24,32'; // Panel background
input color             InpAccentColor    = C'86,156,255'; // Accent (title bar)

#include <CurrencyStrengthCore.mqh>
#include <CurrencyStrengthExtra.mqh>

//--- scanner indicator handles (primary TF), by unified pair index:
//    0..27 the core's pairs, 28.. the SGD / gold pairs (3.00; ZAR / MXN in 3.10), then XAGUSD (3.20), USDMXN, EURMXN (3.30)
int     g_adxP[CSX_PAIR_TOTAL];
int     g_emaP[CSX_PAIR_TOTAL];

string  g_prefix = "CSM_";
#define CSM_LIST_GV "CSM_L_"   // published POTENTIAL TRADES: CSM_L_<PAIR>, CSM_L_TIME

//--- scanner output
struct ScanRes
  {
   int    pidx;
   string sym;
   int    dir;        // +1 = BUY symbol, -1 = SELL symbol (both = long strong ccy)
   string state;
   color  col;
   double adx;
   double stretch;    // ATR-stretch oriented to the trade direction
   double spread;     // strength spread (sort key)
   bool   ready;      // ADX/EMA/ATR data available for the state
   int    pivLevel;   // furthest R (BUY) / S (SELL) level hit today: 1..3, 0 = none, -1 = D1 data loading
   double pivPP;      // today's pivot point
   double pivLv[3];   // R1..R3 (BUY) or S1..S3 (SELL)
   double pivExt;     // today's high (BUY) or low (SELL)
  };
ScanRes g_scan[];
int     g_scanN = 0;

//--- scrolling the list (3.01)
#define LIST_SLOTS 64                // most rows drawn at once
int     g_listTop    = 0;            // g_scan index of the first row shown
int     g_listVis    = 0;            // rows shown
bool    g_listScroll = false;        // longer than the rows shown
int     g_listL = 0, g_listT = 0, g_listR = 0, g_listB = 0;   // list area, px
string  g_slotSym[LIST_SLOTS];       // symbol drawn in each row, for click-to-open
string  g_topSigSym      = "";       // broker symbol for the top signal card (clickable)
bool    g_overList       = false;    // mouse over the list
bool    g_chartScrollOff = false;    // CSM turned the chart's mouse scrolling off
int     g_ccyTop         = 0;        // docked: first visible currency rank when scrolled
int     g_ccyVis         = 0;        // docked: visible currency rows
int     g_ccyTotal       = 0;        // docked: total shown currencies
bool    g_ccyScroll      = false;    // docked: currency column scrolling active
int     g_ccyL = 0, g_ccyT = 0, g_ccyR = 0, g_ccyB = 0;
int     g_lastMx = 0, g_lastMy = 0;
int     g_lastCW = 0, g_lastCH = 0;
string  g_lastDrawSig    = "";
string  g_used[];                    // objects drawn on this pass (unused ones swept)

//--- market activity output
enum ENUM_ACT_STATE { ACT_LOADING, ACT_QUIET, ACT_NORMAL, ACT_ACTIVE, ACT_CLOSED };
ENUM_ACT_STATE g_actState = ACT_LOADING;
double   g_actPct   = 0.0;           // market: mean of the pairs' recent / usual, in %
int      g_actPairs = 0;             // pairs measured
int      g_actAbove = 0;             // of those, moving more than usual
int      g_actFound = 0;             // pairs found on this broker
double   g_actRatio[PAIR_COUNT];     // per pair recent / usual, -1 = no data yet
datetime g_actFor[PAIR_COUNT];       // newest bar's open time when the ratio was taken

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   if(InpDashSlot != DASH_OFF)
      DashInitChart(InpDashSlot);
   else
     {
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
      ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);   // scroll the list (3.01)
      ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
     }

   CS_Init(InpShowScanner, InpTFMode == CS_TF_CHART);
   CSX_Init(InpExtraCcy, InpShowScanner);

   for(int p = 0; p < CSX_PAIR_TOTAL; p++)
     {
      g_adxP[p] = INVALID_HANDLE;
      g_emaP[p] = INVALID_HANDLE;
      if(!InpShowScanner || !CSX_PairResolved(p)) continue;
      g_adxP[p] = iADX(CSX_PairSym(p), g_tfPrim, InpADXPeriod);
      g_emaP[p] = iMA(CSX_PairSym(p), g_tfPrim, InpExtEMA, 0, MODE_EMA, PRICE_CLOSE);
     }

   // touch the activity series so the terminal starts loading history
   ArrayInitialize(g_actRatio, -1.0);
   ArrayInitialize(g_actFor, 0);
   if(InpShowActivity)
      for(int p = 0; p < PAIR_COUNT; p++)
        {
         if(!g_resolved[p]) continue;
         double tmp[];
         CopyClose(g_sym[p], InpActTF, 0, 2, tmp);
        }

   IndicatorSetString(INDICATOR_SHORTNAME, "Currency Strength + Potential Trades");
   g_lastDrawSig = "";
   g_tick = (InpDashSlot != DASH_OFF) ? (InpDashSlot % 5) : 0;
   EventSetTimer(1);
   Recalc();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   CS_Release();
   CSX_Release();
   for(int p = 0; p < CSX_PAIR_TOTAL; p++)
     {
      if(g_adxP[p] != INVALID_HANDLE) IndicatorRelease(g_adxP[p]);
      if(g_emaP[p] != INVALID_HANDLE) IndicatorRelease(g_emaP[p]);
     }
   GlobalVariablesDeleteAll(CSM_LIST_GV);
   if(InpDashSlot == DASH_OFF && g_chartScrollOff) ChartSetInteger(0, CHART_MOUSE_SCROLL, true);
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],
                const double &high[],const double &low[],
                const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
  { return(rates_total); }
//+------------------------------------------------------------------+
int g_tick = 0;   // 1-second timer ticks since last recalc
#define CLOSE_SECONDS 5   // recalc every second in the first N seconds of each minute (2.93)

// the first CLOSE_SECONDS of a minute, server time, when candles close
bool CloseSeconds()
  {
   MqlDateTime t;
   TimeToStruct(TimeTradeServer(), t);
   return(t.sec < CLOSE_SECONDS);
  }

void OnTimer()
  {
   // 1-second resize watchdog in dock mode so all 6 tiles stay aligned
   if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
      DrawPanel();
   // poll every second while loading in standalone (every 3 s when docked
   // to avoid startup CPU storms across 6 tiles on one chart); in dock mode
   // keep the staggered refresh cadence so the shared chart thread stays smooth
   bool closePoll = (InpDashSlot == DASH_OFF) && CloseSeconds();
   bool loadDue   = g_csLoading && (InpDashSlot == DASH_OFF || g_tick >= 2);
   if(++g_tick >= MathMax(1, InpRefreshSeconds) || loadDue || closePoll) Recalc();
  }
//+------------------------------------------------------------------+
void Recalc()
  {
   g_tick = 0;
   CalculateStrength();
   CSX_Calculate();
   ComputeScanner();
   PublishList();
   ComputeActivity();
   DrawPanel();
  }
//+------------------------------------------------------------------+
//| POTENTIAL TRADES for other indicators (SmaEngulfScanner): a       |
//| temporary global variable per pair, CSM_L_<PAIR> = +1 listed as   |
//| BUY, -1 as SELL, 0 not listed, then CSM_L_TIME = local time. Not  |
//| updated while the strengths load, so the heartbeat goes stale.    |
//| Since 3.00 also the extra currencies' pairs the broker has.       |
//+------------------------------------------------------------------+
void PublishList()
  {
   if(!InpShowScanner || g_csLoading) return;
   for(int p = 0; p < CSX_PAIR_TOTAL; p++)
     {
      if(p >= PAIR_COUNT && !CSX_PairResolved(p)) continue;
      int v = 0;
      for(int i = 0; i < g_scanN; i++)
         if(g_scan[i].pidx == p) { v = g_scan[i].dir; break; }
      string gv = CSM_LIST_GV + CSX_PairName(p);
      if(!GlobalVariableCheck(gv)) GlobalVariableTemp(gv);
      GlobalVariableSet(gv, v);
     }
   string hb = CSM_LIST_GV + "TIME";
   if(!GlobalVariableCheck(hb)) GlobalVariableTemp(hb);
   GlobalVariableSet(hb, (double)TimeLocal());
  }
//+------------------------------------------------------------------+
//| Clicking any part of a POTENTIAL TRADES row (CSM_sr<row>_*) or    |
//| the top signal card (CSM_sg_*) opens that pair's chart; page      |
//| pills are CSM_sc_s_up[_t] / CSM_sc_s_dn[_t]. The wheel scrolls    |
//| the list while the mouse is over it (3.01).                       |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix+"bg") { g_lastDrawSig = ""; DrawPanel(); return; }

   if(id == CHARTEVENT_CHART_CHANGE && InpDashSlot != DASH_OFF)
     {
      if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
         DrawPanel();
      return;
     }

   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int mx = 0, my = 0;
      DashWheelXY(lparam, g_lastMx, g_lastMy, mx, my);
      int notches = (int)(dparam / 120.0);
      if(notches == 0) notches = (dparam > 0.0) ? 1 : -1;
      if(OverList(mx, my))
        {
         ScrollList(-notches);                              // wheel up = towards the top
         return;
        }
      if(g_ccyScroll && DashHitTile(mx, my, g_ccyL, g_ccyT, g_ccyR - g_ccyL, g_ccyB - g_ccyT))
        {
         ScrollCcy(-notches);
         return;
        }
      return;
     }
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      g_lastMx = (int)lparam;
      g_lastMy = (int)dparam;
      if(InpDashSlot == DASH_OFF)
         HoverList(OverList(g_lastMx, g_lastMy));
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK) return;

   if(sparam == g_prefix+"ccy_up" || sparam == g_prefix+"ccy_up_t" ||
      sparam == g_prefix+"ccy_dn" || sparam == g_prefix+"ccy_dn_t")
     {
      int page = MathMax(1, g_ccyVis - 1);
      bool up = (sparam == g_prefix+"ccy_up" || sparam == g_prefix+"ccy_up_t");
      ScrollCcy(up ? -page : page);
      ChartRedraw();
      return;
     }

   if(sparam == g_prefix+"sc_s_up" || sparam == g_prefix+"sc_s_up_t" ||
      sparam == g_prefix+"sc_s_dn" || sparam == g_prefix+"sc_s_dn_t")
     {
      int page = MathMax(1, g_listVis - 1);
      bool up = (sparam == g_prefix+"sc_s_up" || sparam == g_prefix+"sc_s_up_t");
      ScrollList(up ? -page : page);
      ChartRedraw();
      return;
     }

   if(StringFind(sparam, g_prefix + "sg_") == 0)
     {
      if(g_topSigSym != "") OpenPairChart(g_topSigSym);
      return;
     }

   string head = g_prefix + "sr";
   if(StringFind(sparam, head) != 0) return;
   int us = StringFind(sparam, "_", StringLen(head));
   if(us <= StringLen(head)) return;

   int v = (int)StringToInteger(StringSubstr(sparam, StringLen(head), us - StringLen(head)));
   if(v >= 0 && v < g_listVis && g_slotSym[v] != "") OpenPairChart(g_slotSym[v]);
  }
//+------------------------------------------------------------------+
bool OverList(const int x, const int y)
  {
   return(g_listScroll && x >= g_listL && x < g_listR && y >= g_listT && y < g_listB);
  }
//+------------------------------------------------------------------+
//| Move the first row shown by delta rows and redraw.                |
//+------------------------------------------------------------------+
void ScrollList(const int delta)
  {
   int top = MathMax(0, MathMin(g_listTop + delta, g_scanN - g_listVis));
   if(top == g_listTop) return;
   g_listTop = top;
   g_lastDrawSig = "";
   DrawPanel();
  }
//+------------------------------------------------------------------+
void ScrollCcy(const int delta)
  {
   int top = MathMax(0, MathMin(g_ccyTop + delta, g_ccyTotal - g_ccyVis));
   if(top == g_ccyTop) return;
   g_ccyTop = top;
   g_lastDrawSig = "";
   DrawPanel();
  }
//+------------------------------------------------------------------+
//| While the mouse is over a scrolling list the wheel scrolls it, so |
//| the chart's own mouse scrolling is off; it's put back on leaving  |
//| (and when CSM is removed), only if CSM turned it off.             |
//+------------------------------------------------------------------+
void HoverList(const bool over)
  {
   if(over == g_overList) return;
   g_overList = over;
   if(over)
     {
      if(ChartGetInteger(0, CHART_MOUSE_SCROLL) != 0)
        {
         ChartSetInteger(0, CHART_MOUSE_SCROLL, false);
         g_chartScrollOff = true;
        }
     }
   else if(g_chartScrollOff)
     {
      ChartSetInteger(0, CHART_MOUSE_SCROLL, true);
      g_chartScrollOff = false;
     }
  }
//+------------------------------------------------------------------+
//| Bring an existing chart of sym/TF to the front, else open one.    |
//+------------------------------------------------------------------+
void OpenPairChart(const string sym)
  {
   ENUM_TIMEFRAMES tf = (InpOpenTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpOpenTF;

   for(long c = ChartFirst(); c >= 0; c = ChartNext(c))
      if(c != ChartID() && ChartSymbol(c) == sym && ChartPeriod(c) == tf)
        { ChartSetInteger(c, CHART_BRING_TO_TOP, true); return; }

   long c = ChartOpen(sym, tf);
   if(c == 0) { PrintFormat("CSM: could not open %s chart (error %d)", sym, GetLastError()); return; }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = OpenTemplatePath();
   if(tpl != "" && !ChartApplyTemplate(c, tpl))
      PrintFormat("CSM: could not apply template %s to %s (error %d)", tpl, sym, GetLastError());
  }
//+------------------------------------------------------------------+
//| Template for charts the OPEN button opens, relative to the        |
//| terminal's MQL5 folder (where MT5 keeps Profiles\Templates);      |
//| "" when none is set. Same rule as TrendPatternScanner.            |
//+------------------------------------------------------------------+
string OpenTemplatePath()
  {
   string name = InpOpenTemplate;
   StringTrimLeft(name);
   StringTrimRight(name);
   if(name == "")
      return("");
   int n = StringLen(name);
   if(n > 4 && StringCompare(StringSubstr(name, n - 4), ".tpl", false) == 0)
      name = StringSubstr(name, 0, n - 4);
   return("\\Profiles\\Templates\\" + name + ".tpl");
  }
//+------------------------------------------------------------------+
//| Classify a pair's move (oriented to trade direction).            |
//| Returns false if data not ready.                                 |
//+------------------------------------------------------------------+
bool PairMoveState(const int p, const int dir,
                   string &state, color &col, double &adxv, double &tStretch)
  {
   string sym = CSX_PairSym(p);
   ENUM_TIMEFRAMES tf = g_tfPrim;
   if(!SeriesReady(sym, tf)) return(false);

   if(g_adxP[p] == INVALID_HANDLE || BarsCalculated(g_adxP[p]) < InpADXSlope+1) return(false);
   double adx[]; ArraySetAsSeries(adx, true);
   if(CopyBuffer(g_adxP[p], 0, 0, InpADXSlope+1, adx) < InpADXSlope+1) return(false);

   if(g_emaP[p] == INVALID_HANDLE || BarsCalculated(g_emaP[p]) < 1) return(false);
   double ema[]; ArraySetAsSeries(ema, true);
   if(CopyBuffer(g_emaP[p], 0, 0, 1, ema) < 1) return(false);

   int atrH = CSX_PairAtr(p, false);
   if(atrH == INVALID_HANDLE || BarsCalculated(atrH) < 1) return(false);
   double atr[]; ArraySetAsSeries(atr, true);
   if(CopyBuffer(atrH, 0, 0, 1, atr) < 1 || atr[0] <= 0.0) return(false);

   double c[]; ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, 1, c) < 1) return(false);

   adxv = adx[0];
   bool trending = (adxv >= InpADXTrend);
   bool rising   = (adx[0] > adx[InpADXSlope]);
   double s = (c[0] - ema[0]) / atr[0];          // signed stretch in ATR
   tStretch = (dir >= 0) ? s : -s;               // orient to trade direction

   if(!trending)                       { state = "RANGE"; col = C'125,130,145'; return(true); }
   if(tStretch >  InpStretchMax)        { state = "EXT";  col = C'245,166,35';  return(true); }
   if(tStretch < -0.3)                  { state = "PULL"; col = C'64,196,220';  return(true); }
   if(rising && tStretch <= InpStretchEarly) { state = "EARLY"; col = C'38,208,124'; return(true); }
   state = "RUN"; col = C'130,190,140'; return(true);
  }
//+------------------------------------------------------------------+
//| Today's daily Fibonacci pivots, DailyPivots' formula: PP = (H+L+C)|
//| /3 of the previous D1 bar, R/S = PP +/- 0.382, 0.618, 1.000 x its |
//| range. "Today" is the newest D1 bar, as in DailyPivots. level =   |
//| the furthest R (dir > 0) or S (dir < 0) today's high / low has    |
//| reached, 0 = none. Returns false while D1 data loads.            |
//+------------------------------------------------------------------+
bool PairPivotHit(const int p, const int dir,
                  int &level, double &pp, double &lv[], double &extreme)
  {
   string sym = CSX_PairSym(p);
   MqlRates d[];
   ArraySetAsSeries(d, true);
   if(CopyRates(sym, PERIOD_D1, 0, 2, d) < 2) return(false);

   int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double rawPP  = (d[1].high + d[1].low + d[1].close) / 3.0;
   double range  = d[1].high - d[1].low;
   double fib[3] = {0.382, 0.618, 1.000};
   pp      = NormalizeDouble(rawPP, digits);
   extreme = (dir >= 0) ? d[0].high : d[0].low;
   level   = 0;
   for(int i = 0; i < 3; i++)
     {
      // rounded like DailyPivots' price labels, so a high that touches the shown level counts
      lv[i] = NormalizeDouble(rawPP + ((dir >= 0) ? fib[i] : -fib[i]) * range, digits);
      if((dir >= 0) ? (extreme >= lv[i]) : (extreme <= lv[i])) level = i + 1;
     }
   return(true);
  }
//+------------------------------------------------------------------+
//| Build the potential-trades list: every pair whose strong ccy is   |
//| positive, weak ccy is negative, and gap >= InpMinSpread.          |
//| Classified, sorted by gap, capped at InpScanCount (0 = all).      |
//| Since 3.00 over all the currencies, real pairs only: extra        |
//| rows appear only for pairs the broker has (never XAUGBP).         |
//+------------------------------------------------------------------+
void ComputeScanner()
  {
   g_scanN = 0;
   if(!InpShowScanner) return;

   ScanRes tmp[]; int n = 0;

   for(int sCi = 0; sCi < CCY_ALL; sCi++)
     {
      if(!g_validAll[sCi] || g_strAll[sCi] <= 0.0) continue;
      for(int wCi = 0; wCi < CCY_ALL; wCi++)
        {
         if(!g_validAll[wCi] || g_strAll[wCi] >= 0.0) continue;
         double gap = g_strAll[sCi] - g_strAll[wCi];
         if(gap < InpMinSpread) continue;

         int pIdx, dir;
         if(!CSX_FindPair(g_ccyAll[sCi], g_ccyAll[wCi], pIdx, dir)) continue;

         // still list the pair while its ADX/EMA data loads
         string state; color col; double adxv = 0.0, tstr = 0.0;
         bool ready = PairMoveState(pIdx, dir, state, col, adxv, tstr);
         if(!ready) { state = "WAIT"; col = C'82,86,102'; }

         ArrayResize(tmp, n+1);
         if(!PairPivotHit(pIdx, dir, tmp[n].pivLevel, tmp[n].pivPP, tmp[n].pivLv, tmp[n].pivExt))
            tmp[n].pivLevel = -1;
         tmp[n].pidx    = pIdx;
         tmp[n].sym     = CSX_PairSym(pIdx);
         tmp[n].dir     = dir;
         tmp[n].state   = state;
         tmp[n].col     = col;
         tmp[n].adx     = adxv;
         tmp[n].stretch = tstr;
         tmp[n].spread  = gap;
         tmp[n].ready   = ready;
         n++;
        }
     }

   for(int i = 1; i < n; i++)
     {
      ScanRes key = tmp[i]; int j = i-1;
      while(j >= 0 && tmp[j].spread < key.spread) { tmp[j+1] = tmp[j]; j--; }
      tmp[j+1] = key;
     }

   int keep = (InpScanCount > 0) ? MathMin(InpScanCount, n) : n;
   ArrayResize(g_scan, keep);
   g_scanN = keep;
   for(int i = 0; i < keep; i++) g_scan[i] = tmp[i];
  }
//+------------------------------------------------------------------+
//| One pair's activity: average high-low of the last InpActBars      |
//| closed bars / average of the last InpActBaseBars. Bars opening in |
//| the first InpActRollover minutes after server midnight are left   |
//| out: rollover spreads make their bid range about 2x the bars      |
//| either side (Fusion M15, 12 weeks, 2026-10-21). -1 = no data yet. |
//+------------------------------------------------------------------+
double PairActivity(const int p)
  {
   int recentN = MathMax(1, InpActBars);
   int baseN   = MathMax(recentN, InpActBaseBars);
   int sec     = PeriodSeconds(InpActTF);
   int perDay  = MathMax(1, 86400 / sec);
   int skipSec = MathMax(0, InpActRollover) * 60;
   int skip    = MathMin(perDay - 1, (skipSec + sec - 1) / sec);
   int need    = (int)MathCeil((double)baseN * perDay / (perDay - skip)) + perDay;

   MqlRates r[];
   ArraySetAsSeries(r, true);
   int got = CopyRates(g_sym[p], InpActTF, 1, need, r);   // closed bars, newest first

   double recent = 0.0, usual = 0.0;
   int n = 0;
   for(int i = 0; i < got && n < baseN; i++)
     {
      if((long)r[i].time % 86400 < skipSec) continue;
      double range = r[i].high - r[i].low;
      if(n < recentN) recent += range;
      usual += range;
      n++;
     }
   if(n < baseN || usual <= 0.0) return(-1.0);
   return((recent / recentN) / (usual / baseN));
  }
//+------------------------------------------------------------------+
//| MARKET line: the mean of the pairs' activity ratios, so every     |
//| pair counts the same (GBPJPY's big candles don't outweigh         |
//| EURCHF). A pair is re-measured only when it starts a new bar.     |
//| CLOSED when most pairs have had no new quote for over an hour.    |
//+------------------------------------------------------------------+
void ComputeActivity()
  {
   g_actState = ACT_LOADING;
   g_actPct   = 0.0;
   g_actPairs = 0;
   g_actAbove = 0;
   g_actFound = 0;
   if(!InpShowActivity) return;

   datetime now = TimeTradeServer();
   int      stale = 0;
   double   sum = 0.0;
   for(int p = 0; p < PAIR_COUNT; p++)
     {
      if(!g_resolved[p]) continue;
      g_actFound++;
      // last quote time: Market Watch symbols get every tick, so this is
      // current whether or not anything reads the activity series
      datetime tick = (datetime)SymbolInfoInteger(g_sym[p], SYMBOL_TIME);
      if(tick > 0 && now - tick > 3600) { stale++; continue; }

      // iTime reads the series, which keeps the terminal updating it.
      // 2.90 used SERIES_LASTBAR_DATE, which froze once nothing read the
      // series, so the line showed CLOSED an hour after loading.
      datetime last = iTime(g_sym[p], InpActTF, 0);
      if(last == 0) continue;

      if(g_actFor[p] != last || g_actRatio[p] < 0.0)
        {
         g_actRatio[p] = PairActivity(p);
         g_actFor[p]   = last;
        }
      if(g_actRatio[p] < 0.0) continue;
      sum += g_actRatio[p];
      g_actPairs++;
      if(g_actRatio[p] > 1.0) g_actAbove++;
     }

   if(g_actFound > 0 && stale * 2 > g_actFound) { g_actState = ACT_CLOSED; return; }
   if(g_actFound == 0 || g_actPairs * 2 < g_actFound) return;   // still loading

   g_actPct   = 100.0 * sum / g_actPairs;
   g_actState = (g_actPct < InpActQuiet) ? ACT_QUIET
              : (g_actPct > InpActBusy)  ? ACT_ACTIVE : ACT_NORMAL;
  }
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Panel theme (matched to SmaEngulfScanner 1.62). Surfaces are      |
//| derived from InpBgColor so any custom background keeps consistent |
//| zebra / track / pill / divider shades.                            |
//+------------------------------------------------------------------+
#define FONT_MONO   "Consolas"
#define FONT_BOLD   "Consolas Bold"
#define CLR_TEXT    C'226,229,237'
#define CLR_MUTED   C'136,142,162'
#define CLR_DIM     C'86,91,110'
#define CLR_POS     C'46,214,132'
#define CLR_NEG     C'242,88,88'
#define CLR_NEUTRAL C'150,155,168'
#define CLR_WARN    C'245,176,48'
#define CLR_PULLC   C'68,200,228'
#define CLR_PIV2    C'235,204,92'

//--- font metrics, measured each draw so the layout fits any font
//    size and any Windows display scaling
double g_cw  = 8.0;   // char advance, main font (px)
double g_cws = 6.5;   // char advance, small font (px)
int    g_lh  = 15;    // line height, main font (px)
int    g_lhs = 12;    // line height, small font (px)
int    g_fs  = 10;    // active main font size (pt)
int    g_fsS = 8;     // small font size (pt)

void MeasureFont(const int fs = 0)
  {
   g_fs  = (fs > 0) ? fs : InpFontSize;
   g_fsS = (g_fs <= 7) ? MathMax(6, g_fs - 1) : MathMax(7, g_fs - 2);
   uint w = 0, h = 0;
   TextSetFont(FONT_MONO, -g_fs * 10);
   if(TextGetSize("0000000000", w, h) && w > 0)
     { g_cw = w / 10.0; g_lh = (int)h; }
   else
     {
      double px = g_fs * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;
      g_cw = px * 0.55; g_lh = (int)MathRound(px * 1.25);
     }
   TextSetFont(FONT_MONO, -g_fsS * 10);
   if(TextGetSize("0000000000", w, h) && w > 0)
     { g_cws = w / 10.0; g_lhs = (int)h; }
   else
     { g_cws = g_cw * 0.80; g_lhs = (int)MathRound(g_lh * 0.80); }
  }
//+------------------------------------------------------------------+
int CX(const double chars)  { return((int)MathRound(chars * g_cw)); }
int CXS(const double chars) { return((int)MathRound(chars * g_cws)); }
//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   if(t < 0.0) t = 0.0; if(t > 1.0) t = 1.0;
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound(( ia      &0xFF) + ((( ib      &0xFF) - ( ia      &0xFF)) * t));
   int g  = (int)MathRound(((ia>>8 ) &0xFF) + ((((ib>>8 ) &0xFF) - ((ia>>8 ) &0xFF)) * t));
   int bl = (int)MathRound(((ia>>16) &0xFF) + ((((ib>>16) &0xFF) - ((ia>>16) &0xFF)) * t));
   return((color)(r | (g<<8) | (bl<<16)));
  }
//+------------------------------------------------------------------+
//| Diverging ramp: neutral grey at 0 -> green (+) / red (-).         |
//| The ease curve keeps mid-ranked currencies readable, not muddy.   |
//+------------------------------------------------------------------+
color StrengthColor(const double v, const double maxAbs)
  {
   double norm = (maxAbs > 0.0) ? v/maxAbs : 0.0;
   if(norm > 1.0) norm = 1.0; if(norm < -1.0) norm = -1.0;
   double t = MathPow(MathAbs(norm), 0.7);
   return(Mix(CLR_NEUTRAL, (norm >= 0.0) ? CLR_POS : CLR_NEG, t));
  }
//+------------------------------------------------------------------+
//| Track objects drawn this pass so unused ones are swept cleanly    |
//| without flickering existing objects on every timer tick.          |
//+------------------------------------------------------------------+
void EnsureObj(const string name, const ENUM_OBJECT type)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, type, 0, 0, 0);
   int n = ArraySize(g_used);
   ArrayResize(g_used, n + 1);
   g_used[n] = name;
  }
//+------------------------------------------------------------------+
bool IsUsed(const string name)
  {
   for(int i = ArraySize(g_used) - 1; i >= 0; i--)
      if(g_used[i] == name) return(true);
   return(false);
  }
//+------------------------------------------------------------------+
void SweepUnused()
  {
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, g_prefix) == 0 && !IsUsed(name))
         ObjectDelete(0, name);
     }
  }
//+------------------------------------------------------------------+
void DelSlotChildren(const string slotPrefix, const string keepName)
  {
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, slotPrefix) == 0 && name != keepName)
         ObjectDelete(0, name);
     }
  }
//+------------------------------------------------------------------+
void MakeLabel(const string name,const int x,const int y,
               const string text,const color clr,const int fontSize,
               const string font = FONT_MONO,
               const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER,
               const string tip = "",const int zorder = 3)
  {
   bool isNew = (ObjectFind(0, name) < 0);
   EnsureObj(name, OBJ_LABEL);
   if(isNew)
     {
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ANCHOR)    != anchor)   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)        ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)        ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_COLOR)     != clr)      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_FONTSIZE)  != fontSize) ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ZORDER)    != zorder)   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
   if(isNew || ObjectGetString(0, name, OBJPROP_FONT)       != font)     ObjectSetString(0, name, OBJPROP_FONT, font);
   if(isNew || ObjectGetString(0, name, OBJPROP_TEXT)       != text)     ObjectSetString(0, name, OBJPROP_TEXT, text);
   string tipVal = (tip == "") ? "\n" : tip;
   if(isNew || ObjectGetString(0, name, OBJPROP_TOOLTIP)    != tipVal)   ObjectSetString(0, name, OBJPROP_TOOLTIP, tipVal);
  }
//+------------------------------------------------------------------+
void MakeRect(const string name,const int x,const int y,
              const int w,const int h,const color bg,
              const color border = clrNONE,const int zorder = 1,
              const string tip = "")
  {
   bool isNew = (ObjectFind(0, name) < 0);
   EnsureObj(name, OBJ_RECTANGLE_LABEL);
   int rw = MathMax(1, w), rh = MathMax(1, h);
   color bd = (border == clrNONE) ? bg : border;
   string tipVal = (tip == "") ? "\n" : tip;
   if(isNew)
     {
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XSIZE)     != rw)     ObjectSetInteger(0, name, OBJPROP_XSIZE, rw);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YSIZE)     != rh)     ObjectSetInteger(0, name, OBJPROP_YSIZE, rh);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_BGCOLOR)   != bg)     ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_COLOR)     != bd)     ObjectSetInteger(0, name, OBJPROP_COLOR, bd);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ZORDER)    != zorder) ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
   if(isNew || ObjectGetString(0, name, OBJPROP_TOOLTIP)    != tipVal) ObjectSetString(0, name, OBJPROP_TOOLTIP, tipVal);
  }
//+------------------------------------------------------------------+
//| Tinted pill badge (SES 1.62 style): bordered rect + centered     |
//| label. Recreates the label if the rect is newly created so the   |
//| label always paints on top.                                       |
//+------------------------------------------------------------------+
void MakePill(const string bgName,const string lblName,
              const int x,const int y,const int w,const int h,
              const color bg,const color border,
              const string text,const color textClr,
              const string tip = "",const string font = FONT_BOLD,
              const int fontSize = 0,const int zBase = 2)
  {
   bool created = (ObjectFind(0, bgName) < 0);
   MakeRect(bgName, x, y, MathMax(4, w), MathMax(4, h), bg, border, zBase, tip);
   if(created && ObjectFind(0, lblName) >= 0)
      ObjectDelete(0, lblName);
   int    fs = (fontSize > 0) ? fontSize : g_fsS;
   double cw = (fs == g_fsS) ? g_cws : g_cw;
   int    lh = (fs == g_fsS) ? g_lhs : g_lh;
   int    tw = (int)MathRound(StringLen(text) * cw);
   int    tx = x + MathMax(2, (w - tw) / 2);
   int    ty = y + MathMax(0, (h - lh) / 2);
   MakeLabel(lblName, tx, ty, text, textClr, fs, font, ANCHOR_LEFT_UPPER, tip, zBase + 1);
  }
//+------------------------------------------------------------------+
int SmallPillW(const string text, const double padChars = 1.6)
  {
   return(CXS(StringLen(text) + padChars));
  }
//+------------------------------------------------------------------+
string OpenTFName()
  {
   ENUM_TIMEFRAMES tf = (InpOpenTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpOpenTF;
   return(StringSubstr(EnumToString(tf), 7));
  }
//+------------------------------------------------------------------+
//| Two-column layout (in characters of the main font):               |
//|   left  (strength, 27 wide): rank@0..2.4 ccy@3.0 score right@12.6|
//|                              diverging bar graph 13.5..27.0,     |
//|                              clickable top signal card,          |
//|                              MARKET activity card w/ mini gauge  |
//|   right (trades, 37 wide)  : marker@0 pair@0.9 BUY/SELL pill@7.8 |
//|                              PIVOT pill@13.6 ADX right@21.6      |
//|                              STR right@26.6 GAP right@31.6       |
//|                              OPEN pill 32.4..37.0                |
//|   Both columns share the shaded header card and row grid.         |
//+------------------------------------------------------------------+
#define LEFT_CHARS   27.0
#define RIGHT_CHARS  37.0
#define COL_GAP       1.5   // chars each side of the column divider

void DrawPanel()
  {
   int order[]; int validCount;
   int shownN = RankOrderAll(order, validCount);
   g_ccyTotal = shownN;

   double maxAbs = (InpZScoreScale && InpMinRawSd > 0.0) ? 1.5 : 0.0;
   for(int i = 0; i < CCY_ALL; i++)
      if(g_validAll[i]) maxAbs = MathMax(maxAbs, MathAbs(g_strAll[i]));

   bool docked = (InpDashSlot != DASH_OFF);
   int  dtx = 0, dty = 0, dtw = 0, dth = 0;
   int  chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int  chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(docked)
     {
      if(!DashEffectiveSize(InpDashSlot, g_lastCW, g_lastCH, chartW, chartH))
         return;
      if(!DashTileRect(InpDashSlot, chartW, chartH, dtx, dty, dtw, dth))
         return;
     }

   // Skip redundant redraws when nothing visible changed (stops shared-chart flicker)
   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%.0f",
                             chartW, chartH, validCount, shownN, g_ccyTop, g_listTop, g_scanN,
                             g_readyPairs, g_xReadyPairs, g_actPairs, g_actFound, (int)g_actState, g_actPct);
   for(int i = 0; i < shownN; i++)
     {
      int ci = order[i];
      sig += StringFormat("|%d:%d:%.2f", ci, g_validAll[ci] ? 1 : 0, g_validAll[ci] ? g_strAll[ci] : 0.0);
     }
   if(g_scanN > 0)
      sig += StringFormat("|top:%d:%d:%d:%.2f", g_scan[0].pidx, g_scan[0].dir, g_scan[0].pivLevel, g_scan[0].spread);
   int scanStart = MathMax(0, MathMin(g_listTop, MathMax(0, g_scanN - 1)));
   int scanEnd   = MathMin(g_scanN, scanStart + 24);
   for(int i = scanStart; i < scanEnd; i++)
      sig += StringFormat("|%d:%d:%d:%.0f:%.1f:%.2f",
                          g_scan[i].pidx, g_scan[i].dir, g_scan[i].pivLevel,
                          g_scan[i].adx, g_scan[i].stretch, g_scan[i].spread);
   if(sig == g_lastDrawSig && ObjectFind(0, g_prefix+"bg") >= 0)
      return;
   g_lastDrawSig = sig;

   if(docked)
     {
      g_lastCW = chartW;
      g_lastCH = chartH;
      double needCols = InpShowScanner ? 54.0 : 22.0;
      int fitFs = DashFitFont(MathMin(InpFontSize, 9), dtw - 12, needCols, FONT_MONO, 6);
      MeasureFont(fitFs);
     }
   else
      MeasureFont(InpFontSize);
   ArrayResize(g_used, 0);

   //--- surfaces (SES 1.62 dark slate language) ---------------------
   color cBg      = InpBgColor;
   color cHead    = Mix(cBg, clrWhite, 0.06);
   color cZebra   = Mix(cBg, clrWhite, 0.03);
   color cTrack   = Mix(cBg, clrWhite, 0.055);
   color cTrackBd = Mix(cBg, clrWhite, 0.12);
   color cTick    = Mix(cBg, clrWhite, 0.10);
   color cAxis    = Mix(cBg, clrWhite, 0.28);
   color cDiv     = Mix(cBg, clrWhite, 0.14);
   color cBorder  = Mix(cBg, clrWhite, 0.18);

   //--- geometry ----------------------------------------------------
   bool tight = (docked && dth < 285);
   int pad   = docked ? 6 : MathMax(8, CX(1.2));
   int vpad  = docked ? (tight ? 3 : 4) : MathMax(6, g_lh / 2);
   int gap   = docked ? (tight ? 2 : 4) : MathMax(6, (g_lh * 2) / 3);
   int rowH  = docked ? (g_lh + (tight ? 1 : 3)) : (g_lh + MathMax(6, (g_lh * 2) / 5));
   int pillH = g_lhs + (docked ? (tight ? 3 : 4) : 6);
   int x0    = docked ? dtx : InpPanelX;
   int y0    = docked ? dty : InpPanelY;

   int cxL, WL, rightL, divX, cxR, WR, rightR, pw;
   if(docked)
     {
      pw = dtw;
      int innerW = dtw - 2 * pad;
      if(InpShowScanner)
        {
         int colGapPx = MathMax(4, CX(0.7));
         WL     = (int)MathRound((innerW - 2 * colGapPx) * (22.0 / 52.5));
         WR     = innerW - 2 * colGapPx - WL;
         cxL    = x0 + pad;
         rightL = cxL + WL;
         divX   = rightL + colGapPx;
         cxR    = divX + colGapPx;
         rightR = cxR + WR;
        }
      else
        {
         cxL    = x0 + pad;
         WL     = innerW;
         rightL = cxL + WL;
         divX   = rightL;
         cxR    = rightL;
         WR     = 0;
         rightR = rightL;
        }
     }
   else
     {
      cxL    = x0 + pad;                    // left column
      WL     = CX(LEFT_CHARS);
      rightL = cxL + WL;
      divX   = rightL + CX(COL_GAP);        // column divider
      cxR    = divX + CX(COL_GAP);          // right column
      WR     = CX(RIGHT_CHARS);
      rightR = cxR + WR;
      pw     = (InpShowScanner ? rightR : rightL) + pad - x0;
     }

   // objects paint in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, g_prefix+"bg") < 0) ObjectsDeleteAll(0, g_prefix);
   MakeRect(g_prefix+"bg", x0, y0, pw, docked ? dth : 10, cBg, cBorder, 0);   // height set at end

   //--- header card (SES 1.62 style: shaded band + left accent) -----
   string tfName = StringSubstr(EnumToString(g_tfPrim), 7);
   string tfMode = CS_TFLabel() + (g_chartTF ? " chart" : "");
   string norm   = InpVolNormalize ? " \x00B7 volN" : "";
   int titleY = y0 + vpad;
   int subY   = tight ? titleY : (titleY + g_lh + 4);
   int hdrH   = tight ? (MathMax(g_lh, pillH) + 2 * vpad) : (subY + pillH + vpad - y0);

   MakeRect(g_prefix+"hd_strip", x0+1, y0+1, pw-2, hdrH-1, cHead, cHead, 0);
   MakeRect(g_prefix+"hd_acc",   x0+1, y0+1, 3,    hdrH-1, InpAccentColor, InpAccentColor, 1);
   MakeRect(g_prefix+"hd_div",   x0+1, y0+hdrH, pw-2, 1,   cDiv, cDiv, 1);

   MakeLabel(g_prefix+"hd_title", cxL, titleY, tight ? "STRENGTH" : "CURRENCY STRENGTH",
             InpHeaderColor, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, "", 2);

   int  readyN   = g_readyPairs + g_xReadyPairs;
   int  foundN   = g_resolvedPairs + g_xResolvedPairs;
   bool allReady = (foundN > 0 && readyN == foundN);
   string cntTxt = StringFormat("%d/%d", readyN, foundN);
   string cntTip = g_xOn ? StringFormat("Pairs with data / pairs found on this broker: %d/%d of the 28, "
                                        "%d/%d with SGD, gold, silver or MXN", g_readyPairs, g_resolvedPairs,
                                        g_xReadyPairs, g_xResolvedPairs)
                         : "Pairs with data / pairs found on this broker";
   int   cntW    = SmallPillW(cntTxt, 1.4);
   color cntBase = allReady ? CLR_POS : CLR_WARN;

   if(tight)
     {
      int py = y0 + (hdrH - pillH) / 2;
      MakePill(g_prefix+"hd_cnt_bg", g_prefix+"hd_cnt_t", rightL - cntW, py, cntW, pillH,
               Mix(cHead, cntBase, 0.15), Mix(cHead, cntBase, 0.44),
               cntTxt, allReady ? Mix(CLR_POS, clrWhite, 0.18) : CLR_WARN, cntTip, FONT_BOLD, g_fsS, 2);
      string tfShort = CS_TFLabel();
      int tfW = SmallPillW(tfShort, 1.2);
      int tfX = cxL + CX(9.2);
      if(tfX + tfW + 4 < rightL - cntW)
         MakePill(g_prefix+"hd_tf_bg", g_prefix+"hd_tf_t", tfX, py, tfW, pillH,
                  Mix(cHead, InpAccentColor, 0.14), Mix(cHead, InpAccentColor, 0.42),
                  tfShort, CLR_TEXT, tfMode + norm, FONT_MONO, g_fsS, 2);
     }
   else
     {
      MakeLabel(g_prefix+"hd_ver", rightL, titleY + MathMax(0, (g_lh - g_lhs) / 2),
                "v" + CSM_VERSION, CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                "CurrencyStrengthMatrix v" + CSM_VERSION, 2);

      string tfPillTxt = StringFormat("%s \x00B7 LR%d%s", tfMode, InpROCPeriod, norm);
      string tfPillTip = StringFormat("%s %s, %d-bar log-return%s",
                                      g_chartTF ? "Chart timeframe" : "Timeframes", CS_TFLabel(), InpROCPeriod,
                                      InpVolNormalize ? ", ATR-normalized" : "");
      int tfPillW = MathMin(WL - SmallPillW("41/41", 1.8) - 6, SmallPillW(tfPillTxt, 1.6));
      MakePill(g_prefix+"hd_tf_bg", g_prefix+"hd_tf_t", cxL, subY, tfPillW, pillH,
               Mix(cHead, InpAccentColor, 0.14), Mix(cHead, InpAccentColor, 0.42),
               tfPillTxt, CLR_TEXT, tfPillTip, FONT_MONO, g_fsS, 2);

      MakePill(g_prefix+"hd_cnt_bg", g_prefix+"hd_cnt_t", rightL - cntW, subY, cntW, pillH,
               Mix(cHead, cntBase, 0.15), Mix(cHead, cntBase, 0.44),
               cntTxt, allReady ? Mix(CLR_POS, clrWhite, 0.18) : CLR_WARN, cntTip, FONT_BOLD, g_fsS, 2);
     }

   if(InpShowScanner)
     {
      MakeLabel(g_prefix+"sc_title", cxR, titleY, "POTENTIAL TRADES", InpHeaderColor,
                g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER,
                StringFormat("Every pair where the strong currency is > 0, the weak currency is < 0 "
                             "and the gap is >= %.2f. Sorted by gap.", InpMinSpread), 2);

      // directional summary pills on row 1 right
      int nBuy = 0, nSell = 0;
      for(int i = 0; i < g_scanN; i++)
        {
         if(g_scan[i].dir >= 0) nBuy++;
         else                   nSell++;
        }
      int sumY = tight ? (y0 + (hdrH - pillH) / 2) : (titleY + MathMax(0, (g_lh - pillH) / 2));
      if(g_scanN == 0)
        {
         string zTxt = "0 pairs";
         int    zW   = SmallPillW(zTxt, 1.4);
         MakePill(g_prefix+"sc_z_bg", g_prefix+"sc_z_t", rightR - zW, sumY, zW, pillH,
                  Mix(cHead, clrWhite, 0.04), cBorder, zTxt, CLR_DIM,
                  StringFormat("No pairs currently have gap >= %.2f", InpMinSpread), FONT_MONO, g_fsS, 2);
        }
      else
        {
         int rx = rightR;
         if(nSell > 0)
           {
            string sTxt = StringFormat(tight ? "%dS" : "%d SELL", nSell);
            int    sW   = SmallPillW(sTxt, 1.4);
            rx -= sW;
            MakePill(g_prefix+"sc_ns_bg", g_prefix+"sc_ns_t", rx, sumY, sW, pillH,
                     Mix(cHead, CLR_NEG, 0.18), Mix(cHead, CLR_NEG, 0.48),
                     sTxt, CLR_NEG, StringFormat("%d bearish setups listed", nSell), FONT_BOLD, g_fsS, 2);
            rx -= 4;
           }
         if(nBuy > 0)
           {
            string bTxt = StringFormat(tight ? "%dB" : "%d BUY", nBuy);
            int    bW   = SmallPillW(bTxt, 1.4);
            rx -= bW;
            MakePill(g_prefix+"sc_nb_bg", g_prefix+"sc_nb_t", rx, sumY, bW, pillH,
                     Mix(cHead, CLR_POS, 0.18), Mix(cHead, CLR_POS, 0.48),
                     bTxt, CLR_POS, StringFormat("%d bullish setups listed", nBuy), FONT_BOLD, g_fsS, 2);
           }
        }

      if(!tight)
        {
         string scPillTxt = StringFormat("gap>=%.2f \x00B7 %s", InpMinSpread, tfName);
         string scPillTip = StringFormat("%d pairs listed; ADX and STR measured on %s, PIVOT on today's daily pivots; min gap %.2f",
                                         g_scanN, tfName, InpMinSpread);
         int scPillW = SmallPillW(scPillTxt, 1.6);
         MakePill(g_prefix+"sc_tf_bg", g_prefix+"sc_tf_t", cxR, subY, scPillW, pillH,
                  Mix(cHead, clrWhite, 0.05), cBorder, scPillTxt, CLR_MUTED, scPillTip, FONT_MONO, g_fsS, 2);

         string hintTxt = "click row \x203A " + OpenTFName();
         if(!docked || cxR + scPillW + 8 + CXS(StringLen(hintTxt)) <= rightR)
            MakeLabel(g_prefix+"sc_hint", rightR, subY + MathMax(0, (pillH - g_lhs) / 2),
                      hintTxt, CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                      "Click anywhere on a row to bring up or open its " + OpenTFName() + " chart", 2);
        }
     }

   int y = y0 + hdrH + 1 + gap;

   //--- loading -----------------------------------------------------
   if(validCount == 0)
     {
      MakeLabel(g_prefix+"load", cxL, y,
                StringFormat("loading data\x2026 %d/%d pairs", g_readyPairs, g_resolvedPairs),
                CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, "", 2);
      g_listScroll = false;
      g_ccyScroll  = false;
      g_listVis    = 0;
      g_ccyVis     = 0;
      g_topSigSym  = "";
      ObjectSetInteger(0, g_prefix+"bg", OBJPROP_YSIZE, docked ? dth : (y + g_lh + pad - y0));
      SweepUnused();
      ChartRedraw();
      return;
     }

   // column divider (height set at end)
   if(InpShowScanner) MakeRect(g_prefix+"div", divX, y0 + hdrH + 1, 1, 10, cDiv, cDiv, 1);

   //--- column headers (small bold, aligned to the main-font grid) --
   double colRankR  = docked ? 1.8 : 2.0;
   double colCcyL   = docked ? 2.4 : 3.0;
   double colScoreR = docked ? 10.6 : 12.6;
   double colTrackL = docked ? 11.2 : 13.5;

   int trackX = cxL + CX(colTrackL);
   int trackW = MathMax(24, rightL - trackX);
   int midX   = trackX + trackW / 2;

   MakeLabel(g_prefix+"lh_c", cxL+CX(colCcyL),   y, "CCY",    CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "", 2);
   MakeLabel(g_prefix+"lh_v", cxL+CX(colScoreR), y, "SCORE",  CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER,
             (InpZScoreScale && InpMinRawSd > 0.0)
             ? StringFormat("Strength z-score (> 0 strong, < 0 weak); dampened toward 0 when cross-currency SD < %.2f", InpMinRawSd)
             : "Strength z-score: > 0 strong, < 0 weak", 2);
   MakeLabel(g_prefix+"lh_w", trackX,       y, docked ? "W" : "WEAK",   Mix(CLR_MUTED, CLR_NEG, 0.42), g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "", 2);
   MakeLabel(g_prefix+"lh_0", midX - (int)MathRound(g_cws / 2.0), y, "0", CLR_DIM, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "Neutral zero line", 2);
   MakeLabel(g_prefix+"lh_s", rightL,       y, docked ? "S" : "STRONG", Mix(CLR_MUTED, CLR_POS, 0.42), g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER, "", 2);

   // Right column X positions
   int rPairX  = cxR + CX(docked ? 0.7 : 0.9);
   int rBiasX  = cxR + CX(docked ? 7.3 : 7.8);
   int rBiasW  = CX(docked ? 4.3 : 4.8);
   int rPivX   = cxR + CX(docked ? 12.1 : 13.6);
   int rPivW   = CX(docked ? 3.2 : 3.4);
   int rGapR   = docked ? (rightR - 2) : (cxR + CX(31.6));
   int rStrR   = docked ? (rGapR - CX(5.0)) : (cxR + CX(26.6));
   int rAdxR   = docked ? (rStrR - CX(4.6)) : (cxR + CX(21.6));

   if(InpShowScanner)
     {
      MakeLabel(g_prefix+"sc_h1", rPairX, y, "PAIR",  CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "Click any row to open its chart", 2);
      MakeLabel(g_prefix+"sc_h2", rBiasX, y, "BIAS",  CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "Trade direction (strong currency vs weak currency)", 2);
      MakeLabel(g_prefix+"sc_h3", rPivX,  y, "PIVOT", CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, PivotLegend(), 2);
      MakeLabel(g_prefix+"sc_h4", rAdxR,  y, "ADX",   CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER,
                StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, tfName, InpADXTrend), 2);
      MakeLabel(g_prefix+"sc_h5", rStrR,  y, "STR",   CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER,
                StringFormat("Distance from EMA%d in ATRs, in the trade direction", InpExtEMA), 2);
      MakeLabel(g_prefix+"sc_h6", rGapR,  y, "GAP",   CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER,
                "Strength gap: strong currency minus weak currency", 2);
      if(!docked)
         MakeLabel(g_prefix+"sc_h7", rightR, y, "CHART", CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER,
                   "Open or focus the " + OpenTFName() + " chart", 2);
     }
   int colDivY = y + g_lhs + (docked ? 2 : 3);
   MakeRect(g_prefix+"col_div", x0+1, colDivY, pw-2, 1, cDiv, cDiv, 1);
   int rowsTop = colDivY + (docked ? 2 : 3);

   //--- left: strength & weakness diverging bar graph ---------------
   int barH    = MathMax(6, (g_lh * 13) / 20);
   int barHalf = MathMax(2, trackW / 2 - 2);
   int qOff    = MathMax(2, barHalf / 2);
   int zebraLW = (InpShowScanner ? divX : x0 + pw - 1) - (x0 + 1);

   int ccyVis = shownN;
   int ccyTop = 0;
   bool ccyScroll = false;
   int cardH = rowH + (docked ? 2 : 4);
   int mkH   = rowH + 2;
   int leftFootH = 0;
   if(docked)
     {
      leftFootH = tight ? (rowH + 5)
                        : ((validCount >= 2 ? cardH + 4 : 0) + (InpShowActivity ? mkH + 4 : 0) + 4);
      int availL = (y0 + dth - pad) - rowsTop - leftFootH;
      int fitL   = MathMax(3, availL / rowH);
      ccyScroll  = (shownN > fitL);
      if(ccyScroll)
         ccyVis = MathMax(3, (availL - (rowH + 2)) / rowH);
      else
         ccyVis = shownN;
      ccyTop = ccyScroll ? MathMax(0, MathMin(g_ccyTop, shownN - ccyVis)) : 0;
      g_ccyTop    = ccyTop;
      g_ccyVis    = ccyVis;
      g_ccyScroll = ccyScroll;
      g_ccyL      = x0;
      g_ccyT      = rowsTop;
      g_ccyR      = InpShowScanner ? divX : (x0 + pw);
      g_ccyB      = y0 + dth;
     }
   else
     {
      g_ccyScroll = false;
      g_ccyVis    = shownN;
      g_ccyTop    = 0;
     }

   for(int v = 0; v < ccyVis; v++)
     {
      int rank = ccyTop + v;
      int ci = order[rank];
      int ry = rowsTop + v * rowH;
      int ty = ry + (rowH - g_lh) / 2;
      int by = ry + (rowH - barH) / 2;
      string p   = g_prefix + "r" + (string)v + "_";
      string how = (ci >= CCY_COUNT) ? "\n" + CSX_Tip(ci - CCY_COUNT) : "";

      bool  valid = g_validAll[ci];
      bool  top1  = (valid && validCount >= 2 && rank == 0);
      bool  bot1  = (valid && validCount >= 2 && rank == validCount - 1);
      bool  edge  = (top1 || bot1);
      color rowBg = top1 ? Mix(cBg, CLR_POS, 0.08)
                  : bot1 ? Mix(cBg, CLR_NEG, 0.08)
                  : (v % 2 == 1 ? cZebra : cBg);

      bool newRowBg = (ObjectFind(0, p+"z") < 0);
      MakeRect(p+"z", x0+1, ry, zebraLW, rowH, rowBg, rowBg, 0);
      if(newRowBg) DelSlotChildren(p, p+"z");

      if(edge)
         MakeRect(p+"e", x0+1, ry+2, 3, rowH-4, top1 ? CLR_POS : CLR_NEG, top1 ? CLR_POS : CLR_NEG, 1);

      // recessed bar track + subtle +/-50% ticks + continuous zero axis
      bool newTrk = (ObjectFind(0, p+"t") < 0);
      MakeRect(p+"t", trackX, by, trackW, barH, cTrack, cTrackBd, 1);
      if(newTrk)
        {
         ObjectDelete(0, p+"q1"); ObjectDelete(0, p+"q2");
         ObjectDelete(0, p+"b");  ObjectDelete(0, p+"bh");
         ObjectDelete(0, p+"cap"); ObjectDelete(0, p+"z0");
        }
      MakeRect(p+"q1", midX - qOff, by + 2, 1, MathMax(2, barH - 4), cTick, cTick, 1);
      MakeRect(p+"q2", midX + qOff, by + 2, 1, MathMax(2, barH - 4), cTick, cTick, 1);

      if(!valid)
        {
         MakeRect(p+"z0", midX, ry, 1, rowH, cAxis, cAxis, 2);
         MakeLabel(p+"n", cxL+CX(colRankR),  ty, "-",          CLR_DIM, g_fs, FONT_MONO, ANCHOR_RIGHT_UPPER, "", 3);
         MakeLabel(p+"c", cxL+CX(colCcyL),   ty, g_ccyAll[ci], CLR_DIM, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, "", 3);
         MakeLabel(p+"v", cxL+CX(colScoreR), ty, "--",         CLR_DIM, g_fs, FONT_MONO, ANCHOR_RIGHT_UPPER,
                   g_ccyAll[ci] + ": no data yet" + how, 3);
         continue;
        }

      double valS = g_strAll[ci];
      color  clr  = StrengthColor(valS, maxAbs);
      string tip  = StringFormat("%s  rank %d/%d  strength %+.2f (z-score)",
                                 g_ccyAll[ci], rank+1, validCount, valS) + how;

      // rank badge (pill on #1 strongest and #N weakest, clean number on others)
      if(edge && !tight)
        {
         int rbh = MathMax(g_lhs + 4, rowH - 6);
         MakePill(p+"nb", p+"nt", cxL, ry + (rowH - rbh) / 2, CX(2.2), rbh,
                  Mix(cBg, clr, 0.22), Mix(cBg, clr, 0.52),
                  (string)(rank + 1), clr, tip, FONT_BOLD, g_fsS, 2);
        }
      else
         MakeLabel(p+"n", cxL+CX(colRankR), ty, (string)(rank+1), edge ? clr : CLR_MUTED, g_fs,
                   edge ? FONT_BOLD : FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);

      color ccyCol = edge ? clr : (ci < CCY_COUNT ? CLR_TEXT : Mix(CLR_TEXT, CLR_MUTED, 0.25));
      MakeLabel(p+"c", cxL+CX(colCcyL),   ty, g_ccyAll[ci], ccyCol, g_fs,
                edge ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip, 3);
      MakeLabel(p+"v", cxL+CX(colScoreR), ty, StringFormat("%+.2f", valS), clr, g_fs,
                (edge || MathAbs(valS) >= 1.0) ? FONT_BOLD : FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);

      // diverging bar with subtle top sheen and luminous leading-edge cap
      int len = (maxAbs > 0.0) ? (int)MathRound(barHalf * MathAbs(valS) / maxAbs) : 0;
      if(len < 2 && MathAbs(valS) > 0.0001) len = 2;
      if(len > barHalf) len = barHalf;
      if(len > 0)
        {
         int   bx      = (valS >= 0.0) ? (midX + 1) : (midX - len);
         int   innerH  = MathMax(2, barH - 2);
         int   capW    = MathMin(2, len);
         int   capX    = (valS >= 0.0) ? (bx + len - capW) : bx;
         color barBody = Mix(cBg, clr, 0.82);
         color barTop  = Mix(clr, clrWhite, 0.22);
         color barTip  = Mix(clr, clrWhite, 0.48);

         bool newBar = (ObjectFind(0, p+"b") < 0);
         MakeRect(p+"b", bx, by + 1, len, innerH, barBody, barBody, 2, tip);
         if(newBar) { ObjectDelete(0, p+"bh"); ObjectDelete(0, p+"cap"); }
         if(innerH >= 4)
            MakeRect(p+"bh", bx, by + 1, len, 1, barTop, barTop, 2, tip);
         MakeRect(p+"cap", capX, by + 1, capW, innerH, barTip, barTip, 2, tip);
        }
      MakeRect(p+"z0", midX, ry, 1, rowH, cAxis, cAxis, 2);
     }

   int yL = rowsTop + ccyVis * rowH;
   if(ccyScroll)
     {
      int fy = yL + 1;
      bool atTop = (ccyTop == 0);
      bool atEnd = (ccyTop + ccyVis >= shownN);
      MakeRect(g_prefix+"ccy_div", cxL, yL, WL, 1, cDiv, cDiv, 1);
      MakeLabel(g_prefix+"ccy_pos", cxL, fy + (rowH - g_lhs) / 2,
                StringFormat("%d-%d/%d \x00B7 wheel", ccyTop + 1, ccyTop + ccyVis, shownN),
                CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, "Scroll currencies with mouse wheel", 2);
      int pgH = MathMax(g_lhs + 2, rowH - 4);
      int pgY = fy + (rowH - pgH) / 2;
      int pgW = CX(2.8);
      int dnX = rightL - pgW;
      int upX = dnX - 3 - pgW;
      MakePill(g_prefix+"ccy_up", g_prefix+"ccy_up_t", upX, pgY, pgW, pgH,
               atTop ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
               atTop ? cDiv : Mix(cBg, InpAccentColor, 0.44),
               "\x25B2", atTop ? CLR_DIM : CLR_TEXT, "Previous currencies", FONT_BOLD, g_fsS, 2);
      MakePill(g_prefix+"ccy_dn", g_prefix+"ccy_dn_t", dnX, pgY, pgW, pgH,
               atEnd ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
               atEnd ? cDiv : Mix(cBg, InpAccentColor, 0.44),
               "\x25BC", atEnd ? CLR_DIM : CLR_TEXT, "More currencies", FONT_BOLD, g_fsS, 2);
      yL += rowH + 2;
     }

   if(docked && tight)
     {
      // compact combined TOP + MARKET footer bar anchored at bottom of left column
      yL = y0 + dth - pad - rowH - 2;
      MakeRect(g_prefix+"l_div", cxL, yL - 2, WL, 1, cDiv, cDiv, 1);
      g_topSigSym = "";
      if(validCount >= 2)
        {
         int strongest = order[0];
         int weakest   = order[validCount-1];
         double spread = g_strAll[strongest] - g_strAll[weakest];
         string action, pair, sigSym;
         SuggestTrade(g_ccyAll[strongest], g_ccyAll[weakest], action, pair, sigSym);
         g_topSigSym = sigSym;
         color dirCol = (action == "BUY") ? CLR_POS : (action == "SELL") ? CLR_NEG : CLR_MUTED;
         string tip   = StringFormat("Top: %s %s (gap %.2f). Click to open %s chart.", action, pair, spread, OpenTFName());
         bool newSg = (ObjectFind(0, g_prefix+"sg_bg") < 0);
         MakeRect(g_prefix+"sg_bg", cxL, yL, WL, rowH + 2, Mix(cBg, dirCol, 0.10), Mix(cBg, dirCol, 0.36), 1, tip);
         if(newSg)
           {
            DelSlotChildren(g_prefix+"sg_", g_prefix+"sg_bg");
            ObjectDelete(0, g_prefix+"mk_val");
           }
         MakeRect(g_prefix+"sg_bar", cxL, yL, 3, rowH + 2, dirCol, dirCol, 2, tip);
         int ty = yL + (rowH + 2 - g_lhs) / 2;
         MakeLabel(g_prefix+"sg_pair", cxL + 6, ty, StringFormat("%s %s %.1f", (action == "BUY" ? "B" : (action == "SELL" ? "S" : "L")), pair, spread),
                   clrWhite, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, tip, 3);
         if(InpShowActivity)
           {
            string mTxt = (g_actState == ACT_CLOSED) ? "CLOSED"
                          : (g_actState == ACT_LOADING) ? "MKT --"
                          : StringFormat("%s %.0f%%", (g_actState == ACT_QUIET ? "QUIET" : (g_actState == ACT_ACTIVE ? "ACTV" : "NORM")), g_actPct);
            color mCol  = (g_actState == ACT_ACTIVE) ? CLR_WARN : (g_actState == ACT_NORMAL ? CLR_POS : CLR_MUTED);
            MakeLabel(g_prefix+"mk_val", rightL - 4, ty, mTxt, mCol, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER, tip, 3);
           }
        }
      yL += rowH + 2;
     }
   else
     {
      yL += MathMax(4, gap / 2);
      MakeRect(g_prefix+"l_div", cxL, yL, WL, 1, cDiv, cDiv, 1);
      yL += MathMax(5, gap / 2) + 1;

      //--- left: clickable top signal card (strongest vs weakest) ------
      g_topSigSym = "";
      if(validCount >= 2)
        {
         int    strongest = order[0];
         int    weakest   = order[validCount-1];
         double spread    = g_strAll[strongest] - g_strAll[weakest];
         string action, pair, sigSym;
         SuggestTrade(g_ccyAll[strongest], g_ccyAll[weakest], action, pair, sigSym);
         g_topSigSym = sigSym;

         color  dirCol = (action == "BUY") ? CLR_POS : (action == "SELL") ? CLR_NEG : CLR_MUTED;
         string tip    = StringFormat("Strongest %s (%+.2f) vs weakest %s (%+.2f) — gap %.2f",
                                      g_ccyAll[strongest], g_strAll[strongest],
                                      g_ccyAll[weakest],   g_strAll[weakest], spread);
         if(sigSym != "")
            tip += StringFormat("\nClick to open %s %s chart", pair, OpenTFName());

         bool newSg = (ObjectFind(0, g_prefix+"sg_bg") < 0);
         MakeRect(g_prefix+"sg_bg", cxL, yL, WL, cardH,
                  Mix(cBg, dirCol, 0.11), Mix(cBg, dirCol, 0.42), 1, tip);
         if(newSg) DelSlotChildren(g_prefix+"sg_", g_prefix+"sg_bg");
         MakeRect(g_prefix+"sg_bar", cxL, yL, 3, cardH, dirCol, dirCol, 2, tip);

         int dpH = MathMax(g_lhs + 4, cardH - 8);
         int dpY = yL + (cardH - dpH) / 2;
         int dpW = CX(4.2);
         MakePill(g_prefix+"sg_db", g_prefix+"sg_dt", cxL + 6, dpY, dpW, dpH,
                  Mix(cBg, dirCol, 0.24), Mix(cBg, dirCol, 0.60),
                  action, dirCol, tip, FONT_BOLD, g_fsS, 2);

         int ty = yL + (cardH - g_lh) / 2;
         MakeLabel(g_prefix+"sg_pair", cxL + 6 + dpW + CX(0.5), ty, pair,
                   clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, tip, 3);

         string val = StringFormat("%.2f", spread);
         int valRight = rightL - 6;
         if(sigSym != "" && !docked)
           {
            int opW = SmallPillW("OPEN", 1.4);
            int opX = rightL - 5 - opW;
            MakePill(g_prefix+"sg_ob", g_prefix+"sg_ot", opX, dpY, opW, dpH,
                     Mix(cBg, InpAccentColor, 0.16), Mix(cBg, InpAccentColor, 0.48),
                     "OPEN", Mix(InpAccentColor, clrWhite, 0.22), tip, FONT_BOLD, g_fsS, 2);
            valRight = opX - CX(0.7);
           }
         MakeLabel(g_prefix+"sg_val", valRight, ty, val, CLR_TEXT, g_fs,
                   FONT_BOLD, ANCHOR_RIGHT_UPPER, tip, 3);
         MakeLabel(g_prefix+"sg_lbl", valRight - CX(StringLen(val) + 0.5),
                   yL + (cardH - g_lhs) / 2 + 1, "gap", CLR_MUTED, g_fsS,
                   FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
         yL += cardH;
        }

      //--- left: market activity card w/ mini gauge --------------------
      if(InpShowActivity)
        {
         yL += (validCount >= 2) ? MathMax(4, gap / 2) : 0;
         string actTf = StringSubstr(EnumToString(InpActTF == PERIOD_CURRENT ? (ENUM_TIMEFRAMES)_Period : InpActTF), 7);
         string st = "--", val = " ";   // an empty OBJ_LABEL would show "Label"
         color  col = CLR_DIM;
         string tip = StringFormat("Loading %s history: %d/%d pairs measured", actTf, g_actPairs, g_actFound);
         bool   hasPct = false;
         if(g_actState == ACT_CLOSED)
           {
            st  = "CLOSED"; col = CLR_MUTED;
            tip = "No new prices on most pairs for over an hour: market closed";
           }
         else if(g_actState != ACT_LOADING)
           {
            hasPct = true;
            st  = (g_actState == ACT_QUIET) ? "QUIET" : (g_actState == ACT_ACTIVE) ? "ACTIVE" : "NORMAL";
            col = (g_actState == ACT_QUIET) ? CLR_MUTED : (g_actState == ACT_ACTIVE) ? CLR_WARN : CLR_POS;
            val = StringFormat("%.0f%%", g_actPct);
            tip = StringFormat("Candle size of the last %d closed %s bars vs the average of the last %d: "
                               "%.0f%% of usual over %d pairs, %d of them above usual. "
                               "QUIET < %.0f%%, ACTIVE > %.0f%%.",
                               InpActBars, actTf, InpActBaseBars, g_actPct, g_actPairs, g_actAbove,
                               InpActQuiet, InpActBusy);
            if(InpActRollover > 0)
               tip += StringFormat(" Bars in the first %d min after server midnight (rollover spreads) are left out.",
                                   InpActRollover);
           }

         bool newMk = (ObjectFind(0, g_prefix+"mk_bg") < 0);
         MakeRect(g_prefix+"mk_bg", cxL, yL, WL, mkH,
                  Mix(cBg, col, 0.08), Mix(cBg, col, 0.30), 1, tip);
         if(newMk) DelSlotChildren(g_prefix+"mk_", g_prefix+"mk_bg");
         MakeRect(g_prefix+"mk_bar", cxL, yL, 3, mkH, col, col, 2, tip);

         MakeLabel(g_prefix+"mk_lbl", cxL + 8, yL + (mkH - g_lhs) / 2, docked ? "MKT" : "MARKET",
                   CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, tip, 3);

         int mpH = MathMax(g_lhs + 4, mkH - 8);
         int mpY = yL + (mkH - mpH) / 2;
         int mpX = cxL + CX(docked ? 4.4 : 7.2);
         int mpW = CX(6.4);
         MakePill(g_prefix+"mk_sb", g_prefix+"mk_st", mpX, mpY, mpW, mpH,
                  Mix(cBg, col, 0.20), Mix(cBg, col, 0.50),
                  st, col, tip, FONT_BOLD, g_fsS, 2);

         // compact activity meter (0..150% scale with 100% usual marker)
         if(hasPct)
           {
            int gX = mpX + mpW + CX(0.7);
            int gR = rightL - CX(5.0);
            int gW = gR - gX;
            if(gW >= 18)
              {
               int gH   = 6;
               int gY   = yL + (mkH - gH) / 2;
               int gLen = (int)MathRound((gW - 2) * MathMin(150.0, MathMax(0.0, g_actPct)) / 150.0);
               int uX   = gX + 1 + (int)MathRound((gW - 2) * (100.0 / 150.0));
               bool newGt = (ObjectFind(0, g_prefix+"mk_gt") < 0);
               MakeRect(g_prefix+"mk_gt", gX, gY, gW, gH, cTrack, cTrackBd, 2, tip);
               if(newGt) { ObjectDelete(0, g_prefix+"mk_gf"); ObjectDelete(0, g_prefix+"mk_gu"); }
               if(gLen > 0)
                 {
                  bool newGf = (ObjectFind(0, g_prefix+"mk_gf") < 0);
                  MakeRect(g_prefix+"mk_gf", gX + 1, gY + 1, gLen, gH - 2, col, col, 2, tip);
                  if(newGf) ObjectDelete(0, g_prefix+"mk_gu");
                 }
               MakeRect(g_prefix+"mk_gu", uX, gY - 2, 1, gH + 4, cAxis, cAxis, 3, tip);
              }
           }

         MakeLabel(g_prefix+"mk_val", rightL - 6, yL + (mkH - g_lh) / 2, val,
                   CLR_TEXT, g_fs, FONT_BOLD, ANCHOR_RIGHT_UPPER, tip, 3);
         yL += mkH;
        }
     }

   //--- right: potential trades -------------------------------------
   int yR = rowsTop;
   if(InpShowScanner)
     {
      int zebraRX = divX + 1;
      int zebraRW = (x0 + pw - 1) - zebraRX;

      bool scroll = false;
      if(g_scanN == 0)
        {
         MakeLabel(g_prefix+"sc_empty", rPairX, rowsTop + (rowH - g_lh)/2,
                   StringFormat("No pairs with gap >= %.2f", InpMinSpread),
                   CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, "", 2);
         g_listVis = 0;
         g_listTop = 0;
         yR += rowH;
        }
      else
        {
         // rows shown: in dock mode strictly inside dth; standalone keeps InpListRows / yL
         int availR = docked ? ((y0 + dth - pad) - rowsTop) : (yL - rowsTop);
         int fit = (!docked && InpListRows > 0) ? InpListRows : MathMax(2, availR / rowH);
         scroll  = (g_scanN > fit);
         int vis = !scroll ? g_scanN : ((!docked && InpListRows > 0) ? fit : MathMax(2, (availR - (rowH + 2)) / rowH));
         vis = MathMin(vis, LIST_SLOTS);
         g_listVis = vis;
         g_listTop = MathMax(0, MathMin(g_listTop, g_scanN - vis));

         int rpH = MathMax(g_lhs + (tight ? 2 : 4), rowH - (tight ? 4 : 6));
         int opX = cxR + CX(32.4);
         int opW = rightR - opX;

         for(int v = 0; v < vis; v++)
           {
            int r  = g_listTop + v;
            int ry = rowsTop + v * rowH;
            int ty = ry + (rowH - g_lh) / 2;
            int py = ry + (rowH - rpH) / 2;
            string  p   = g_prefix + "sr" + (string)v + "_";
            ScanRes s   = g_scan[r];
            string  tip = ScanTip(s) + StringFormat("\nClick anywhere on this row to open %s %s chart",
                                                    CSX_PairName(s.pidx), OpenTFName());
            g_slotSym[v] = s.sym;

            color dirCol = (s.dir >= 0) ? CLR_POS : CLR_NEG;
            color stCol  = PivotColor(s.pivLevel);
            color axCol  = (s.adx >= InpADXTrend) ? CLR_TEXT : CLR_MUTED;
            color sxCol  = (s.stretch > InpStretchMax) ? CLR_WARN
                         : (s.stretch < -0.3)          ? CLR_PULLC : CLR_TEXT;
            color gpCol  = StrengthColor(s.spread, maxAbs * 2.0);
            color rowBg  = (v % 2 == 1) ? cZebra : cBg;

            // full-row hitbox rect: always present so paint order never shifts
            bool newZ = (ObjectFind(0, p+"z") < 0);
            MakeRect(p+"z", zebraRX, ry, zebraRW, rowH, rowBg, rowBg, 1, tip);
            if(newZ) DelSlotChildren(p, p+"z");

            // left pivot status accent strip
            MakeRect(p+"m", cxR, ry + 3, 3, MathMax(4, rowH - 6), stCol, stCol, 2, tip);

            // pair name
            MakeLabel(p+"p", rPairX, ty, CSX_PairName(s.pidx),
                      (s.pivLevel <= 1) ? clrWhite : CLR_TEXT, g_fs,
                      FONT_BOLD, ANCHOR_LEFT_UPPER, tip, 3);

            // BUY / SELL direction pill (SES 1.62 style)
            MakePill(p+"db", p+"dt", rBiasX, py, rBiasW, rpH,
                     Mix(cBg, dirCol, 0.18), Mix(cBg, dirCol, 0.48),
                     (s.dir >= 0) ? "BUY" : "SELL", dirCol, tip, FONT_BOLD, g_fsS, 2);

            // PIVOT pill (R1/R2/R3/S1/S2/S3) or subtle dash when none
            if(s.pivLevel >= 1)
              {
               MakePill(p+"pb", p+"pt", rPivX, py, rPivW, rpH,
                        Mix(cBg, stCol, 0.18), Mix(cBg, stCol, 0.48),
                        PivotText(s), stCol, tip, FONT_BOLD, g_fsS, 2);
              }
            else
              {
               MakeLabel(p+"s", rPivX + CX(1.0), ty, PivotText(s), CLR_DIM, g_fs,
                         FONT_MONO, ANCHOR_LEFT_UPPER, tip, 3);
              }

            // ADX, STR, GAP
            MakeLabel(p+"x", rAdxR, ty, s.ready ? StringFormat("%.0f", s.adx) : "--",
                      s.ready ? axCol : CLR_DIM, g_fs, FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
            MakeLabel(p+"t", rStrR, ty, s.ready ? StringFormat("%+.1f", s.stretch) : "--",
                      s.ready ? sxCol : CLR_DIM, g_fs, FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
            MakeLabel(p+"g", rGapR, ty, StringFormat("%.2f", s.spread), gpCol, g_fs,
                      (s.spread >= 2.0) ? FONT_BOLD : FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);

            // sleek OPEN pill (omitted in dock mode since clicking anywhere on row opens chart)
            if(!docked)
               MakePill(p+"ob", p+"ot", opX, py, opW, rpH,
                        Mix(cBg, InpAccentColor, 0.14), Mix(cBg, InpAccentColor, 0.44),
                        "OPEN", Mix(InpAccentColor, clrWhite, 0.20),
                        StringFormat("Open %s %s chart", CSX_PairName(s.pidx), OpenTFName()),
                        FONT_BOLD, g_fsS, 2);
           }
         yR += vis * rowH;

         if(scroll)
           {
            //--- scroll footer: position + sleek page pills + margin scrollbar
            int  fy    = docked ? (y0 + dth - pad - rowH) : (yR + 2);
            bool atTop = (g_listTop == 0);
            bool atEnd = (g_listTop + vis >= g_scanN);
            MakeRect(g_prefix+"sc_s_div", cxR, fy - 2, WR, 1, cDiv, cDiv, 1);

            MakeLabel(g_prefix+"sc_s_pos", rPairX, fy + (rowH - g_lhs) / 2,
                      StringFormat(docked ? "%d-%d/%d \x00B7 wheel" : "%d-%d of %d \x00B7 wheel to scroll", g_listTop + 1, g_listTop + vis, g_scanN),
                      CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                      "Scroll the list with the mouse wheel over it, or page with the arrows", 2);

            int pgH = MathMax(g_lhs + (tight ? 2 : 4), rowH - (tight ? 4 : 6));
            int pgY = fy + (rowH - pgH) / 2;
            int pgW = CX(docked ? 3.0 : 3.8);
            int dnX = rightR - pgW;
            int upX = dnX - 4 - pgW;

            MakePill(g_prefix+"sc_s_up", g_prefix+"sc_s_up_t", upX, pgY, pgW, pgH,
                     atTop ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
                     atTop ? cDiv : Mix(cBg, InpAccentColor, 0.44),
                     "\x25B2", atTop ? CLR_DIM : CLR_TEXT, "Page up", FONT_BOLD, g_fsS, 2);
            MakePill(g_prefix+"sc_s_dn", g_prefix+"sc_s_dn_t", dnX, pgY, pgW, pgH,
                     atEnd ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
                     atEnd ? cDiv : Mix(cBg, InpAccentColor, 0.44),
                     "\x25BC", atEnd ? CLR_DIM : CLR_TEXT, "Page down", FONT_BOLD, g_fsS, 2);

            int trkX = rightR + MathMax(1, (pad - 4) / 2);
            int trkH = vis * rowH;
            int thmH = MathMax(rowH / 2, trkH * vis / g_scanN);
            int thmY = rowsTop + (trkH - thmH) * g_listTop / MathMax(1, g_scanN - vis);
            MakeRect(g_prefix+"sc_s_trk", trkX, rowsTop, 3, trkH, cTrack, cTrack, 1);
            MakeRect(g_prefix+"sc_s_thm", trkX, thmY,    3, thmH, Mix(cBg, InpAccentColor, 0.60), Mix(cBg, InpAccentColor, 0.60), 2);
            yR += rowH + 2;
           }
        }
      g_listScroll = scroll;
      g_listL = divX;
      g_listT = rowsTop;
      g_listR = x0 + pw;
      g_listB = docked ? (y0 + dth) : yR;
     }

   int bottom = docked ? (y0 + dth) : (MathMax(yL, yR) + pad);
   if(InpShowScanner)
      ObjectSetInteger(0, g_prefix+"div", OBJPROP_YSIZE, MathMax(1, bottom - (y0 + hdrH + 1) - 1));
   ObjectSetInteger(0, g_prefix+"bg", OBJPROP_YSIZE, bottom - y0);
   SweepUnused();
   ChartRedraw();
  }
//+------------------------------------------------------------------+
string PivotLegend()
  {
   return("Furthest daily Fibonacci pivot reached today in the trade direction: R1 / R2 / R3 "
          "for BUY rows (today's high), S1 / S2 / S3 for SELL rows (today's low). "
          "\x2014 = not even R1 / S1 yet. Same levels as DailyPivots: yesterday's PP +/- "
          "0.382 / 0.618 / 1.000 x yesterday's range. Hover a row for the prices.");
  }
//+------------------------------------------------------------------+
//| R1-R3 / S1-S3 hit today, deeper = further from the pivot.         |
//+------------------------------------------------------------------+
string PivotText(const ScanRes &s)
  {
   if(s.pivLevel < 0)  return("--");
   if(s.pivLevel == 0) return("\x2014");
   return(((s.dir >= 0) ? "R" : "S") + (string)s.pivLevel);
  }
//+------------------------------------------------------------------+
color PivotColor(const int level)
  {
   if(level == 1) return(CLR_POS);
   if(level == 2) return(CLR_PIV2);
   if(level == 3) return(CLR_WARN);
   return(CLR_DIM);
  }
//+------------------------------------------------------------------+
string ScanTip(const ScanRes &s)
  {
   string act = (s.dir >= 0) ? "BUY" : "SELL";
   string piv;
   if(s.pivLevel < 0)
      piv = "Pivots: daily data still loading";
   else
     {
      int    digits = (int)SymbolInfoInteger(s.sym, SYMBOL_DIGITS);
      string side   = (s.dir >= 0) ? "R" : "S";
      piv = StringFormat("Pivots: today's %s %s %s  (PP %s, %s1 %s, %s2 %s, %s3 %s)",
                         (s.dir >= 0) ? "high" : "low", DoubleToString(s.pivExt, digits),
                         (s.pivLevel > 0) ? "hit " + side + (string)s.pivLevel
                                          : "has not reached " + side + "1",
                         DoubleToString(s.pivPP, digits),
                         side, DoubleToString(s.pivLv[0], digits),
                         side, DoubleToString(s.pivLv[1], digits),
                         side, DoubleToString(s.pivLv[2], digits));
     }
   string why;
   if(s.state == "EARLY")      why = StringFormat("ADX rising, stretch <= %.1f ATR: move starting", InpStretchEarly);
   else if(s.state == "RUN")   why = "trending, mid-move";
   else if(s.state == "PULL")  why = "trending, price pulled back: possible re-entry";
   else if(s.state == "EXT")   why = StringFormat("stretched > %.1f ATR from EMA%d: revert risk", InpStretchMax, InpExtEMA);
   else if(s.state == "WAIT")  why = "ADX/EMA data still loading";
   else                        why = StringFormat("ADX < %.0f: no trend", InpADXTrend);
   return(StringFormat("%s %s\n%s\nMove: %s, %s  (ADX %.0f, stretch %+.1f ATR, spread %.2f)",
                       act, CSX_PairName(s.pidx), piv, s.state, why, s.adx, s.stretch, s.spread));
  }
//+------------------------------------------------------------------+
//| Rows on the panel: the core's 8, plus each extra when on and the  |
//| broker has a pair with them (3.00).                               |
//+------------------------------------------------------------------+
bool ShownCcy(const int i)
  {
   return(i < CCY_COUNT || (g_xOn && g_xFound[i - CCY_COUNT]));
  }
//+------------------------------------------------------------------+
//| The core's RankOrder over the 10: shown currencies with a value,  |
//| strongest first, then those without. Returns the rows shown.      |
//+------------------------------------------------------------------+
int RankOrderAll(int &order[], int &validCount)
  {
   ArrayResize(order, CCY_ALL);
   validCount = 0;
   int n = 0;
   for(int i = 0; i < CCY_ALL; i++) if(ShownCcy(i) && g_validAll[i])  { order[n++] = i; validCount++; }
   for(int i = 0; i < CCY_ALL; i++) if(ShownCcy(i) && !g_validAll[i]) order[n++] = i;

   for(int i = 1; i < validCount; i++)
     {
      int key = order[i]; int j = i-1;
      while(j >= 0 && g_strAll[order[j]] < g_strAll[key])
        { order[j+1] = order[j]; j--; }
      order[j+1] = key;
     }
   return(n);
  }
//+------------------------------------------------------------------+
void SuggestTrade(const string strong, const string weak,
                  string &action, string &pair, string &sym)
  {
   sym = "";
   if(ResolveSymbol(strong+weak, sym)) { action = "BUY";  pair = strong+weak; return; }
   if(ResolveSymbol(weak+strong, sym)) { action = "SELL"; pair = weak+strong; return; }
   action = "LONG"; pair = strong+"/"+weak;
  }
//+------------------------------------------------------------------+
