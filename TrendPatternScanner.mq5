//+------------------------------------------------------------------+
//|                                          TrendPatternScanner.mq5 |
//|  Scans every Market Watch symbol on M5, M6, M10, M12, M15, M20,  |
//|  M30, H1 for bullish / bearish engulfing and outside bars on the |
//|  last closed candle, and keeps only the ones that point the same |
//|  way as the TSMomentum v4 trend on that symbol / timeframe:      |
//|  bull patterns in an uptrend, bear patterns in a downtrend.      |
//|                                                                  |
//|  The TSM v4 trend engine (return t-stat with adaptive lookback,  |
//|  Baz conviction, phase engine) is ported in, so no hidden        |
//|  indicator instances are created. It only runs for symbol / TF   |
//|  pairs that have a pattern, once per closed candle.              |
//+------------------------------------------------------------------+
#property copyright   "TrendPatternScanner"
#property version     "1.00"
#property description "Scans all Market Watch symbols on M5 to H1 for engulfing and outside bars"
#property description "on the last closed candle that agree with the TSMomentum v4 trend."
#property description "Click a row in the panel to open that symbol / timeframe."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_ENGULF_RULE
  {
   ENGULF_CLOSE = 0,   // Close beyond previous candle's open
   ENGULF_BODY  = 1    // Strict: body engulfs previous body
  };

enum ENUM_TSTAT_METHOD
  {
   TSTAT_RETURNS    = 0,  // Returns: mean/SE of bar returns
   TSTAT_OLS_LEGACY = 1   // Legacy v3: OLS log-price on time (inflated)
  };

//--- TSM v4 phases
#define PHASE_NONE      0   // no significant trend
#define PHASE_EMERGING  1   // trend just turned significant
#define PHASE_HEALTHY   2   // clean trend, conviction with it
#define PHASE_OVEREXT   3   // trend strong but conviction fading from a peak
#define PHASE_PULLBACK  4   // trend intact, conviction flipped against it
#define PHASE_REENTRY   5   // conviction just flipped back to trend side
#define PHASE_BREAKDOWN 6   // trend lost significance after being active

//--- inputs
input group "Timeframes"
input bool  InpM5  = true;                 // Scan M5
input bool  InpM6  = true;                 // Scan M6
input bool  InpM10 = true;                 // Scan M10
input bool  InpM12 = true;                 // Scan M12
input bool  InpM15 = true;                 // Scan M15
input bool  InpM20 = true;                 // Scan M20
input bool  InpM30 = true;                 // Scan M30
input bool  InpH1  = true;                 // Scan H1

input group "Patterns"
input bool  InpBullish   = true;           // Show bullish patterns
input bool  InpBearish   = true;           // Show bearish patterns
input bool  InpEngulfing = true;           // Engulfing
input ENUM_ENGULF_RULE InpEngulfRule = ENGULF_CLOSE; // Engulfing rule
input bool  InpOutside   = true;           // Outside bar (higher high + lower low)

input group "Trend filter (TSMomentum v4)"
input bool  InpTrendFilter = true;         // Only list patterns in the trend direction
input bool  InpEmerging    = true;         // Allow EMERGING trend
input bool  InpHealthy     = true;         // Allow HEALTHY trend
input bool  InpOverext     = true;         // Allow OVEREXTENDED trend
input bool  InpPullback    = true;         // Allow PULLBACK (trend intact, conviction against)
input bool  InpReentry     = true;         // Allow RE-ENTRY window
input bool  InpShowCounter = false;        // Also list filtered patterns (dimmed, no alerts)
input int   InpTrendBars   = 5000;         // Bars for the trend calculation (TSM "Bars to calculate", 0 = all)

input group "Trend settings (same as TSMomentum v4)"
input int     InpLookback         = 96;     // Lookback (bars) for momentum & t-stat (centre if adaptive)
input bool    InpAdaptiveLookback = true;   // Adapt lookback: shorter in clean trends, longer in chop
input int     InpLookbackMin      = 32;     // Adaptive: shortest lookback (clean trend)
input int     InpLookbackMax      = 288;    // Adaptive: longest lookback (choppy market)
input int     InpErWindow         = 96;     // Adaptive: efficiency-ratio window (bars)
input int     InpErSmooth         = 20;     // Adaptive: EMA span smoothing the ratio
input double  InpErStrong         = 0.5;    // Adaptive: ratio treated as a fully clean trend
input bool    InpUseLogReturns    = true;   // Log returns (true) or simple, for the lookback return
input ENUM_APPLIED_PRICE InpPrice = PRICE_CLOSE; // Price source
input ENUM_TSTAT_METHOD InpTStatMethod = TSTAT_RETURNS; // t-stat method
input double  InpTStatThreshold   = 1.5;    // |t| must exceed this (use ~2.0 with legacy)
input double  InpMinMovePct       = 0.0;    // Min |lookback return| % (0 = off)
input bool    InpUseBazSignal     = true;   // Use smooth response instead of sign()
input string  InpBazShort         = "8,16,32";   // Short EMA spans (S_k)
input string  InpBazLong          = "24,48,96";  // Long EMA spans (L_k)
input int     InpBazVolWin        = 63;     // Window for price std normalization
input int     InpBazSmoothWin     = 252;    // Window to normalize the response
input double  InpHealthyTStat     = 2.5;    // |t| above this = established (use ~3.0 with legacy)
input double  InpBazDeadZone      = 0.10;   // |Baz| below this = neutral (no direction)
input double  InpPeakLevel        = 0.80;   // Conviction peak that can mark overextension
input double  InpFadeAmount       = 0.25;   // Fade from peak to call OVEREXTENDED
input int     InpPeakWindow       = 20;     // Bars to search for the conviction peak
input int     InpReentryWindow    = 6;      // Bars RE-ENTRY stays active after the flip
input int     InpBreakdownBars    = 6;      // Bars BREAKING DOWN shows after trend dies

input group "Scanning & alerts"
input int   InpRescanSeconds   = 10;       // Rescan every N seconds
input bool  InpAlerts          = true;     // Popup alert when a new pattern appears
input bool  InpPush            = false;    // Push notification when a new pattern appears
input bool  InpPrintToLog      = true;     // Print the list to the Experts log when it changes

input group "Panel"
input int   InpX            = 10;          // Panel X offset (pixels)
input int   InpY            = 25;          // Panel Y offset (pixels)
input int   InpFontSize     = 9;           // Font size
input int   InpVisibleRows  = 20;          // Rows visible at once (scroll for more)
input color InpBgColor      = C'22,24,32'; // Background
input color InpBorderColor  = C'70,70,90'; // Border
input color InpHeaderColor  = clrGold;     // Header text
input color InpInfoColor    = clrSilver;   // Info text
input color InpBullColor    = clrMediumSeaGreen; // Bullish row
input color InpBullBothColor= clrLime;     // Bullish engulfing + outside row
input color InpBearColor    = clrSalmon;   // Bearish row
input color InpBearBothColor= clrTomato;   // Bearish engulfing + outside row
input color InpCounterColor = C'105,105,120'; // Filtered (against / no trend) row
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb

