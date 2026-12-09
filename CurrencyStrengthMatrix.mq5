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
//|   Strength engine: Include\CurrencyStrengthCore.mqh (shared with |
//|   PairStrengthSpread so both show the same numbers).             |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "3.40"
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
//--- display inputs
input int               InpRefreshSeconds = 5;           // Recalc throttle (seconds)
input string            InpSuffix         = "";          // Broker symbol suffix e.g. ".m"
input int               InpPanelX         = 10;          // Panel left edge (px)
input int               InpPanelY         = 22;          // Panel top edge (px)
input int               InpFontSize       = 10;          // Font size
input color             InpHeaderColor    = clrWhite;    // Header text color
input color             InpBgColor        = C'17,19,26'; // Panel background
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
string  g_slotSym[LIST_SLOTS];       // symbol drawn in each row, for its OPEN button
bool    g_overList       = false;    // mouse over the list
bool    g_chartScrollOff = false;    // CSM turned the chart's mouse scrolling off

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
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);   // scroll the list (3.01)
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);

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
   if(g_chartScrollOff) ChartSetInteger(0, CHART_MOUSE_SCROLL, true);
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
   // poll every second while loading (fast start after a template or
   // TF change) and as candles close, so SmaEngulfScanner reads the new
   // candle's list within a second or two; otherwise recalc on the
   // InpRefreshSeconds throttle
   if(++g_tick >= MathMax(1, InpRefreshSeconds) || g_csLoading || CloseSeconds()) Recalc();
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
//| OPEN buttons are named CSM_sr<shown row>_o; the page arrows       |
//| CSM_sc_s_up / CSM_sc_s_dn. The wheel scrolls the list while the   |
//| mouse is over it (3.01).                                          |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix+"bg") { DrawPanel(); return; }

   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int mx = (int)(short)lparam;
      int my = (int)(short)(lparam >> 16);
      if(!OverList(mx, my)) return;
      int notches = (int)(dparam / 120.0);
      if(notches == 0) notches = (dparam > 0.0) ? 1 : -1;
      ScrollList(-notches);                              // wheel up = towards the top
      return;
     }
   if(id == CHARTEVENT_MOUSE_MOVE) { HoverList(OverList((int)lparam, (int)dparam)); return; }
   if(id != CHARTEVENT_OBJECT_CLICK) return;

   if(sparam == g_prefix+"sc_s_up" || sparam == g_prefix+"sc_s_dn")
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      int page = MathMax(1, g_listVis - 1);
      ScrollList((sparam == g_prefix+"sc_s_up") ? -page : page);
      ChartRedraw();
      return;
     }

   string head = g_prefix + "sr";
   int    tail = StringLen(sparam) - 2;
   if(StringFind(sparam, head) != 0 || tail <= StringLen(head)) return;
   if(StringSubstr(sparam, tail) != "_o") return;

   ObjectSetInteger(0, sparam, OBJPROP_STATE, false);   // un-press the button
   int v = (int)StringToInteger(StringSubstr(sparam, StringLen(head), tail - StringLen(head)));
   if(v >= 0 && v < g_listVis) OpenPairChart(g_slotSym[v]);
   ChartRedraw();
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
//| Panel theme. Surfaces are derived from InpBgColor so a custom     |
//| background keeps consistent zebra / track / divider shades.       |
//+------------------------------------------------------------------+
#define FONT_MONO   "Consolas"
#define FONT_BOLD   "Consolas Bold"
#define CLR_TEXT    C'226,229,237'
#define CLR_MUTED   C'128,134,152'
#define CLR_DIM     C'82,86,102'
#define CLR_POS     C'38,208,124'
#define CLR_NEG     C'240,84,84'
#define CLR_NEUTRAL C'150,155,168'
#define CLR_WARN    C'245,166,35'
#define CLR_PULLC   C'64,196,220'
#define CLR_PIV2    C'230,200,90'

//--- font metrics, measured each draw so the layout fits any font
//    size and any Windows display scaling
double g_cw  = 8.0;   // char advance, main font (px)
int    g_lh  = 15;    // line height, main font (px)
int    g_lhs = 12;    // line height, small font (px)
int    g_fsS = 8;     // small font size (pt)