//--- constants
#define PREFIX        "TPS_"
#define GV_PREFIX     "TPS_A_"
#define GV_SCROLL     "TPS_S_"
#define FONT_NAME     "Consolas"
#define PAT_ENGULF    1
#define PAT_OUTSIDE   2
#define TREND_OK      0
#define TREND_PENDING 1   // history still loading, try again next scan
#define TREND_NODATA  2   // not enough history for the lookbacks
#define MAX_RETRIES   12

struct Hit
  {
   string            symbol;
   ENUM_TIMEFRAMES   tf;
   int               pattern;   // PAT_ENGULF | PAT_OUTSIDE
   bool              bullish;
   datetime          barTime;
   int               trendState; // TREND_OK / TREND_NODATA
   int               phase;      // PHASE_* on the pattern candle
   int               trendDir;   // +1 up, -1 down, 0 no significant trend
   double            tstat;
   bool              aligned;    // pattern agrees with the trend and the phase is allowed
  };

struct TrendInfo
  {
   datetime          barTime;
   int               phase;
   int               trendDir;
   double            tstat;
   double            baz;
  };

//--- state
ENUM_TIMEFRAMES g_tfs[];
Hit             g_hits[];
int             g_symbolCount  = 0;
int             g_pending      = 0;
int             g_retries      = 0;
int             g_timerSeconds = 0;
datetime        g_lastScan     = 0;
bool            g_firstScan    = true;
string          g_lastLog      = "";
string          g_newMsgs[];

//--- scrolling
int             g_scroll       = 0;      // index of the first visible row
int             g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel bounds
int             g_thumbY       = 0;
int             g_slotHit[];             // visible row slot -> index in g_hits
string          g_used[];                // object names in the current layout
bool            g_hover        = false;
long            g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;

//--- trend cache: last computed trend per symbol/TF, keyed "symbol|tf"
string          g_tcKey[];
TrendInfo       g_tcInfo[];

//--- trend engine (TSM v4). Work arrays use a local index j over the
//--- copied closed bars; prefix sums make every rolling window O(1):
//--- sum over (j-n, j] = c[j] - c[j-n].
struct BazPair
  {
   double alphaS;
   double alphaL;
   double emaS[];
   double emaL[];
   double q[];          // (EMA_S - EMA_L) / price std at that bar
   double q1[];         // prefix sum of q
   double q2[];         // prefix sum of q^2
  };

BazPair  g_pairs[];
int      g_bazPairs  = 0;
int      g_needed    = 0;  // first local index with every input valid
int      g_bazQStart = 0;  // first local index with a valid q
int      g_bazNeeded = 0;  // first local index with a valid Baz signal

MqlRates g_rates[];
double   g_price[];      // applied price
double   g_r1[];         // prefix sum of 1-bar log returns
double   g_r2[];         // prefix sum of squared 1-bar log returns
double   g_a1[];         // prefix sum of absolute 1-bar log returns
double   g_ers[];        // smoothed efficiency ratio
double   g_p1[];         // prefix sum of (price - g_pRef)
double   g_p2[];         // prefix sum of (price - g_pRef)^2
double   g_pRef = 0.0;   // price offset for precision in g_p1/g_p2
double   g_raw[];        // lookback return
double   g_tstat[];      // trend t-stat
double   g_baz[];        // smooth response in [-~1,1]
int      g_phase[];      // PHASE_*

//+------------------------------------------------------------------+
int OnInit()
  {
   ArrayResize(g_tfs, 0);
   AddTf(InpM5,  PERIOD_M5);
   AddTf(InpM6,  PERIOD_M6);
   AddTf(InpM10, PERIOD_M10);
   AddTf(InpM12, PERIOD_M12);
   AddTf(InpM15, PERIOD_M15);
   AddTf(InpM20, PERIOD_M20);
   AddTf(InpM30, PERIOD_M30);
   AddTf(InpH1,  PERIOD_H1);

   if(ArraySize(g_tfs) == 0 || (!InpEngulfing && !InpOutside) || (!InpBullish && !InpBearish))
     {
      Print("TrendPatternScanner: enable at least one timeframe, one pattern and one direction.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   if(!InitTrendEngine())
      return(INIT_PARAMETERS_INCORRECT);

   IndicatorSetString(INDICATOR_SHORTNAME, "TrendPatternScanner");

   // mouse events for wheel scrolling; chart scrolling is paused while over the panel
   g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
   g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
   g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);

   // keep the scroll position when a row click switches this chart
   string gv = ScrollGv();
   if(GlobalVariableCheck(gv))
      g_scroll = (int)GlobalVariableGet(gv);

   DrawPanel();
   SetTimer(1);              // first scan almost immediately
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_origMouseScroll);
   ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_origKeyboard);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, g_origWheel);
   if(reason == REASON_REMOVE)
      GlobalVariableDel(ScrollGv());
   ObjectsDeleteAll(0, PREFIX);
   ChartRedraw();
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
   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   Scan();
   DrawPanel();

   // retry quickly while history for some symbols is still downloading
   int normal = MathMax(InpRescanSeconds, 2);
   if(g_pending > 0 && g_retries < MAX_RETRIES)
     {
      g_retries++;
      SetTimer(MathMin(5, normal));
     }
   else
     {
      if(g_pending == 0)
         g_retries = 0;
      SetTimer(normal);
     }
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      bool over = InPanel((int)lparam, (int)dparam);
      if(over != g_hover)
        {
         g_hover = over;
         ChartSetInteger(0, CHART_MOUSE_SCROLL, over ? false : (bool)g_origMouseScroll);
         ChartSetInteger(0, CHART_KEYBOARD_CONTROL, over ? false : (bool)g_origKeyboard);
        }
      return;
     }

   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int x = (int)(short)lparam;
      int y = (int)(short)(lparam >> 16);
      if(InPanel(x, y))
         ScrollBy(dparam > 0 ? -3 : 3);
      return;
     }

   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == PREFIX + "up" || sparam == PREFIX + "down")
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      ChartRedraw();
      ScrollBy(sparam == PREFIX + "up" ? -1 : 1);
      return;
     }
   if(sparam == PREFIX + "track")
     {
      int page = VisibleRows() - 1;
      ScrollBy((int)dparam < g_thumbY ? -page : page);
      return;
     }

   string rowPrefix = PREFIX + "row_";
   if(StringFind(sparam, rowPrefix) != 0)
      return;

   int slot = (int)StringToInteger(StringSubstr(sparam, StringLen(rowPrefix)));
   if(slot < 0 || slot >= ArraySize(g_slotHit))
      return;
   int i = g_slotHit[slot];
   if(i < 0 || i >= ArraySize(g_hits))
      return;

   OpenChart(g_hits[i].symbol, g_hits[i].tf);
  }

//+------------------------------------------------------------------+
// open the symbol/TF in its own chart window; reuse one if it's already open
void OpenChart(const string sym, const ENUM_TIMEFRAMES tf)
  {
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
     {
      if(id != ChartID() && ChartSymbol(id) == sym && ChartPeriod(id) == tf)
        {
         ChartSetInteger(id, CHART_BRING_TO_TOP, true);
         return;
        }
     }

   if(ChartOpen(sym, tf) == 0)
      PrintFormat("TrendPatternScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void Scan()
  {
   ArrayResize(g_hits, 0);
   ArrayResize(g_newMsgs, 0);
   g_pending     = 0;
   g_symbolCount = SymbolsTotal(true);

   MqlRates r[];
   ArraySetAsSeries(r, false);

   for(int s = 0; s < g_symbolCount; s++)
     {
      string sym = SymbolName(s, true);
      if(sym == "")
         continue;

      for(int t = 0; t < ArraySize(g_tfs); t++)
        {
         ENUM_TIMEFRAMES tf = g_tfs[t];

         // bars 1 and 2: r[0] = candle before, r[1] = last closed candle
         if(CopyRates(sym, tf, 1, 2, r) != 2)
           {
            g_pending++;     // history not ready yet, retried on next timer
            continue;
           }

         bool bullish = false;
         int  pat     = DetectPattern(r[0], r[1], bullish);
         if(pat == 0)
            continue;

         TrendInfo ti;
         ZeroMemory(ti);
         int state = TrendAt(sym, tf, r[1].time, ti);
         if(state == TREND_PENDING)
           {
            g_pending++;     // trend history not ready yet, retried on next timer
            continue;
           }

         bool aligned = (state == TREND_OK && ti.trendDir != 0
                         && bullish == (ti.trendDir > 0) && PhaseAllowed(ti.phase));
         if(InpTrendFilter && !aligned && !InpShowCounter)
            continue;

         int n = ArraySize(g_hits);
         ArrayResize(g_hits, n + 1);
         g_hits[n].symbol     = sym;
         g_hits[n].tf         = tf;
         g_hits[n].pattern    = pat;
         g_hits[n].bullish    = bullish;
         g_hits[n].barTime    = r[1].time;
         g_hits[n].trendState = state;
         g_hits[n].phase      = (state == TREND_OK) ? ti.phase : PHASE_NONE;
         g_hits[n].trendDir   = (state == TREND_OK) ? ti.trendDir : 0;
         g_hits[n].tstat      = (state == TREND_OK) ? ti.tstat : 0.0;
         g_hits[n].aligned    = aligned;

         if(Passes(g_hits[n]))
            CheckNew(g_hits[n]);
        }
     }

   SortHits();
   g_lastScan = TimeLocal();
   // stay in silent start-up mode until late-loading history has arrived
   if(g_pending == 0 || g_retries >= MAX_RETRIES)
      g_firstScan = false;

   SendAlerts();
   if(InpPrintToLog)
      PrintHits();
  }

//+------------------------------------------------------------------+
int DetectPattern(const MqlRates &prev, const MqlRates &cur, bool &bullish)
  {
   if(cur.close == cur.open)                 // doji: neither direction
      return(0);

   bullish = cur.close > cur.open;
   if(bullish && !InpBullish)
      return(0);
   if(!bullish && !InpBearish)
      return(0);

   int pat = 0;

   if(InpEngulfing && InpEngulfRule == ENGULF_CLOSE)
     {
      // opposite-colour previous candle, current close beyond its open (the open may gap inside its body)
      if(bullish && prev.close < prev.open && cur.close > prev.open)
         pat |= PAT_ENGULF;

      if(!bullish && prev.close > prev.open && cur.close < prev.open)
         pat |= PAT_ENGULF;
     }

   if(InpEngulfing && InpEngulfRule == ENGULF_BODY)
     {
      if(bullish
         && prev.close < prev.open             // previous candle bearish
         && cur.open  <= prev.close
         && cur.close >= prev.open
         && (cur.open < prev.close || cur.close > prev.open))
         pat |= PAT_ENGULF;

      if(!bullish
         && prev.close > prev.open             // previous candle bullish
         && cur.open  >= prev.close
         && cur.close <= prev.open
         && (cur.open > prev.close || cur.close < prev.open))
         pat |= PAT_ENGULF;
     }

   if(InpOutside
      && cur.high > prev.high
      && cur.low  < prev.low)
      pat |= PAT_OUTSIDE;

   return(pat);
  }

//+------------------------------------------------------------------+
// listed in normal colours and alerted: everything with the filter off,
// otherwise only patterns that agree with the trend
bool Passes(const Hit &h)
  {
   return(!InpTrendFilter || h.aligned);
  }

//+------------------------------------------------------------------+
bool PhaseAllowed(const int ph)
  {
   switch(ph)
     {
      case PHASE_EMERGING: return(InpEmerging);
      case PHASE_HEALTHY:  return(InpHealthy);
      case PHASE_OVEREXT:  return(InpOverext);
      case PHASE_PULLBACK: return(InpPullback);
      case PHASE_REENTRY:  return(InpReentry);
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Trend engine (ported from TSMomentum_v4.mq5)                     |
//+------------------------------------------------------------------+
bool InitTrendEngine()
  {
   if(InpLookback < 3)
     {
      Print("TrendPatternScanner: lookback>=3 required");
      return(false);
     }
   if(InpTrendBars < 0)
     {
      Print("TrendPatternScanner: trend bars must be >= 0");
      return(false);
     }

   if(InpAdaptiveLookback)
     {
      if(InpLookbackMin < 3 || InpLookbackMin > InpLookback || InpLookback > InpLookbackMax)
        {
         Print("TrendPatternScanner: adaptive lookback needs 3 <= min <= lookback <= max");
         return(false);
        }
      if(InpErWindow < 2 || InpErSmooth < 1 || InpErStrong <= 1.0 / MathSqrt((double)InpErWindow))
        {
         Print("TrendPatternScanner: ER window>=2, smooth>=1, and ER strong must exceed 1/sqrt(ER window)");
         return(false);
        }
     }

   int maxLookback = InpAdaptiveLookback ? InpLookbackMax : InpLookback;
   g_needed = maxLookback + 1;
   if(InpAdaptiveLookback)
      g_needed = MathMax(g_needed, InpErWindow + 1);

   int bazShort[], bazLong[];
   int ns = ParseIntCSV(InpBazShort, bazShort);
   int nl = ParseIntCSV(InpBazLong,  bazLong);
   g_bazPairs = 0;
   if(InpUseBazSignal)
     {
      if(ns == 0 || ns != nl)
        {
         Print("TrendPatternScanner: Baz short/long span lists must be non-empty and equal length");
         return(false);
        }
      for(int i = 0; i < ns; i++)
         if(bazShort[i] >= bazLong[i] || bazShort[i] < 1)
           {
            Print("TrendPatternScanner: each Baz short span must be >=1 and < its long span");
            return(false);
           }
      if(InpBazVolWin < 2 || InpBazSmoothWin < 2)
        {
         Print("TrendPatternScanner: Baz vol and smooth windows must be >=2");
         return(false);
        }

      g_bazPairs = ns;
      ArrayResize(g_pairs, ns);
      for(int i = 0; i < ns; i++)
        {
         g_pairs[i].alphaS = 2.0 / (bazShort[i] + 1.0);
         g_pairs[i].alphaL = 2.0 / (bazLong[i] + 1.0);
        }

      // EMAs seeded at local bar 0 need ~3 long spans to forget the
      // seed (residual weight ~e^-6); q also needs a full price window.
      g_bazQStart = MathMax(InpBazVolWin, 3 * MaxIntArray(bazLong));
      g_bazNeeded = g_bazQStart + InpBazSmoothWin;
      g_needed    = MathMax(g_needed, g_bazNeeded);
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| Trend on the pattern candle (shift 1) of sym/tf, as the TSM v4    |
//| panel shows it in closed-bar mode. Cached per closed candle.      |
//+------------------------------------------------------------------+
int TrendAt(const string sym, const ENUM_TIMEFRAMES tf, const datetime barTime, TrendInfo &out)
  {
   string key = sym + "|" + IntegerToString((int)tf);
   int    c   = CacheFind(key);
   if(c >= 0 && g_tcInfo[c].barTime == barTime)
     {
      out = g_tcInfo[c];
      return(TREND_OK);
     }

   // same first bar as a freshly loaded TSM: InpMaxBars + g_needed bars
   // including the forming one, so this many closed bars
   int want = (InpTrendBars > 0) ? InpTrendBars + g_needed - 1 : Bars(sym, tf) - 1;
   int got  = (want > 0) ? CopyRates(sym, tf, 1, want, g_rates) : -1;

   if(got <= 0 || g_rates[got - 1].time != barTime)
      return(TREND_PENDING);           // series still loading or not caught up yet
   if(got < g_needed + 1)
      return(SeriesInfoInteger(sym, tf, SERIES_SYNCHRONIZED) != 0 ? TREND_NODATA : TREND_PENDING);

   ResizeState(got);
   for(int j = 0; j < got; j++)
     {
      g_price[j] = AppliedPrice(g_rates[j]);
      UpdateState(j);

      if(j < g_needed)
        {
         g_raw[j]   = 0.0;
         g_tstat[j] = 0.0;
         g_baz[j]   = 0.0;
         g_phase[j] = PHASE_NONE;
         continue;
        }

      int lb = LookbackAt(j);

      //--- raw lookback return
      double pNow   = g_price[j];
      double pPast  = g_price[j - lb];
      double rawRet = 0.0;
      if(pPast > 0.0)
         rawRet = InpUseLogReturns ? MathLog(pNow / pPast)
                                   : (pNow / pPast - 1.0);
      g_raw[j] = rawRet;

      //--- conviction, trend t-stat, phase
      g_baz[j]   = InpUseBazSignal ? BazSignalAt(j) : 0.0;
      g_tstat[j] = (InpTStatMethod == TSTAT_OLS_LEGACY) ? LegacyTrendTStat(j, lb)
                                                        : ReturnTStat(j, lb);
      g_phase[j] = ComputePhase(j);
     }

   int    last        = got - 1;
   double tstat       = g_tstat[last];
   bool   significant = MathAbs(tstat) >= InpTStatThreshold && MoveBigEnough(g_raw[last]);

   out.barTime  = barTime;
   out.phase    = g_phase[last];
   out.tstat    = tstat;
   out.baz      = g_baz[last];
   out.trendDir = significant ? (tstat > 0.0 ? 1 : -1) : 0;

   if(c < 0)
     {
      c = ArraySize(g_tcKey);
      ArrayResize(g_tcKey, c + 1);
      ArrayResize(g_tcInfo, c + 1);
      g_tcKey[c] = key;
     }
   g_tcInfo[c] = out;
   return(TREND_OK);
  }

//+------------------------------------------------------------------+
int CacheFind(const string key)
  {
   for(int i = 0; i < ArraySize(g_tcKey); i++)
      if(g_tcKey[i] == key)
         return(i);
   return(-1);
  }

//+------------------------------------------------------------------+
double AppliedPrice(const MqlRates &b)
  {
   switch(InpPrice)
     {
      case PRICE_OPEN:     return(b.open);
      case PRICE_HIGH:     return(b.high);
      case PRICE_LOW:      return(b.low);
      case PRICE_MEDIAN:   return((b.high + b.low) / 2.0);
      case PRICE_TYPICAL:  return((b.high + b.low + b.close) / 3.0);
      case PRICE_WEIGHTED: return((b.high + b.low + 2.0 * b.close) / 4.0);
      default:             return(b.close);
     }
  }

//+------------------------------------------------------------------+
//| Keep the work arrays the same length as the copied history.       |
//+------------------------------------------------------------------+
void ResizeState(const int n)
  {
   if(ArraySize(g_price) == n) return;
   ArrayResize(g_price, n, 1000);
   ArrayResize(g_r1,    n, 1000);
   ArrayResize(g_r2,    n, 1000);
   ArrayResize(g_a1,    n, 1000);
   ArrayResize(g_ers,   n, 1000);
   ArrayResize(g_p1,    n, 1000);
   ArrayResize(g_p2,    n, 1000);
   ArrayResize(g_raw,   n, 1000);
   ArrayResize(g_tstat, n, 1000);
   ArrayResize(g_baz,   n, 1000);
   ArrayResize(g_phase, n, 1000);
   for(int p = 0; p < g_bazPairs; p++)
     {
      ArrayResize(g_pairs[p].emaS, n, 1000);
      ArrayResize(g_pairs[p].emaL, n, 1000);
      ArrayResize(g_pairs[p].q,    n, 1000);
      ArrayResize(g_pairs[p].q1,   n, 1000);
      ArrayResize(g_pairs[p].q2,   n, 1000);
     }
  }

//+------------------------------------------------------------------+
//| Sample std of the n values ending at j, from prefix sums.        |
//| Requires j - n >= 0.                                             |
//+------------------------------------------------------------------+
double WindowStd(const double &c1[], const double &c2[], const int j, const int n)
  {
   double s  = c1[j] - c1[j - n];
   double s2 = c2[j] - c2[j - n];
   double var = (s2 - s * s / n) / (n - 1);
   return((var > 0.0) ? MathSqrt(var) : 0.0);
  }

//+------------------------------------------------------------------+
//| Advance all prefix sums / EMAs / q to local bar j.               |
//+------------------------------------------------------------------+
void UpdateState(const int j)
  {
   double p = g_price[j];

   if(j == 0)
     {
      g_pRef = p;
      g_r1[0] = 0.0;
      g_r2[0] = 0.0;
      g_a1[0] = 0.0;
      g_p1[0] = 0.0;
      g_p2[0] = 0.0;
     }
   else
     {
      double prev = g_price[j - 1];
      double r = (p > 0.0 && prev > 0.0) ? MathLog(p / prev) : 0.0;
      double d = p - g_pRef;
      g_r1[j] = g_r1[j - 1] + r;
      g_r2[j] = g_r2[j - 1] + r * r;
      g_a1[j] = g_a1[j - 1] + MathAbs(r);
      g_p1[j] = g_p1[j - 1] + d;
      g_p2[j] = g_p2[j - 1] + d * d;
     }

   // Kaufman efficiency ratio: |net move| / path length over the
   // window, EMA-smoothed so the lookback drifts rather than jumps.
   // Seeded at its random-walk level (1/sqrt(window)).
   if(InpAdaptiveLookback)
     {
      double er0 = 1.0 / MathSqrt((double)InpErWindow);
      if(j < InpErWindow)
         g_ers[j] = er0;
      else
        {
         double path = g_a1[j] - g_a1[j - InpErWindow];
         double er = (path > 1e-15) ? MathAbs(g_r1[j] - g_r1[j - InpErWindow]) / path : 0.0;
         double alpha = 2.0 / (InpErSmooth + 1.0);
         g_ers[j] = alpha * er + (1.0 - alpha) * g_ers[j - 1];
        }
     }

   if(g_bazPairs == 0) return;

   // Baz et al. (2015): q = (EMA_S - EMA_L) / std(price, VolWin),
   // using the price std at this same bar.
   double priceStd = (j >= InpBazVolWin) ? WindowStd(g_p1, g_p2, j, InpBazVolWin) : 0.0;

   for(int k = 0; k < g_bazPairs; k++)
     {
      if(j == 0)
        {
         g_pairs[k].emaS[0] = p;
         g_pairs[k].emaL[0] = p;
        }
      else
        {
         g_pairs[k].emaS[j] = g_pairs[k].alphaS * p + (1.0 - g_pairs[k].alphaS) * g_pairs[k].emaS[j - 1];
         g_pairs[k].emaL[j] = g_pairs[k].alphaL * p + (1.0 - g_pairs[k].alphaL) * g_pairs[k].emaL[j - 1];
        }

      double q = (j >= g_bazQStart && priceStd > 1e-12)
                 ? (g_pairs[k].emaS[j] - g_pairs[k].emaL[j]) / priceStd
                 : 0.0;
      g_pairs[k].q[j]  = q;
      g_pairs[k].q1[j] = ((j > 0) ? g_pairs[k].q1[j - 1] : 0.0) + q;
      g_pairs[k].q2[j] = ((j > 0) ? g_pairs[k].q2[j - 1] : 0.0) + q * q;
     }
  }

//+------------------------------------------------------------------+
//| Lookback in use at local bar j. Adaptive mode maps the smoothed  |
//| efficiency ratio onto [min, max] geometrically:                  |
//|   ER at random-walk level (1/sqrt(window)) -> InpLookback        |
//|   ER rising to InpErStrong (clean trend)    -> InpLookbackMin    |
//|   ER falling to 0 (pure chop)               -> InpLookbackMax    |
//+------------------------------------------------------------------+
int LookbackAt(const int j)
  {
   if(!InpAdaptiveLookback) return(InpLookback);

   double er0 = 1.0 / MathSqrt((double)InpErWindow);
   double ers = g_ers[j];
   double n;
   if(ers >= er0)
     {
      double x = MathMin(1.0, (ers - er0) / (InpErStrong - er0));
      n = InpLookback * MathPow((double)InpLookbackMin / InpLookback, x);
     }
   else
     {
      double x = (er0 - ers) / er0;
      n = InpLookback * MathPow((double)InpLookbackMax / InpLookback, x);
     }
   int lb = (int)MathRound(n);
   if(lb < InpLookbackMin) lb = InpLookbackMin;
   if(lb > InpLookbackMax) lb = InpLookbackMax;
   return(lb);
  }

//+------------------------------------------------------------------+
//| Return-based trend t-stat: mean log return / its standard error  |
//| = lookback log return / (bar return std * sqrt(n)).             |
//+------------------------------------------------------------------+
double ReturnTStat(const int j, const int n)
  {
   double sd = WindowStd(g_r1, g_r2, j, n);
   if(sd < 1e-15) return(0.0);
   return((g_r1[j] - g_r1[j - n]) / (sd * MathSqrt((double)n)));
  }

//+------------------------------------------------------------------+
//| Legacy trend t-stat: OLS of log(price) on time over the lookback.|
//| Inflated (autocorrelated residuals); kept for A/B only. O(n).    |
//+------------------------------------------------------------------+
double LegacyTrendTStat(const int j, const int n)
  {
   if(j < n || n <= 2) return(0.0);

   double sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0;
   for(int k = 0; k < n; k++)
     {
      double price = g_price[j - (n - 1) + k];
      double y = (InpUseLogReturns && price > 0.0) ? MathLog(price) : price;
      double x = (double)k;
      sx += x; sy += y; sxx += x * x; sxy += x * y;
     }
   double dn = (double)n;
   double denom = (dn * sxx - sx * sx);
   if(MathAbs(denom) < 1e-12) return(0.0);

   double slope = (dn * sxy - sx * sy) / denom;
   double intercept = (sy - slope * sx) / dn;

   double sse = 0.0;
   for(int k = 0; k < n; k++)
     {
      double price = g_price[j - (n - 1) + k];
      double y = (InpUseLogReturns && price > 0.0) ? MathLog(price) : price;
      double e = y - (intercept + slope * (double)k);
      sse += e * e;
     }
   double s2 = sse / (dn - 2.0);
   double sxxc = sxx - (sx * sx) / dn;
   if(sxxc < 1e-12 || s2 <= 0.0) return(0.0);
   double seSlope = MathSqrt(s2 / sxxc);
   if(seSlope < 1e-15) return(0.0);

   return(slope / seSlope);
  }

//+------------------------------------------------------------------+
//| Baz et al. smooth response at local bar j, roughly in [-1,1].    |
//| y = q / std(q over SmoothWin); f(y) = y*exp(-y^2/4)/0.89;        |
//| averaged across the EMA pairs.                                   |
//+------------------------------------------------------------------+
double BazSignalAt(const int j)
  {
   if(j < g_bazNeeded) return(0.0);

   double accum = 0.0; int used = 0;
   for(int p = 0; p < g_bazPairs; p++)
     {
      double sd = WindowStd(g_pairs[p].q1, g_pairs[p].q2, j, InpBazSmoothWin);
      if(sd < 1e-12) continue;
      double y = g_pairs[p].q[j] / sd;
      // response function: dampens weak, saturates strong
      accum += y * MathExp(-(y * y) / 4.0) / 0.89;
      used++;
     }

   if(used == 0) return(0.0);
   double sig = accum / used;
   if(sig > 1.0)  sig = 1.0;
   if(sig < -1.0) sig = -1.0;
   return(sig);
  }

//+------------------------------------------------------------------+
bool MoveBigEnough(const double rawRet)
  {
   return(InpMinMovePct <= 0.0 || MathAbs(rawRet) * 100.0 >= InpMinMovePct);
  }

//+------------------------------------------------------------------+
//| Phase engine. Uses t-stat / raw return / Baz at bar j plus the   |
//| phase history at earlier bars (computed sequentially).           |
//+------------------------------------------------------------------+
int ComputePhase(const int j)
  {
   double tstat  = g_tstat[j];
   double rawRet = g_raw[j];
   double conv   = InpUseBazSignal ? g_baz[j]
                                   : ((rawRet > 0.0) ? 1.0 : (rawRet < 0.0 ? -1.0 : 0.0));

   bool tSig        = (MathAbs(tstat) >= InpTStatThreshold);
   bool significant = (tSig && MoveBigEnough(rawRet));

   int prev = (j > 0) ? g_phase[j - 1] : PHASE_NONE;

   //--- trend not significant -> NONE, via a short BREAKING DOWN window
   if(!significant)
     {
      bool wasActive = (prev == PHASE_EMERGING || prev == PHASE_HEALTHY ||
                        prev == PHASE_OVEREXT  || prev == PHASE_PULLBACK ||
                        prev == PHASE_REENTRY);
      if(wasActive)
         return(PHASE_BREAKDOWN);
      if(prev == PHASE_BREAKDOWN)
        {
         int run = 0;
         for(int k = 1; k <= InpBreakdownBars && j - k >= 0; k++)
           {
            if(g_phase[j - k] == PHASE_BREAKDOWN) run++;
            else break;
           }
         if(run < InpBreakdownBars)
            return(PHASE_BREAKDOWN);
        }
      return(PHASE_NONE);
     }

   int trendDir = (tstat > 0.0) ? 1 : -1;
   int convDir  = (conv >  InpBazDeadZone) ?  1 :
                  (conv < -InpBazDeadZone) ? -1 : 0;

   //--- pullback: conviction clearly against the trend
   if(convDir != 0 && convDir != trendDir)
      return(PHASE_PULLBACK);

   //--- re-entry: conviction back with the trend right after a pullback
   if(InpUseBazSignal)
     {
      if(prev == PHASE_PULLBACK && convDir == trendDir)
         return(PHASE_REENTRY);
      if(prev == PHASE_REENTRY)
        {
         int run = 0;
         for(int k = 1; k <= InpReentryWindow + 1 && j - k >= 0; k++)
           {
            if(g_phase[j - k] == PHASE_REENTRY) run++;
            else break;
           }
         if(run < InpReentryWindow)
            return(PHASE_REENTRY);
        }
     }

   //--- emerging vs established
   if(MathAbs(tstat) < InpHealthyTStat)
      return(PHASE_EMERGING);

   //--- overextended: conviction peaked high and is fading, price not turned
   if(InpUseBazSignal)
     {
      double peak = MathAbs(conv);
      for(int k = 1; k <= InpPeakWindow && j - k >= 0; k++)
        {
         double b = g_baz[j - k];
         int bd = (b > 0.0) ? 1 : (b < 0.0 ? -1 : 0);
         if(bd == trendDir)
            peak = MathMax(peak, MathAbs(b));
        }
      if(peak >= InpPeakLevel && MathAbs(conv) <= peak - InpFadeAmount)
         return(PHASE_OVEREXT);
     }

   return(PHASE_HEALTHY);
  }

//+------------------------------------------------------------------+
int ParseIntCSV(const string src, int &out[])
  {
   string tmp[];
   int n = StringSplit(src, ',', tmp);
   ArrayResize(out, 0);
   int count = 0;
   for(int i = 0; i < n; i++)
     {
      string s = tmp[i];
      StringTrimLeft(s); StringTrimRight(s);
      if(StringLen(s) == 0) continue;
      ArrayResize(out, count + 1);
      out[count] = (int)StringToInteger(s);
      count++;
     }
   return(count);
  }

//+------------------------------------------------------------------+
int MaxIntArray(const int &arr[])
  {
   int n = ArraySize(arr);
   if(n == 0) return(1);
   int mx = arr[0];
   for(int i = 1; i < n; i++) if(arr[i] > mx) mx = arr[i];
   return(mx);
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last bar alerted, so reloading or switching charts never repeats. |
//+------------------------------------------------------------------+
void CheckNew(const Hit &h)
  {
   if(!InpAlerts && !InpPush)
      return;

   string gv     = GV_PREFIX + h.symbol + "_" + IntegerToString((int)h.tf);
   bool   exists = GlobalVariableCheck(gv);
   if(exists && (datetime)GlobalVariableGet(gv) >= h.barTime)
      return;

   GlobalVariableSet(gv, (double)h.barTime);

   // very first run on this terminal: remember silently, don't flood alerts
   if(g_firstScan && !exists)
      return;

   int n = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   g_newMsgs[n] = TfName(h.tf) + " " + h.symbol + " " + PatternName(h) + " | " + TrendText(h);
  }

//+------------------------------------------------------------------+
void SendAlerts()
  {
   int n = ArraySize(g_newMsgs);
   if(n == 0)
      return;

   if(InpAlerts)
      for(int i = 0; i < n; i++)
         Alert("Trend pattern: ", g_newMsgs[i]);

   if(InpPush)
     {
      // one combined push (MT5 limits push rate; max 255 chars)
      string msg = "Trend pattern: ";
      for(int i = 0; i < n; i++)
         msg += (i > 0 ? ", " : "") + g_newMsgs[i];
      if(StringLen(msg) > 255)
         msg = StringSubstr(msg, 0, 252) + "...";
      SendNotification(msg);
     }
  }

//+------------------------------------------------------------------+
void PrintHits()
  {
   string text = "";
   for(int i = 0; i < ArraySize(g_hits); i++)
      text += RowText(g_hits[i], false) + "\n";   // "ago" excluded so the log only prints on real changes

   if(text == g_lastLog)
      return;
   g_lastLog = text;

   PrintFormat("TrendPatternScanner: %d pattern(s) found on last closed candle", ArraySize(g_hits));
   for(int i = 0; i < ArraySize(g_hits); i++)
      Print("  ", RowText(g_hits[i]), Passes(g_hits[i]) ? "" : "  (filtered)");
  }

//+------------------------------------------------------------------+
//| Panel                                                            |
//+------------------------------------------------------------------+
// objects are updated in place (never deleted and recreated) so scrolling doesn't flicker
void DrawPanel()
  {
   ArrayResize(g_used, 0);

   int  total  = ArraySize(g_hits);
   int  visible = VisibleRows();
   bool scroll  = total > visible;
   int  shown   = scroll ? visible : total;
   int  first   = scroll ? MathMax(0, MathMin(g_scroll, total - visible)) : 0;
   if(g_lastScan != 0)        // keep a restored position until the first scan has run
      g_scroll = first;

   int bulls = 0, bears = 0, filtered = 0;
   for(int i = 0; i < total; i++)
     {
      if(!Passes(g_hits[i]))
         filtered++;
      else if(g_hits[i].bullish)
         bulls++;
      else
         bears++;
     }

   string lines[];
   color  colors[];
   string names[];

   string header = StringFormat("TREND PATTERNS  |  %d sym x %d TF  |  %d bull  %d bear",
                                g_symbolCount, ArraySize(g_tfs), bulls, bears);
   if(filtered > 0)
      header += StringFormat("  |  %d filtered", filtered);
   string info;
   if(g_lastScan == 0)
      info = "Scanning...";
   else
      info = "Scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
             + (g_pending > 0 ? StringFormat("  |  loading: %d", g_pending) : "")
             + (InpTrendFilter ? "" : "  |  filter off")
             + "  |  click a row to open";

   PushLine(lines, colors, names, header, InpHeaderColor, PREFIX + "hdr");
   PushLine(lines, colors, names, info, InpInfoColor, PREFIX + "info");
   PushLine(lines, colors, names, StringFormat("%-4s %-10s %-15s %-9s %-8s %s", "TF", "Symbol", "Pattern", "Time", "Ago", "Trend"),
            InpInfoColor, PREFIX + "cols");

   if(g_lastScan != 0 && bulls + bears == 0)
      PushLine(lines, colors, names,
               InpTrendFilter ? "No trend-aligned engulfing / outside bars right now." : "No engulfing / outside bars right now.",
               InpInfoColor, PREFIX + "none");

   // rows are named by screen slot, so scrolling only changes their text and colour
   int listStart = ArraySize(lines);
   ArrayResize(g_slotHit, shown);
   for(int k = 0; k < shown; k++)
     {
      g_slotHit[k] = first + k;
      PushLine(lines, colors, names, RowText(g_hits[first + k]), RowColor(g_hits[first + k]), PREFIX + "row_" + IntegerToString(k));
     }

   if(scroll)
      PushLine(lines, colors, names,
               StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + shown, total),
               InpInfoColor, PREFIX + "foot");

   // measure text to size the panel (all rows, so the width doesn't jump while scrolling)
   TextSetFont(FONT_NAME, -InpFontSize * 10);
   int  maxW = 0, lineH = 0;
   uint w, h;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      TextGetSize(lines[i], w, h);
      maxW  = MathMax(maxW, (int)w);
      lineH = MathMax(lineH, (int)h);
     }
   for(int i = 0; i < total; i++)
     {
      TextGetSize(RowText(g_hits[i]), w, h);
      maxW = MathMax(maxW, (int)w);
     }
   if(lineH <= 0)
      lineH = InpFontSize * 2;
   lineH += 4;

   int pad    = 8;
   int sbW    = scroll ? lineH : 0;
   int width  = maxW + pad * 2 + 10 + (scroll ? sbW + 6 : 0);
   int height = ArraySize(lines) * lineH + pad * 2;

   g_px1 = InpX;
   g_py1 = InpY;
   g_px2 = InpX + width;
   g_py2 = InpY + height;
   CreateRect(PREFIX + "bg", InpX, InpY, width, height, InpBgColor, InpBorderColor, 0);

   int y = InpY + pad;
   for(int i = 0; i < ArraySize(lines); i++)
     {
      int    slot    = i - listStart;
      bool   isRow   = slot >= 0 && slot < shown;
      string tooltip = isRow ? "Click to open " + g_hits[g_slotHit[slot]].symbol + " " + TfName(g_hits[g_slotHit[slot]].tf) : "";
      CreateLabel(names[i], InpX + pad, y, lines[i], colors[i], tooltip);
      y += lineH;
     }

   // scrollbar: up button, track with thumb, down button
   if(scroll)
     {
      int sbX    = InpX + width - pad - sbW;
      int listY  = InpY + pad + listStart * lineH;
      int listH  = shown * lineH;
      int trackY = listY + sbW;
      int trackH = listH - 2 * sbW;
      int thumbH = MathMax(10, trackH * visible / total);
      g_thumbY   = trackY + (trackH - thumbH) * first / (total - visible);

      CreateRect(PREFIX + "track", sbX, trackY, sbW, trackH, InpTrackColor, InpTrackColor, 1);
      CreateRect(PREFIX + "thumb", sbX + 2, g_thumbY, sbW - 4, thumbH, InpThumbColor, InpThumbColor, 2);
      CreateButton(PREFIX + "up",   sbX, listY, sbW, sbW, ShortToString(0x25B2));
      CreateButton(PREFIX + "down", sbX, listY + listH - sbW, sbW, sbW, ShortToString(0x25BC));
     }

   // remove objects not used in this layout (e.g. scrollbar when the list got short)
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, PREFIX) == 0 && !IsUsed(name))
         ObjectDelete(0, name);
     }

   ChartRedraw();
  }

//+------------------------------------------------------------------+
// create the object only if missing and mark it as part of the current layout
void EnsureObject(const string name, const ENUM_OBJECT type)
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, type, 0, 0, 0);

   int n = ArraySize(g_used);
   ArrayResize(g_used, n + 1);
   g_used[n] = name;
  }