void MeasureFont()
  {
   g_fsS = MathMax(7, InpFontSize - 2);
   uint w = 0, h = 0;
   TextSetFont(FONT_MONO, -InpFontSize * 10);
   if(TextGetSize("0000000000", w, h) && w > 0)
     { g_cw = w / 10.0; g_lh = (int)h; }
   else
     {
      double px = InpFontSize * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;
      g_cw = px * 0.55; g_lh = (int)MathRound(px * 1.25);
     }
   TextSetFont(FONT_MONO, -g_fsS * 10);
   if(TextGetSize("0", w, h) && h > 0) g_lhs = (int)h;
   else                                g_lhs = (int)MathRound(g_lh * 0.8);
  }
//+------------------------------------------------------------------+
int CX(const double chars) { return((int)MathRound(chars * g_cw)); }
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
void MakeLabel(const string name,const int x,const int y,
               const string text,const color clr,const int fontSize,
               const string font = FONT_MONO,
               const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER,
               const string tip = "")
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, (tip == "") ? "\n" : tip);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
  }
//+------------------------------------------------------------------+
void MakeRect(const string name,const int x,const int y,
              const int w,const int h,const color bg,
              const color border = clrNONE)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, MathMax(1, w));
   ObjectSetInteger(0, name, OBJPROP_YSIZE, MathMax(1, h));
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (border == clrNONE) ? bg : border);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, "\n");
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
  }
//+------------------------------------------------------------------+
void MakeButton(const string name,const int x,const int y,const int w,const int h,
                const string text,const string tip,const color bg,const color border)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, MathMax(1, w));
   ObjectSetInteger(0, name, OBJPROP_YSIZE, MathMax(1, h));
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_COLOR, CLR_TEXT);
   ObjectSetString(0, name, OBJPROP_FONT, FONT_BOLD);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, MathMax(6, g_fsS - 1));
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10);   // win clicks over the chart
  }