//+------------------------------------------------------------------+
bool IsUsed(const string name)
  {
   for(int i = 0; i < ArraySize(g_used); i++)
      if(g_used[i] == name)
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
void PushLine(string &lines[], color &colors[], string &names[], const string text, const color clr, const string name)
  {
   int n = ArraySize(lines);
   ArrayResize(lines, n + 1);
   ArrayResize(colors, n + 1);
   ArrayResize(names, n + 1);
   lines[n]  = text;
   colors[n] = clr;
   names[n]  = name;
  }

//+------------------------------------------------------------------+
void CreateRect(const string name, int x, int y, int w, int h, const color bg, const color border, const int zorder)
  {
   EnsureObject(name, OBJ_RECTANGLE_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, border);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
  }

//+------------------------------------------------------------------+
void CreateButton(const string name, int x, int y, int w, int h, const string text)
  {
   EnsureObject(name, OBJ_BUTTON);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, MathMax(6, InpFontSize - 2));
   ObjectSetInteger(0, name, OBJPROP_COLOR, InpInfoColor);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, InpTrackColor);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, InpBorderColor);
   ObjectSetInteger(0, name, OBJPROP_STATE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 2);
  }

//+------------------------------------------------------------------+
void CreateLabel(const string name, int x, int y, const string text, const color clr, const string tooltip)
  {
   EnsureObject(name, OBJ_LABEL);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, FONT_NAME);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 1);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tooltip == "" ? "\n" : tooltip);
  }

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
void AddTf(const bool on, const ENUM_TIMEFRAMES tf)
  {
   if(!on)
      return;
   int n = ArraySize(g_tfs);
   ArrayResize(g_tfs, n + 1);
   g_tfs[n] = tf;
  }

//+------------------------------------------------------------------+
int VisibleRows()
  {
   return(MathMax(5, InpVisibleRows));
  }

//+------------------------------------------------------------------+
void ScrollBy(const int delta)
  {
   int maxScroll = MathMax(0, ArraySize(g_hits) - VisibleRows());
   int s = MathMax(0, MathMin(maxScroll, g_scroll + delta));
   if(s == g_scroll)
      return;
   g_scroll = s;

   string gv = ScrollGv();
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, g_scroll);

   DrawPanel();
  }

//+------------------------------------------------------------------+
bool InPanel(const int x, const int y)
  {
   return(x >= g_px1 && x <= g_px2 && y >= g_py1 && y <= g_py2);
  }

//+------------------------------------------------------------------+
string ScrollGv()
  {
   return(GV_SCROLL + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
void SetTimer(const int seconds)
  {
   if(seconds == g_timerSeconds)
      return;
   EventKillTimer();
   EventSetTimer(seconds);
   g_timerSeconds = seconds;
  }

//+------------------------------------------------------------------+
// trend-aligned first, then newest pattern (by candle close time), then lower timeframe, then symbol A-Z
void SortHits()
  {
   int n = ArraySize(g_hits);
   for(int i = 1; i < n; i++)
     {
      Hit key = g_hits[i];
      int j = i - 1;
      while(j >= 0 && HitLess(key, g_hits[j]))
        {
         g_hits[j + 1] = g_hits[j];
         j--;
        }
      g_hits[j + 1] = key;
     }
  }

//+------------------------------------------------------------------+
bool HitLess(const Hit &a, const Hit &b)
  {
   bool ka = Passes(a), kb = Passes(b);
   if(ka != kb)
      return(ka);
   int      pa = PeriodSeconds(a.tf), pb = PeriodSeconds(b.tf);
   datetime ca = a.barTime + pa,      cb = b.barTime + pb;
   if(ca != cb)
      return(ca > cb);
   if(pa != pb)
      return(pa < pb);
   return(StringCompare(a.symbol, b.symbol) < 0);
  }

//+------------------------------------------------------------------+
// time sits before the trend so it stays visible on narrow charts
string RowText(const Hit &h, const bool withAgo = true)
  {
   string row = StringFormat("%-4s %-10s %-15s %-9s", TfName(h.tf), h.symbol, PatternName(h), CandleTime(h.barTime));
   if(withAgo)
      row += " " + StringFormat("%-8s", AgoText(h));   // fixed width keeps the panel steady
   return(row + " " + TrendText(h));
  }

//+------------------------------------------------------------------+
// candle open time in server time, e.g. "Fri 23:40" (M5 to H1 patterns are always recent)
string CandleTime(const datetime t)
  {
   static const string days[] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return(StringFormat("%s %02d:%02d", days[dt.day_of_week], dt.hour, dt.min));
  }

//+------------------------------------------------------------------+
// time since the pattern candle closed, in broker server time
string AgoText(const Hit &h)
  {
   long secs = (long)(TimeTradeServer() - (h.barTime + PeriodSeconds(h.tf)));
   if(secs < 60)
      return("just now");

   int mins = (int)(secs / 60);
   if(mins < 60)
      return(StringFormat("%dm", mins));

   int hours = mins / 60;
   if(hours < 24)
      return(StringFormat("%dh %dm", hours, mins % 60));

   return(StringFormat("%dd %dh", hours / 24, hours % 24));
  }

//+------------------------------------------------------------------+
color RowColor(const Hit &h)
  {
   if(!Passes(h))
      return(InpCounterColor);
   bool both = h.pattern == (PAT_ENGULF | PAT_OUTSIDE);
   if(h.bullish)
      return(both ? InpBullBothColor : InpBullColor);
   return(both ? InpBearBothColor : InpBearColor);
  }

//+------------------------------------------------------------------+
string PatternName(const Hit &h)
  {
   string dir = h.bullish ? "Bull " : "Bear ";
   if(h.pattern == (PAT_ENGULF | PAT_OUTSIDE))
      return(dir + "Engulf+Out");
   return(dir + (h.pattern == PAT_ENGULF ? "Engulfing" : "Outside"));
  }

//+------------------------------------------------------------------+
// e.g. "HEALTHY UP t+2.71"; ASCII UP/DN keeps the Consolas columns aligned
string TrendText(const Hit &h)
  {
   if(h.trendState == TREND_NODATA)
      return("not enough history");
   string s = PhaseName(h.phase);
   if(h.trendDir != 0)
      s += (h.trendDir > 0 ? " UP" : " DN");
   return(s + StringFormat(" t%+.2f", h.tstat));
  }

//+------------------------------------------------------------------+
string PhaseName(const int ph)
  {
   switch(ph)
     {
      case PHASE_EMERGING:  return("EMERGING");
      case PHASE_HEALTHY:   return("HEALTHY");
      case PHASE_OVEREXT:   return("OVEREXT");
      case PHASE_PULLBACK:  return("PULLBACK");
      case PHASE_REENTRY:   return("RE-ENTRY");
      case PHASE_BREAKDOWN: return("BREAKDOWN");
      default:              return("NO TREND");
     }
  }

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));   // "PERIOD_M15" -> "M15"
  }
//+------------------------------------------------------------------+