//+------------------------------------------------------------------+
string OpenTFName()
  {
   ENUM_TIMEFRAMES tf = (InpOpenTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpOpenTF;
   return(StringSubstr(EnumToString(tf), 7));
  }
//+------------------------------------------------------------------+
void DelPrefix(const string p) { ObjectsDeleteAll(0, g_prefix + p); }
//+------------------------------------------------------------------+
//| Two-column layout (in characters of the main font):               |
//|   left  (strength, 24 wide): rank|1 ccy@2 value right@12          |
//|                              bar track 13.5..24, signal strip,    |
//|                              MARKET strip: label@0.5 state@6.5    |
//|                              % right@23.5                         |
//|   right (trades, 34 wide)  : marker@0 pair@1 arrow@8 pivot@10     |
//|                              adx right@18 stretch right@23.5      |
//|                              gap right@29 OPEN 30..34             |
//|   Both columns share the header strip and the row grid, so the    |
//|   trade list grows down beside the strength rows, not below them. |
//+------------------------------------------------------------------+
#define LEFT_CHARS   24.0
#define RIGHT_CHARS  34.0
#define COL_GAP       1.5   // chars each side of the column divider

void DrawPanel()
  {
   int order[]; int validCount;
   int shownN = RankOrderAll(order, validCount);

   double maxAbs = (InpZScoreScale && InpMinRawSd > 0.0) ? 1.5 : 0.0;
   for(int i = 0; i < CCY_ALL; i++)
      if(g_validAll[i]) maxAbs = MathMax(maxAbs, MathAbs(g_strAll[i]));

   MeasureFont();

   //--- surfaces ----------------------------------------------------
   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cZebra  = Mix(cBg, clrWhite, 0.03);
   color cTrack  = Mix(cBg, clrWhite, 0.07);
   color cLine   = Mix(cBg, clrWhite, 0.13);
   color cBorder = Mix(cBg, clrWhite, 0.16);

   //--- geometry ----------------------------------------------------
   int pad   = MathMax(8, CX(1.3));
   int vpad  = MathMax(5, g_lh / 2);
   int gap   = MathMax(6, (g_lh * 2) / 3);
   int rowH  = g_lh + MathMax(3, g_lh / 4);
   int x0    = InpPanelX;
   int y0    = InpPanelY;

   int cxL    = x0 + pad;                    // left column
   int WL     = CX(LEFT_CHARS);
   int rightL = cxL + WL;
   int divX   = rightL + CX(COL_GAP);        // column divider
   int cxR    = divX + CX(COL_GAP);          // right column
   int WR     = CX(RIGHT_CHARS);
   int rightR = cxR + WR;
   int pw     = (InpShowScanner ? rightR : rightL) + pad - x0;

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, g_prefix+"bg") < 0) ObjectsDeleteAll(0, g_prefix);
   MakeRect(g_prefix+"bg", x0, y0, pw, 10, cBg, cBorder);   // height set at end

   //--- header strip (both column titles) ---------------------------
   string tfName = StringSubstr(EnumToString(g_tfPrim), 7);
   string tfMode = CS_TFLabel() + (g_chartTF ? " chart" : "");
   string norm = InpVolNormalize ? " \x00B7 volN" : "";
   int titleY = y0 + vpad;
   int subY   = titleY + g_lh + 1;
   int hdrH   = subY + g_lhs + vpad - y0;

   MakeRect(g_prefix+"hd_strip", x0+1, y0+1, pw-2, hdrH-1, cHead);
   MakeRect(g_prefix+"hd_acc",   x0+1, y0+1, 3,    hdrH-1, InpAccentColor);
   MakeLabel(g_prefix+"hd_title", cxL, titleY, "CURRENCY STRENGTH",
             InpHeaderColor, InpFontSize, FONT_BOLD);
   MakeLabel(g_prefix+"hd_sub", cxL, subY,
             StringFormat("%s \x00B7 LR%d%s", tfMode, InpROCPeriod, norm),
             CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("%s %s, %d-bar log-return%s",
                          g_chartTF ? "Chart timeframe" : "Timeframes", CS_TFLabel(), InpROCPeriod,
                          InpVolNormalize ? ", ATR-normalized" : ""));
   int  readyN   = g_readyPairs + g_xReadyPairs;
   int  foundN   = g_resolvedPairs + g_xResolvedPairs;
   bool allReady = (foundN > 0 && readyN == foundN);
   MakeLabel(g_prefix+"hd_cnt", rightL, subY,
             StringFormat("%d/%d", readyN, foundN),
             allReady ? Mix(CLR_POS, CLR_MUTED, 0.35) : CLR_WARN, g_fsS,
             FONT_MONO, ANCHOR_RIGHT_UPPER,
             g_xOn ? StringFormat("Pairs with data / pairs found on this broker: %d/%d of the 28, "
                                  "%d/%d with SGD, gold, silver or MXN", g_readyPairs, g_resolvedPairs,
                                  g_xReadyPairs, g_xResolvedPairs)
                   : "Pairs with data / pairs found on this broker");

   if(InpShowScanner)
     {
      MakeLabel(g_prefix+"sc_title", cxR, titleY, "POTENTIAL TRADES", InpHeaderColor,
                InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER,
                StringFormat("Every pair where the strong currency is > 0, the weak currency is < 0 "
                             "and the gap is >= %.2f. Sorted by gap.", InpMinSpread));
      MakeLabel(g_prefix+"sc_tf", cxR, subY,
                StringFormat("%d pairs \x00B7 gap>=%.2f \x00B7 %s", g_scanN, InpMinSpread, tfName),
                CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                StringFormat("%d pairs listed; ADX and STR measured on %s, PIVOT on today's daily pivots; min gap %.2f",
                             g_scanN, tfName, InpMinSpread));
     }
   else
     {
      DelPrefix("sc_");
      DelPrefix("sr");
     }

   int y = y0 + hdrH + gap;

   //--- loading -----------------------------------------------------
   if(validCount == 0)
     {
      MakeLabel(g_prefix+"load", cxL, y,
                StringFormat("loading data\x2026 %d/%d pairs", g_readyPairs, g_resolvedPairs),
                CLR_MUTED, InpFontSize);
      DelPrefix("r"); DelPrefix("axis"); DelPrefix("sg_"); DelPrefix("lh_");
      DelPrefix("div"); DelPrefix("sc_h"); DelPrefix("sc_empty"); DelPrefix("sr");
      DelPrefix("mk_"); DelPrefix("sc_s");
      g_listScroll = false;
      g_listVis    = 0;
      ObjectSetInteger(0, g_prefix+"bg", OBJPROP_YSIZE, y + g_lh + pad - y0);
      ChartRedraw();
      return;
     }
   ObjectDelete(0, g_prefix+"load");

   // column divider (height set at end)
   if(InpShowScanner) MakeRect(g_prefix+"div", divX, y0 + hdrH, 1, 10, cLine);
   else               ObjectDelete(0, g_prefix+"div");

   //--- column headers (small font, aligned to the main-font grid) --
   int trackX = cxL + CX(13.5);
   int trackW = rightL - trackX;
   MakeLabel(g_prefix+"lh_c", cxL+CX(2),  y, "CCY",    CLR_DIM, g_fsS);
   MakeLabel(g_prefix+"lh_v", cxL+CX(12), y, "VALUE",  CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             (InpZScoreScale && InpMinRawSd > 0.0)
             ? StringFormat("Strength z-score (> 0 strong, < 0 weak); dampened toward 0 when cross-currency SD < %.2f", InpMinRawSd)
             : "Strength z-score: > 0 strong, < 0 weak");
   MakeLabel(g_prefix+"lh_w", trackX,     y, "WEAK",   CLR_DIM, g_fsS);
   MakeLabel(g_prefix+"lh_s", rightL,     y, "STRONG", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER);

   if(InpShowScanner)
     {
      MakeLabel(g_prefix+"sc_h1", cxR+CX(1),  y, "PAIR",  CLR_DIM, g_fsS);
      MakeLabel(g_prefix+"sc_h2", cxR+CX(10), y, "PIVOT", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                PivotLegend());
      MakeLabel(g_prefix+"sc_h3", cxR+CX(18), y, "ADX", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, tfName, InpADXTrend));
      MakeLabel(g_prefix+"sc_h4", cxR+CX(23.5), y, "STR", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                StringFormat("Distance from EMA%d in ATRs, in the trade direction", InpExtEMA));
      MakeLabel(g_prefix+"sc_h5", cxR+CX(29), y, "GAP", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                "Strength gap: strong currency minus weak currency");
     }
   int rowsTop = y + g_lhs + 3;

   //--- left: strength rows -----------------------------------------
   int barH    = MathMax(4, (g_lh * 11) / 20);
   int midX    = trackX + trackW / 2;
   int barHalf = trackW / 2 - 1;
   int zebraLW = (InpShowScanner ? divX : x0 + pw - 1) - (x0 + 1);

   for(int rank = 0; rank < shownN; rank++)
     {
      int ci = order[rank];
      int ry = rowsTop + rank * rowH;
      int ty = ry + (rowH - g_lh) / 2;
      int by = ry + (rowH - barH) / 2;
      string p = g_prefix + "r" + (string)rank + "_";
      string how = (ci >= CCY_COUNT) ? "\n" + CSX_Tip(ci - CCY_COUNT) : "";

      if(rank % 2 == 1) MakeRect(p+"z", x0+1, ry, zebraLW, rowH, cZebra);
      else              ObjectDelete(0, p+"z");
      MakeRect(p+"t", trackX, by, trackW, barH, cTrack);

      if(!g_validAll[ci])
        {
         MakeLabel(p+"n", cxL+CX(1), ty, "-",          CLR_DIM, InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER);
         MakeLabel(p+"c", cxL+CX(2), ty, g_ccyAll[ci], CLR_DIM, InpFontSize);
         MakeLabel(p+"v", cxL+CX(12), ty, "--",        CLR_DIM, InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER,
                   g_ccyAll[ci] + ": no data yet" + how);
         ObjectDelete(0, p+"b");
         continue;
        }

      double v   = g_strAll[ci];
      color  clr = StrengthColor(v, maxAbs);
      bool   edge= (rank == 0 || rank == validCount-1);
      string tip = StringFormat("%s  rank %d/%d  strength %+.2f (z-score)",
                                g_ccyAll[ci], rank+1, validCount, v) + how;

      MakeLabel(p+"n", cxL+CX(1), ty, (string)(rank+1), CLR_MUTED, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER);
      MakeLabel(p+"c", cxL+CX(2), ty, g_ccyAll[ci], edge ? clr : CLR_TEXT, InpFontSize,
                edge ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(p+"v", cxL+CX(12), ty, StringFormat("%+.2f", v), clr, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER, tip);

      int len = (maxAbs > 0.0) ? (int)MathRound(barHalf * MathAbs(v) / maxAbs) : 0;
      if(len < 1 && MathAbs(v) > 0.0001) len = 1;
      if(len > 0)
        {
         if(v >= 0.0) MakeRect(p+"b", midX+1,   by, len, barH, clr);
         else         MakeRect(p+"b", midX-len, by, len, barH, clr);
        }
      else
         ObjectDelete(0, p+"b");
     }
   for(int rank = shownN; rank < CCY_ALL; rank++) DelPrefix("r" + (string)rank + "_");
   MakeRect(g_prefix+"axis", midX, rowsTop+2, 1, shownN*rowH-4, cLine);
   int yL = rowsTop + shownN * rowH + gap;

   //--- left: signal strip (strongest vs weakest) -------------------
   int sigH = rowH + 4;
   if(validCount >= 2)
     {
      int    strongest = order[0];
      int    weakest   = order[validCount-1];
      double spread    = g_strAll[strongest] - g_strAll[weakest];
      string action, pair;
      SuggestTrade(g_ccyAll[strongest], g_ccyAll[weakest], action, pair);
      color  dirCol = (action == "BUY") ? CLR_POS : (action == "SELL") ? CLR_NEG : CLR_MUTED;
      string tip = StringFormat("Strongest %s (%+.2f) vs weakest %s (%+.2f)",
                                g_ccyAll[strongest], g_strAll[strongest],
                                g_ccyAll[weakest],   g_strAll[weakest]);
      int ty = yL + (sigH - g_lh) / 2;
      string val = StringFormat("%.2f", spread);

      MakeRect(g_prefix+"sg_bg",  cxL-CX(0.5), yL, WL+CX(1.0), sigH, Mix(cBg, dirCol, 0.16));
      MakeRect(g_prefix+"sg_bar", cxL-CX(0.5), yL, 3, sigH, dirCol);
      MakeLabel(g_prefix+"sg_act",  cxL+CX(0.5), ty, action, dirCol, InpFontSize,
                FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(g_prefix+"sg_pair", cxL+CX(0.5 + StringLen(action) + 1), ty, pair,
                CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(g_prefix+"sg_val",  rightL-CX(0.5), ty, val, CLR_TEXT, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
      MakeLabel(g_prefix+"sg_lbl",  rightL-CX(0.5 + StringLen(val) + 0.6),
                ty + (g_lh - g_lhs) * 3 / 4, "spread", CLR_MUTED, g_fsS,
                FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
      yL += sigH;
     }
   else
     {
      DelPrefix("sg_");
      yL -= gap;
     }

   //--- left: market activity strip ---------------------------------
   if(InpShowActivity)
     {
      yL += (validCount >= 2) ? MathMax(3, gap / 3) : gap;
      string actTf = StringSubstr(EnumToString(InpActTF == PERIOD_CURRENT ? (ENUM_TIMEFRAMES)_Period : InpActTF), 7);
      string st = "--", val = " ";   // an empty OBJ_LABEL would show "Label"
      color  col = CLR_DIM;
      string tip = StringFormat("Loading %s history: %d/%d pairs measured", actTf, g_actPairs, g_actFound);
      if(g_actState == ACT_CLOSED)
        {
         st  = "CLOSED"; col = CLR_MUTED;
         tip = "No new prices on most pairs for over an hour: market closed";
        }
      else if(g_actState != ACT_LOADING)
        {
         st  = (g_actState == ACT_QUIET) ? "QUIET" : (g_actState == ACT_ACTIVE) ? "ACTIVE" : "NORMAL";
         col = (g_actState == ACT_QUIET) ? CLR_MUTED : (g_actState == ACT_ACTIVE) ? CLR_WARN : CLR_TEXT;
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
      int ty = yL + (sigH - g_lh) / 2;

      MakeRect(g_prefix+"mk_bg",  cxL-CX(0.5), yL, WL+CX(1.0), sigH, Mix(cBg, col, 0.16));
      MakeRect(g_prefix+"mk_bar", cxL-CX(0.5), yL, 3, sigH, col);
      MakeLabel(g_prefix+"mk_lbl", cxL+CX(0.5), ty + (g_lh - g_lhs) * 3 / 4, "MARKET",
                CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(g_prefix+"mk_st",  cxL+CX(6.5), ty, st, col, InpFontSize,
                FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(g_prefix+"mk_val", rightL-CX(0.5), ty, val, CLR_TEXT, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
      yL += sigH;
     }
   else
      DelPrefix("mk_");

   //--- right: potential trades -------------------------------------
   int yR = rowsTop;
   if(InpShowScanner)
     {
      int zebraRX = divX + 1;
      int zebraRW = (x0 + pw - 1) - zebraRX;

      bool scroll = false;
      if(g_scanN == 0)
        {
         MakeLabel(g_prefix+"sc_empty", cxR+CX(1), rowsTop + (rowH - g_lh)/2,
                   StringFormat("none with gap >= %.2f", InpMinSpread), CLR_MUTED, InpFontSize);
         DelPrefix("sr");
         g_listVis = 0;
         g_listTop = 0;
         yR += rowH;
        }
      else
        {
         ObjectDelete(0, g_prefix+"sc_empty");
         // rows shown: InpListRows, or as many as fit beside the strength
         // column (the scroll line then takes one of them); the rest scroll
         int fit = (InpListRows > 0) ? InpListRows : MathMax(5, (yL - rowsTop) / rowH);
         scroll  = (g_scanN > fit);
         int vis = !scroll ? g_scanN : (InpListRows > 0) ? fit : MathMax(3, fit - 1);
         vis = MathMin(vis, LIST_SLOTS);
         g_listVis = vis;
         g_listTop = MathMax(0, MathMin(g_listTop, g_scanN - vis));

         for(int v = 0; v < vis; v++)
           {
            int r  = g_listTop + v;
            int ry = rowsTop + v * rowH;
            int ty = ry + (rowH - g_lh) / 2;
            string p = g_prefix + "sr" + (string)v + "_";
            ScanRes s = g_scan[r];
            string tip = ScanTip(s);
            g_slotSym[v] = s.sym;

            color stCol = PivotColor(s.pivLevel);
            color axCol = (s.adx >= InpADXTrend) ? CLR_TEXT : CLR_MUTED;
            color sxCol = (s.stretch > InpStretchMax) ? CLR_WARN
                        : (s.stretch < -0.3)          ? CLR_PULLC : CLR_TEXT;
            color gpCol = StrengthColor(s.spread, maxAbs * 2.0);

            // stripes stay with the shown row, so scrolling never creates a
            // stripe after (and so above) a row's text
            if(v % 2 == 1) MakeRect(p+"z", zebraRX, ry, zebraRW, rowH, cZebra);
            else           ObjectDelete(0, p+"z");
            MakeRect(p+"m", cxR, ry + 3, 3, rowH - 6, stCol);
            MakeLabel(p+"p", cxR+CX(1),  ty, CSX_PairName(s.pidx), CLR_TEXT, InpFontSize,
                      FONT_MONO, ANCHOR_LEFT_UPPER, tip);
            MakeLabel(p+"a", cxR+CX(8),  ty, (s.dir >= 0) ? "\x2191" : "\x2193",
                      (s.dir >= 0) ? CLR_POS : CLR_NEG, InpFontSize,
                      FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
            MakeLabel(p+"s", cxR+CX(10), ty, PivotText(s), stCol, InpFontSize,
                      FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
            MakeLabel(p+"x", cxR+CX(18), ty, s.ready ? StringFormat("%.0f", s.adx) : "--",
                      s.ready ? axCol : CLR_DIM, InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
            MakeLabel(p+"t", cxR+CX(23.5), ty, s.ready ? StringFormat("%+.1f", s.stretch) : "--",
                      s.ready ? sxCol : CLR_DIM, InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
            MakeLabel(p+"g", cxR+CX(29),  ty, StringFormat("%.2f", s.spread), gpCol, InpFontSize,
                      FONT_MONO, ANCHOR_RIGHT_UPPER, tip);
            MakeButton(p+"o", cxR+CX(30), ry + 2, rightR - (cxR+CX(30)), rowH - 4, "OPEN",
                       StringFormat("Open %s %s chart", CSX_PairName(s.pidx), OpenTFName()),
                       Mix(cBg, clrWhite, 0.10), cLine);
           }
         for(int v = vis; v < LIST_SLOTS; v++) DelPrefix("sr" + (string)v + "_");
         yR += vis * rowH;

         if(scroll)
           {
            //--- scroll line: position, page arrows; position bar in the margin
            int  fy    = yR;
            bool atTop = (g_listTop == 0);
            bool atEnd = (g_listTop + vis >= g_scanN);
            color bBg  = Mix(cBg, clrWhite, 0.10);
            MakeLabel(g_prefix+"sc_s_pos", cxR+CX(1), fy + (rowH - g_lhs) / 2,
                      StringFormat("%d-%d of %d", g_listTop + 1, g_listTop + vis, g_scanN),
                      CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                      "Scroll the list with the mouse wheel over it, or page with the arrows");
            MakeButton(g_prefix+"sc_s_up", cxR+CX(25.5), fy + 2, CX(4), rowH - 4, "\x25B2",
                       "Page up", bBg, cLine);
            ObjectSetInteger(0, g_prefix+"sc_s_up", OBJPROP_COLOR, atTop ? CLR_DIM : CLR_TEXT);
            MakeButton(g_prefix+"sc_s_dn", cxR+CX(30), fy + 2, rightR - (cxR+CX(30)), rowH - 4, "\x25BC",
                       "Page down", bBg, cLine);
            ObjectSetInteger(0, g_prefix+"sc_s_dn", OBJPROP_COLOR, atEnd ? CLR_DIM : CLR_TEXT);

            int trkX = rightR + MathMax(2, (pad - 3) / 2);
            int trkH = vis * rowH;
            int thmH = MathMax(rowH / 2, trkH * vis / g_scanN);
            int thmY = rowsTop + (trkH - thmH) * g_listTop / MathMax(1, g_scanN - vis);
            MakeRect(g_prefix+"sc_s_trk", trkX, rowsTop, 3, trkH, cTrack);
            MakeRect(g_prefix+"sc_s_thm", trkX, thmY, 3, thmH, Mix(cBg, clrWhite, 0.35));
            yR += rowH;
           }
        }
      if(!scroll) DelPrefix("sc_s");
      g_listScroll = scroll;
      g_listL = divX;
      g_listT = rowsTop;
      g_listR = x0 + pw;
      g_listB = yR;
     }

   int bottom = MathMax(yL, yR) + pad;
   if(InpShowScanner)
      ObjectSetInteger(0, g_prefix+"div", OBJPROP_YSIZE, bottom - (y0 + hdrH) - 1);
   ObjectSetInteger(0, g_prefix+"bg", OBJPROP_YSIZE, bottom - y0);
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
void SuggestTrade(const string strong, const string weak, string &action, string &pair)
  {
   string sym;
   if(ResolveSymbol(strong+weak, sym)) { action = "BUY";  pair = strong+weak; return; }
   if(ResolveSymbol(weak+strong, sym)) { action = "SELL"; pair = weak+strong; return; }
   action = "LONG"; pair = strong+"/"+weak;
  }
//+------------------------------------------------------------------+
