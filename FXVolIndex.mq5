//+------------------------------------------------------------------+
//|                                                  FXVolIndex.mq5   |
//|   FX Volatility Index: one VIX-style volatility reading for the   |
//|   whole FX market from the 28 major and minor pairs, shown as a   |
//|   chart panel in words (Galib's spec of 5 Nov 2026, built as a    |
//|   dashboard). The pairs are inputs only: the panel names          |
//|   currencies, never pairs.                                        |
//|    - chip: the last hour against normal for this time of day      |
//|      (VERY QUIET .. EXTREME) and where it is heading (heating up, |
//|      cooling, settling, waking up)                                |
//|    - a line on how broad the move is, naming the currency when    |
//|      one drives it                                                |
//|    - the last 12 hours as small bars                              |
//|    - today so far, this week (5-day vs 20-day vol) and this year  |
//|      (the 20-day vol's percentile)                                |
//|   Exact figures are in the tooltips. Every number is realized     |
//|   volatility (Rogers-Satchell variance of bid bars), not implied. |
//|   Insight only: no alerts, signals or trades. Object prefix FXV_. |
//|   Since 1.01 it publishes Today for SmaEngulfScanner's busy-day   |
//|   alerts: terminal global variables FXV_TODAY (-1 = no reading)   |
//|   and FXV_TIME (local time, written every second); since 1.02     |
//|   also the strip's finished hours (FXV_HN, FXV_H<i>, FXV_HT<i>)   |
//|   and FXV_UPTO, so the scanner can stop after a quiet hour.       |
//|   Design notes: docs/FXVolIndex.md. The rules have a JavaScript   |
//|   copy in research/fxvol_test/fxv_rules.js: change both.          |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.02"
#property description "FX volatility for the whole market, from the 28 major and minor pairs, in words."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_FXV_AGG
  {
   FXV_AGG_MEAN   = 0,   // Mean
   FXV_AGG_RMS    = 1,   // RMS
   FXV_AGG_MEDIAN = 2    // Median
  };
enum ENUM_FXV_BASE
  {
   FXV_BASE_MEDIAN = 0,  // Median of the days (news days don't lift it)
   FXV_BASE_MEAN   = 1   // Mean of the days (the spec's)
  };

input group "Symbols"
input string           InpSymbolPrefix       = "";            // Broker prefix added to every pair
input string           InpSymbolSuffix       = "";            // Broker suffix, e.g. .r (common ones are found anyway)
input string           InpSymbolMap          = "";            // Broker names it can't find, e.g. NZDCHF=NZDCHF.pro
input group "Display"
input ENUM_BASE_CORNER InpCorner             = CORNER_RIGHT_UPPER; // Panel corner
input int              InpX                  = 10;            // Gap from the chart's side (px)
input int              InpY                  = 20;            // Gap from the chart's top / bottom (px)
input int              InpFontSize           = 9;             // Font size
input color            InpBgColor            = C'17,19,26';   // Panel background
input color            InpAccentColor        = C'86,156,255'; // Accent (title bar)
input group "Intraday"
input ENUM_TIMEFRAMES  InpBaseTF             = PERIOD_M5;     // Bar size for the intraday maths
input int              InpIntradayWindowBars = 12;            // Rolling window (12 x M5 = 1 hour)
input int              InpSeasonalDays       = 20;            // Days in the time-of-day baseline
input int              InpMinBaselineDays    = 10;            // Minimum valid days per slot
input double           InpHolidayCutoff      = 0.3;           // Thin day (left out) below this x the median day
input ENUM_FXV_BASE    InpBaselineMethod     = FXV_BASE_MEDIAN; // Baseline: the days' median or mean
input double           InpRatioCap           = 5.0;           // Max per-pair ratio
input int              InpSmoothIntraday     = 3;             // EMA period (1 = off)
input group "Daily"
input int              InpDailyLongDays      = 20;            // Long window for daily vol (days)
input int              InpDailyShortDays     = 5;             // Short window for daily vol (days)
input ENUM_FXV_AGG     InpDailyAggMethod     = FXV_AGG_MEAN;  // Across pairs: Mean, RMS or Median
input int              InpPercentileDays     = 250;           // History for the percentile (days)
input bool             InpSkipSundayBars     = true;          // Ignore short Sunday (weekend) D1 bars
input group "State"
input int              InpIntradaySlopeBars  = 3;             // Lookback for the hour's direction (bars)
input int              InpDailySlopeDays     = 3;             // Lookback for the week's direction (days)
input double           InpSlopeDeadband      = 0.05;          // Direction kept while the change is smaller
input double           InpBreadthThreshold   = 1.25;          // A pair is busy from this ratio
input group "Words"
input double           InpVeryQuietBelow     = 0.5;           // VERY QUIET below this ratio
input double           InpQuietBelow         = 0.75;          // QUIET below this ratio
input double           InpBusyFrom           = 1.25;          // BUSY from this ratio
input double           InpVeryBusyFrom       = 1.75;          // VERY BUSY from this ratio
input double           InpExtremeFrom        = 2.5;           // EXTREME from this ratio
input double           InpWordHysteresis     = 0.05;          // A word changes only this far past its boundary
input double           InpBroadShare         = 0.6;           // Broad move: this share of pairs busy
input int              InpLeadPairs          = 5;             // A currency leads with this many busy pairs (of 7)
input group "Engine"
input bool             InpIncludeFormingBar  = false;         // Use the forming bar (repaints)
input int              InpTimerSeconds       = 5;             // Retry every N seconds while loading
input bool             InpDebugLog           = false;         // Print each bar's reading to the Experts log
input group "Colors"
input color            InpColorExpAccel      = C'240,84,84';  // Heating up (above normal, rising)
input color            InpColorExpFade       = C'245,166,35'; // Cooling (above normal, falling)
input color            InpColorContract      = C'86,156,255'; // Settling (below normal, falling)
input color            InpColorBuild         = C'38,190,170'; // Waking up (below normal, rising)

#include <IndexSessions.mqh>       // Trim, Upper, SuffixOk, DayStart

#define FXV_PAIRS      28
#define FXV_CCYS       8
#define NA             -1.0      // no reading (ratios and vols are >= 0)
#define HIST_HOURS     14        // hours of open slots kept for the strip, the EMA and the slope
#define STRIP_BARS     12
#define GRID_DAYS      36        // calendar days of bars on the grid: 20 weekdays of baseline + slack
#define WALK_DAYS      5         // the history walks back at most this many days of slots
#define LOAD_TIMEOUT   60        // s; after this, run on the pairs that did load
#define FIRST_GRACE    5         // s into a new bar before recalculating
#define LATE_RECHECK   60        // s into the bar for a second pass (late crosses)
#define TODAY_MIN_HRS  2         // hours of today's bars before "today" is judged
#define DAILY_EXTRA    40        // dates beyond the percentile window, for the week's direction
#define GV_TODAY       "FXV_TODAY" // 1.01: Today for SmaEngulfScanner, -1 = no reading
#define GV_TIME        "FXV_TIME"  // ...and its heartbeat, local time (SmaEngulfScanner's list convention)
#define GV_UPTO        "FXV_UPTO"  // 1.02: GMT end of the last bar the readings include, 0 = none
#define GV_HOURS       "FXV_HN"    // 1.02: finished hours published (FXV_H0 .. FXV_H<n-1>)
#define GV_HOUR        "FXV_H"     // 1.02: + i: hour i's reading (the strip bar), newest first
#define GV_HOURT       "FXV_HT"    // 1.02: + i: that hour's start, GMT

#define MODE_NODATA    0
#define MODE_LOADING   1
#define MODE_LIVE      2
#define MODE_OPENING   3
#define MODE_CLOSED    4

#define FONT_MONO      "Consolas"
#define FONT_BOLD      "Consolas Bold"
#define CLR_TEXT       C'226,229,237'
#define CLR_MUTED      C'128,134,152'
#define CLR_DIM        C'82,86,102'
#define CLR_WARN       C'245,166,35'
#define CLR_NEG        C'240,84,84'
#define CLR_NEUTRAL    C'150,155,168'
#define CLR_QUIET      C'110,150,210'
#define CLR_QUIET_BAR  C'80,112,160'
#define CONTENT_CHARS  46.0
#define LABEL_CHARS    11.0

//--- one pair
struct FxvPair
  {
   string            name;      // EURUSD
   string            forced;    // broker name from InpSymbolMap
   string            sym;       // broker symbol in use, "" = not found
   bool              found;
   bool              m5ok;      // intraday bars on the grid
   bool              d1ok;      // enough completed D1 bars
   double            rs[];      // Rogers-Satchell variance per grid slot (0 = no bar)
   uchar             has[];     // 1 = a bar in that slot
   double            pre[];     // prefix sums of rs, size g_N + 1
   int               bday;      // day the baseline days are for, -1 = none
   int               vdays[];   // ... the valid baseline days (day numbers)
   int               nvd;
   int               dDay[];    // completed D1 bars: day numbers
   double            dRs[];     // ... and their variance
  };

string   g_pairName[FXV_PAIRS] =
  {
   "EURUSD", "GBPUSD", "AUDUSD", "NZDUSD", "USDJPY", "USDCHF", "USDCAD",
   "EURGBP", "EURJPY", "EURCHF", "EURAUD", "EURNZD", "EURCAD",
   "GBPJPY", "GBPCHF", "GBPAUD", "GBPNZD", "GBPCAD",
   "AUDJPY", "AUDCHF", "AUDNZD", "AUDCAD",
   "NZDJPY", "NZDCHF", "NZDCAD",
   "CADJPY", "CADCHF",
   "CHFJPY"
  };
string   g_ccy[FXV_CCYS] = {"USD", "EUR", "GBP", "JPY", "AUD", "NZD", "CAD", "CHF"};
string   g_levelWord[6]  = {"VERY QUIET", "QUIET", "NORMAL", "BUSY", "VERY BUSY", "EXTREME"};
string   g_statePhrase[4] = {"heating up", "cooling", "settling", "waking up"};

FxvPair  g_p[FXV_PAIRS];
string   g_prefix   = "FXV_";
string   g_bkName[];             // broker symbols, for the name scan at start-up
string   g_bkUpper[];

//--- settings checked once
ENUM_TIMEFRAMES g_tf = PERIOD_M5;
int      g_sec = 300, g_perDay = 288, g_perHour = 12;
int      g_W = 12, g_SD = 20, g_minB = 10, g_smooth = 3, g_slope = 3;
int      g_dLongN = 20, g_dShortN = 5, g_dPctN = 250, g_dSlope = 3;

//--- grid
datetime g_T0   = 0;             // first slot (a day start)
int      g_N    = 0;             // slots
int      g_last = -1;            // latest slot read (closed, or forming with InpIncludeFormingBar)
uchar    g_open[];               // 1 = market open in that slot (half the pairs or more have a bar)

//--- state
int      g_mode      = MODE_LOADING;
int      g_nFound    = 0;        // pairs found at this broker
int      g_nM5       = 0;        // ... with intraday bars
int      g_nD1       = 0;        // ... with D1 bars
int      g_tick      = 0;
long     g_calcSlot  = -1;       // bar (slot number) of the last calculation
bool     g_recheck   = false;
datetime g_initTime  = 0;
bool     g_timed     = false;    // first live calculation timed and logged
datetime g_dbgSlot   = 0;
bool     g_negWarned = false;

//--- intraday history: valid open slots, oldest first
int      g_hN = 0;
int      g_hSlot[];
double   g_hRaw[], g_hSm[];
int      g_hDir[], g_hLv[], g_hSt[];
double   g_hPR[];                // per pair and slot: ratio, [p * H + i], NA = none

//--- the reading now (the newest valid slot)
int      g_kNow   = -1;
double   g_raw    = NA, g_x = NA, g_xLag = NA;
int      g_dir    = 0, g_lv = 2, g_st = 0;
int      g_ready  = 0;           // pairs with a reading
int      g_busy   = 0;           // ... busy
double   g_pRatio[FXV_PAIRS];    // smoothed ratio per pair, NA = none
int      g_pBusy[FXV_PAIRS];     // 1 busy, 0 not, -1 no reading
int      g_ccyBusy[FXV_CCYS], g_ccyN[FXV_CCYS];
double   g_ccyMed[FXV_CCYS];
string   g_lead1 = "", g_lead2 = "";
double   g_today  = NA;
int      g_todayN = 0;
bool     g_todayEarly = false;
int      g_stripN = 0;
double   g_stripVal[STRIP_BARS];
int      g_stripLv[STRIP_BARS];
datetime g_stripHour[STRIP_BARS];

//--- daily
bool     g_dOk      = false;
datetime g_dCalcDay = 0;
double   g_dLong = NA, g_dShort = NA, g_dPct = NA, g_dRatio = NA, g_dRatioLag = NA;
int      g_dState = 0, g_dSeries = 0;
datetime g_dDate  = 0;

//--- font metrics (measured each draw: fits any font size / display scaling)
double   g_cw  = 9.0;
int      g_lh  = 17, g_lhs = 14;
int      g_fsS = 10;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   IndicatorSetString(INDICATOR_SHORTNAME, "FX Volatility");

   CheckSettings();
   LoadBrokerSymbols();
   ResolvePairs();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);

   g_initTime = TimeLocal();
   EventSetTimer(1);
   Recalc();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[],
                const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
  {
   return(rates_total);
  }
//+------------------------------------------------------------------+
//| Recalculate once per bar: FIRST_GRACE s after it starts and again |
//| LATE_RECHECK s in (crosses that tick late). Every InpTimerSeconds |
//| while loading, or with the forming bar in use.                    |
//+------------------------------------------------------------------+
void OnTimer()
  {
   datetime now  = TimeTradeServer();
   long     slot = (long)now / g_sec;
   int      into = (int)((long)now % g_sec);
   bool     due  = false;
   if(g_mode == MODE_LOADING || g_mode == MODE_NODATA || InpIncludeFormingBar || !g_dOk)
      due = (++g_tick >= MathMax(1, InpTimerSeconds));
   if(slot != g_calcSlot && into >= FIRST_GRACE)
     {
      due = true;
      g_recheck = true;
     }
   else
      if(g_recheck && slot == g_calcSlot && into >= MathMin(LATE_RECHECK, g_sec / 2))
        {
         due = true;
         g_recheck = false;
        }
   if(due)
      Recalc();
   Publish();
  }
//+------------------------------------------------------------------+
//| For SmaEngulfScanner's busy days, every second (1.01): Today, and  |
//| since 1.02 the finished hours of the Last 12h strip, newest first  |
//| (FXV_H<i> the bar's reading, FXV_HT<i> its hour's start in GMT,    |
//| FXV_HN how many), and FXV_UPTO, the GMT end of the last bar read.  |
//| The scanner alerts after London while Today is above its level,   |
//| and stops for the day after an hour at or below it. Temporary     |
//| global variables, gone when the terminal closes; a removed panel  |
//| stops the heartbeat (FXV_TIME, written last), which the scanner   |
//| notices.                                                          |
//+------------------------------------------------------------------+
void SetGv(const string name, const double v)
  {
   if(!GlobalVariableCheck(name))
      GlobalVariableTemp(name);
   GlobalVariableSet(name, v);
  }
//+------------------------------------------------------------------+
void Publish()
  {
   bool live = (g_mode == MODE_LIVE);
   long off  = (long)TimeTradeServer() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);            // the server's offset from GMT, whole quarter hours
   long upto = live ? (long)SlotTime(g_kNow) + g_sec : 0; // server time
   SetGv(GV_TODAY, (live && !g_todayEarly && g_today >= 0.0) ? g_today : NA);
   SetGv(GV_UPTO, live ? (double)(upto - off) : 0.0);
   int n = 0;
   for(int i = 0; live && i < g_stripN; i++)
      if((long)g_stripHour[i] + 3600 <= upto)             // finished hours only
        {
         SetGv(GV_HOUR + IntegerToString(n), g_stripVal[i]);
         SetGv(GV_HOURT + IntegerToString(n), (double)((long)g_stripHour[i] - off));
         n++;
        }
   SetGv(GV_HOURS, n);
   SetGv(GV_TIME, (double)TimeLocal());
  }
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
      DrawPanel();                         // keep it in its corner
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix + "bg")
      DrawPanel();
  }

//+------------------------------------------------------------------+
//| Settings                                                          |
//+------------------------------------------------------------------+
void CheckSettings()
  {
   g_tf  = InpBaseTF;
   g_sec = PeriodSeconds(g_tf);
   if(g_sec <= 0 || g_sec > 3600 || 86400 % g_sec != 0 || 3600 % g_sec != 0)
     {
      PrintFormat("FXV: the base timeframe must be H1 or shorter and divide an hour; using M5");
      g_tf  = PERIOD_M5;
      g_sec = 300;
     }
   g_perDay  = 86400 / g_sec;
   g_perHour = 3600 / g_sec;
   g_W       = MathMax(1, InpIntradayWindowBars);
   g_SD      = MathMax(1, InpSeasonalDays);
   g_minB    = MathMax(1, MathMin(InpMinBaselineDays, g_SD));
   g_smooth  = MathMax(1, InpSmoothIntraday);
   g_slope   = MathMax(1, InpIntradaySlopeBars);
   g_dLongN  = MathMax(2, InpDailyLongDays);
   g_dShortN = MathMax(1, InpDailyShortDays);
   g_dPctN   = MathMax(2, InpPercentileDays);
   g_dSlope  = MathMax(1, InpDailySlopeDays);
  }

//+------------------------------------------------------------------+
//| Symbols (FxMomentumMatrix's lookup, plus a prefix)                |
//+------------------------------------------------------------------+
void LoadBrokerSymbols()
  {
   int total = SymbolsTotal(false);
   ArrayResize(g_bkName, total);
   ArrayResize(g_bkUpper, total);
   for(int i = 0; i < total; i++)
     {
      g_bkName[i]  = SymbolName(i, false);
      g_bkUpper[i] = Upper(g_bkName[i]);
     }
  }
//+------------------------------------------------------------------+
//| Existence check only: never adds the name to Market Watch.        |
//+------------------------------------------------------------------+
bool TrySymbol(const string name, string &sym)
  {
   bool custom = false;
   if(name == "" || !SymbolExist(name, custom))
      return(false);
   sym = name;
   return(true);
  }
//+------------------------------------------------------------------+
//| Broker symbol = base + some suffix (".a", "-ECN", "m" ...), any   |
//| case. Spot before futures, then the shortest suffix.              |
//+------------------------------------------------------------------+
bool ScanSymbol(const string base, string &sym)
  {
   string ub = Upper(base);
   int lb = StringLen(ub);
   int best = -1, bestScore = 1000000;
   int total = ArraySize(g_bkUpper);
   for(int i = 0; i < total; i++)
     {
      if(StringFind(g_bkUpper[i], ub) != 0)
         continue;
      string rest = StringSubstr(g_bkUpper[i], lb);
      if(!SuffixOk(rest))
         continue;
      int score = (rest == "") ? 0 : 1;
      if(StringFind(Upper(SymbolInfoString(g_bkName[i], SYMBOL_PATH)), "FUT") >= 0)
         score += 5;
      score = score * 100 + StringLen(rest);
      if(score < bestScore)
        {
         bestScore = score;
         best = i;
        }
     }
   if(best < 0)
      return(false);
   sym = g_bkName[best];
   return(true);
  }
//+------------------------------------------------------------------+
//| One pair's broker name: the forced name (InpSymbolMap) alone,     |
//| else prefix + name + suffix, prefix + name, name + suffix, name,  |
//| then the name with any suffix the broker uses.                    |
//+------------------------------------------------------------------+
bool ResolvePair(const int p)
  {
   string pre = Trim(InpSymbolPrefix);
   string sfx = Trim(InpSymbolSuffix);
   string nm  = g_p[p].name;
   string sym = "";
   if(g_p[p].forced != "")
      TrySymbol(g_p[p].forced, sym);
   else
     {
      if(pre != "" && sfx != "")
         TrySymbol(pre + nm + sfx, sym);
      if(sym == "" && pre != "")
         TrySymbol(pre + nm, sym);
      if(sym == "" && sfx != "")
         TrySymbol(nm + sfx, sym);
      if(sym == "")
         TrySymbol(nm, sym);
      if(sym == "" && pre != "")
         ScanSymbol(pre + nm, sym);
      if(sym == "")
         ScanSymbol(nm, sym);
     }
   if(sym == "")
      return(false);
   if(!SymbolSelect(sym, true))
     {
      PrintFormat("FXV: %s found as %s but it can't be added to Market Watch (error %d)", nm, sym, GetLastError());
      return(false);
     }
   g_p[p].sym = sym;
   return(true);
  }
//+------------------------------------------------------------------+
void ResolvePairs()
  {
   string map[];
   int nm = StringSplit(InpSymbolMap, ',', map);
   g_nFound = 0;
   string missing = "";
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      g_p[p].name   = g_pairName[p];
      g_p[p].forced = "";
      g_p[p].sym    = "";
      g_p[p].m5ok   = false;
      g_p[p].d1ok   = false;
      g_p[p].bday   = -1;
      g_p[p].nvd    = 0;
      for(int j = 0; j < nm; j++)
        {
         string t = Trim(map[j]);
         int eq = StringFind(t, "=");
         if(eq > 0 && Upper(Trim(StringSubstr(t, 0, eq))) == g_pairName[p])
            g_p[p].forced = Trim(StringSubstr(t, eq + 1));
        }
      g_p[p].found = ResolvePair(p);
      if(g_p[p].found)
         g_nFound++;
      else
         missing += ((missing == "") ? "" : ", ") + g_pairName[p];
     }
   if(missing != "")
      PrintFormat("FXV: %d of %d pairs found; missing: %s", g_nFound, FXV_PAIRS, missing);
  }

//+------------------------------------------------------------------+
//| Maths helpers                                                     |
//+------------------------------------------------------------------+
//| Rogers-Satchell variance of one bar. false = skip it (a price     |
//| <= 0). A negative value (bad data) counts as 0, logged once.      |
//+------------------------------------------------------------------+
bool BarRS(const MqlRates &r, const string sym, double &v)
  {
   if(r.open <= 0.0 || r.high <= 0.0 || r.low <= 0.0 || r.close <= 0.0)
      return(false);
   v = MathLog(r.high / r.close) * MathLog(r.high / r.open) +
       MathLog(r.low / r.close) * MathLog(r.low / r.open);
   if(v < 0.0)
     {
      if(!g_negWarned)
        {
         g_negWarned = true;
         PrintFormat("FXV: negative Rogers-Satchell value on %s at %s (bad bar), counted as 0",
                     sym, TimeToString(r.time));
        }
      v = 0.0;
     }
   return(true);
  }
//+------------------------------------------------------------------+
double MedianOf(const double &a[], const int n)
  {
   if(n <= 0)
      return(NA);
   double t[];
   ArrayResize(t, n);
   ArrayCopy(t, a, 0, 0, n);
   ArraySort(t);
   int m = n / 2;
   return((n % 2 == 1) ? t[m] : (t[m - 1] + t[m]) / 2.0);
  }
//+------------------------------------------------------------------+
//| Mean or median of the baseline days, as InpBaselineMethod.        |
//+------------------------------------------------------------------+
double BaseOf(const double &v[], const int n)
  {
   if(n <= 0)
      return(NA);
   if(InpBaselineMethod == FXV_BASE_MEDIAN)
      return(MedianOf(v, n));
   double s = 0.0;
   for(int i = 0; i < n; i++)
      s += v[i];
   return(s / n);
  }
//+------------------------------------------------------------------+
int  DayOfSlot(const int k)    { return((int)(((long)g_T0 + (long)k * g_sec) / 86400)); }
int  DayStartSlot(const int d) { return((int)(((long)d * 86400 - (long)g_T0) / g_sec)); }
bool WeekdayNo(const int d)    { int w = (d + 4) % 7; return(w >= 1 && w <= 5); }   // day 0 = Thu 1 Jan 1970
datetime SlotTime(const int k) { return((datetime)((long)g_T0 + (long)k * g_sec)); }
//+------------------------------------------------------------------+
//| RS of slots a..b, clamped to the grid.                            |
//+------------------------------------------------------------------+
double SumRS(const int p, const int a, const int b)
  {
   int lo = MathMin(g_N, MathMax(0, a));
   int hi = MathMin(g_N, MathMax(0, b + 1));
   return(g_p[p].pre[hi] - g_p[p].pre[lo]);
  }
//+------------------------------------------------------------------+
//| Baseline days for day d: the previous InpSeasonalDays weekdays,   |
//| minus days with no bars or a total below InpHolidayCutoff x their |
//| median. Kept per pair for the day last asked.                     |
//+------------------------------------------------------------------+
void BaselineDays(const int p, const int day)
  {
   if(g_p[p].bday == day)
      return;
   int    cand[];
   double tot[];
   ArrayResize(cand, g_SD);
   ArrayResize(tot, g_SD);
   int n = 0;
   for(int d = day - 1; n < g_SD && d > day - 10 * g_SD; d--)
     {
      if(!WeekdayNo(d))
         continue;
      int s = DayStartSlot(d);
      cand[n] = d;
      tot[n]  = (s + g_perDay - 1 < 0) ? 0.0 : SumRS(p, s, s + g_perDay - 1);
      n++;
     }
   double med = MedianOf(tot, n);
   ArrayResize(g_p[p].vdays, n);
   g_p[p].nvd = 0;
   for(int i = 0; i < n; i++)
      if(tot[i] > 0.0 && tot[i] >= InpHolidayCutoff * med)
         g_p[p].vdays[g_p[p].nvd++] = cand[i];
   g_p[p].bday = day;
  }
//+------------------------------------------------------------------+
//| RS over the window ending at slot k, counting only the slots that |
//| are open now, shifted back by off slots: just after a weekend the |
//| window is compared with the same open part of the baseline days.  |
//+------------------------------------------------------------------+
double RvOpen(const int p, const int k, const int off)
  {
   double s = 0.0;
   for(int j = k - g_W + 1; j <= k; j++)
     {
      if(j < 0 || g_open[j] == 0)
         continue;
      int q = j - off;
      if(q >= 0 && q < g_N)
         s += g_p[p].rs[q];
     }
   return(s);
  }
//+------------------------------------------------------------------+
//| One pair at slot k: the window's RS against the same slots on the |
//| baseline days, sqrt, capped. NA without enough baseline days.     |
//+------------------------------------------------------------------+
double PairRatio(const int p, const int k)
  {
   int day = DayOfSlot(k);
   BaselineDays(p, day);
   int n = g_p[p].nvd;
   if(n < g_minB)
      return(NA);
   double v[];
   ArrayResize(v, n);
   for(int i = 0; i < n; i++)
      v[i] = RvOpen(p, k, (day - g_p[p].vdays[i]) * g_perDay);
   double b = BaseOf(v, n);
   if(!(b > 0.0))
      return(NA);
   return(MathMin(InpRatioCap, MathSqrt(RvOpen(p, k, 0) / b)));
  }
//+------------------------------------------------------------------+
//| One pair, today so far (server midnight .. k) against the same    |
//| span on the baseline days.                                        |
//+------------------------------------------------------------------+
double PairToday(const int p, const int k)
  {
   int day = DayOfSlot(k);
   int s0  = DayStartSlot(day);
   BaselineDays(p, day);
   int n = g_p[p].nvd;
   if(n < g_minB)
      return(NA);
   double v[];
   ArrayResize(v, n);
   for(int i = 0; i < n; i++)
     {
      int off = (day - g_p[p].vdays[i]) * g_perDay;
      v[i] = SumRS(p, s0 - off, k - off);
     }
   double b = BaseOf(v, n);
   if(!(b > 0.0))
      return(NA);
   return(MathSqrt(SumRS(p, s0, k) / b));
  }
//+------------------------------------------------------------------+
//| The market at slot k: per-pair ratios and their median. opening = |
//| fewer than half the window's slots are open (the first half hour  |
//| after a weekend): no reading yet.                                 |
//+------------------------------------------------------------------+
void MarketAt(const int k, bool &opening, double &raw, double &ratios[])
  {
   int nOpen = 0;
   for(int j = k - g_W + 1; j <= k; j++)
      if(j >= 0 && g_open[j] != 0)
         nOpen++;
   opening = (nOpen * 2 < g_W);
   double ok[FXV_PAIRS];
   int n = 0;
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      ratios[p] = NA;
      if(!g_p[p].m5ok || opening)
         continue;
      ratios[p] = PairRatio(p, k);
      if(ratios[p] >= 0.0)
         ok[n++] = ratios[p];
     }
   raw = MedianOf(ok, n);
  }

//+------------------------------------------------------------------+
//| Words                                                             |
//+------------------------------------------------------------------+
//| 0 very quiet, 1 quiet, 2 normal, 3 busy, 4 very busy, 5 extreme   |
//+------------------------------------------------------------------+
int LevelOf(const double x)
  {
   if(x >= InpExtremeFrom)
      return(5);
   if(x >= InpVeryBusyFrom)
      return(4);
   if(x >= InpBusyFrom)
      return(3);
   if(x >= InpQuietBelow)
      return(2);
   if(x >= InpVeryQuietBelow)
      return(1);
   return(0);
  }
//+------------------------------------------------------------------+
double LevelLow(const int lv)
  {
   switch(lv)
     {
      case 1: return(InpVeryQuietBelow);
      case 2: return(InpQuietBelow);
      case 3: return(InpBusyFrom);
      case 4: return(InpVeryBusyFrom);
      case 5: return(InpExtremeFrom);
     }
   return(-DBL_MAX);
  }
//+------------------------------------------------------------------+
//| 0 heating up, 1 cooling, 2 settling, 3 waking up                  |
//+------------------------------------------------------------------+
int StateOf(const bool above, const int dir)
  {
   if(above)
      return((dir >= 0) ? 0 : 1);
   return((dir < 0) ? 2 : 3);
  }
//+------------------------------------------------------------------+
color StateColor(const int st)
  {
   switch(st)
     {
      case 0: return(InpColorExpAccel);
      case 1: return(InpColorExpFade);
      case 2: return(InpColorContract);
     }
   return(InpColorBuild);
  }
//+------------------------------------------------------------------+
//| Text colour for a level: quiet blue, normal plain, busy amber,    |
//| very busy and extreme red.                                        |
//+------------------------------------------------------------------+
color LevelColor(const int lv)
  {
   if(lv <= 1)
      return(CLR_QUIET);
   if(lv == 2)
      return(CLR_TEXT);
   if(lv == 3)
      return(CLR_WARN);
   return(CLR_NEG);
  }
//+------------------------------------------------------------------+
color BarColor(const int lv)
  {
   if(lv <= 1)
      return(CLR_QUIET_BAR);
   if(lv == 2)
      return(CLR_NEUTRAL);
   if(lv == 3)
      return(CLR_WARN);
   return(CLR_NEG);
  }
//+------------------------------------------------------------------+
string TodayText(const int lv)
  {
   string w[6] = {"A very quiet day so far", "A quiet day so far", "A normal day so far",
                  "A busy day so far", "A very busy day so far", "An extreme day so far"};
   return(w[MathMax(0, MathMin(5, lv))]);
  }
//+------------------------------------------------------------------+
string WeekText(const int st)
  {
   string w[4] = {"Busier than the month \x00B7 rising", "Busier than the month \x00B7 easing",
                  "Quieter than the month \x00B7 easing", "Quieter than the month \x00B7 picking up"};
   return(w[MathMax(0, MathMin(3, st))]);
  }
//+------------------------------------------------------------------+
int YearBucket(const double pct)
  {
   if(pct < 10.0)
      return(0);
   if(pct < 35.0)
      return(1);
   if(pct < 65.0)
      return(2);
   if(pct < 90.0)
      return(3);
   return(4);
  }
//+------------------------------------------------------------------+
string YearText(const int b)
  {
   string w[5] = {"Calmest stretch of the year", "Calmer than most of the year", "About average for the year",
                  "Livelier than most of the year", "Liveliest stretch of the year"};
   return(w[MathMax(0, MathMin(4, b))]);
  }
//+------------------------------------------------------------------+
color YearColor(const int b)
  {
   if(b <= 1)
      return(CLR_QUIET);
   if(b == 2)
      return(CLR_TEXT);
   if(b == 3)
      return(CLR_WARN);
   return(CLR_NEG);
  }
//+------------------------------------------------------------------+
string Ordinal(const int n)
  {
   int m100 = n % 100, m10 = n % 10;
   string s = "th";
   if(m100 < 11 || m100 > 13)
     {
      if(m10 == 1) s = "st";
      if(m10 == 2) s = "nd";
      if(m10 == 3) s = "rd";
     }
   return((string)n + s);
  }

//+------------------------------------------------------------------+
//| Calculation                                                       |
//+------------------------------------------------------------------+
void Recalc()
  {
   g_tick = 0;
   ulong    t0  = GetMicrosecondCount();
   datetime now = TimeTradeServer();
   g_calcSlot = (long)now / g_sec;
   datetime S = (datetime)(g_calcSlot * g_sec);           // the forming bar's slot
   g_T0   = DayStart(S) - GRID_DAYS * 86400;
   g_N    = (int)(((long)S - (long)g_T0) / g_sec) + 1;
   g_last = InpIncludeFormingBar ? g_N - 1 : g_N - 2;
   bool timedOut = (TimeLocal() - g_initTime >= LOAD_TIMEOUT);

   g_nM5 = 0;
   int bars = 0;
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      if(!g_p[p].found)
         continue;
      int got = LoadPairM5(p, S, timedOut);
      if(got > 0)
        {
         g_nM5++;
         bars += got;
        }
     }

   if(!g_dOk || DayStart(now) != g_dCalcDay)
      CalcDaily(now);

   if(g_nFound == 0)
      g_mode = MODE_NODATA;
   else
      if(g_nM5 == 0 || (g_nM5 < g_nFound && !timedOut))
         g_mode = MODE_LOADING;
      else
        {
         BuildOpen();
         BuildHistory();
        }

   if(g_mode >= MODE_LIVE && !g_timed)
     {
      g_timed = true;
      PrintFormat("FXV: first full calculation took %.0f ms (%d pairs, %d bars, %ds after loading)",
                  (GetMicrosecondCount() - t0) / 1000.0, g_nM5, bars, (int)(TimeLocal() - g_initTime));
     }
   DebugLine();
   DrawPanel();
  }
//+------------------------------------------------------------------+
//| One pair's bars onto the grid: those opening before the forming   |
//| bar (S), or up to it with InpIncludeFormingBar. Returns the bars  |
//| read, 0 while its history is still loading.                       |
//+------------------------------------------------------------------+
int LoadPairM5(const int p, const datetime S, const bool timedOut)
  {
   g_p[p].m5ok = false;
   g_p[p].bday = -1;
   MqlRates r[];
   datetime stop = InpIncludeFormingBar ? S : S - 1;
   int got = CopyRates(g_p[p].sym, g_tf, g_T0, stop, r);
   if(got <= 0)
      return(0);
   // history still downloading: the first bar should be within a few days of the grid's start
   if(r[0].time > g_T0 + 4 * 86400 && !timedOut)
      return(0);

   ArrayResize(g_p[p].rs, g_N);
   ArrayResize(g_p[p].has, g_N);
   ArrayResize(g_p[p].pre, g_N + 1);
   ArrayInitialize(g_p[p].rs, 0.0);
   ArrayInitialize(g_p[p].has, 0);
   for(int i = 0; i < got; i++)
     {
      int k = (int)(((long)r[i].time - (long)g_T0) / g_sec);
      if(k < 0 || k > g_last)
         continue;
      double v;
      if(!BarRS(r[i], g_p[p].sym, v))
         continue;
      g_p[p].rs[k]  = v;
      g_p[p].has[k] = 1;
     }
   g_p[p].pre[0] = 0.0;
   for(int k = 0; k < g_N; k++)
      g_p[p].pre[k + 1] = g_p[p].pre[k] + g_p[p].rs[k];
   g_p[p].m5ok = true;
   return(got);
  }
//+------------------------------------------------------------------+
//| Market open per slot: half the pairs with bars, or more, have a   |
//| bar in it.                                                        |
//+------------------------------------------------------------------+
void BuildOpen()
  {
   ArrayResize(g_open, g_N);
   ArrayInitialize(g_open, 0);
   for(int k = 0; k <= g_last; k++)
     {
      int c = 0;
      for(int p = 0; p < FXV_PAIRS; p++)
         if(g_p[p].m5ok && g_p[p].has[k] != 0)
            c++;
      g_open[k] = (uchar)((c * 2 >= g_nM5) ? 1 : 0);
     }
  }
//+------------------------------------------------------------------+
//| The last HIST_HOURS of open slots with a reading, then what the   |
//| panel shows: EMA, direction (deadband), level words and the 1.0   |
//| split (hysteresis), busy pairs, leading currencies, the strip and |
//| today. Every walk starts at the oldest slot kept, so a reload     |
//| shows the same words.                                             |
//+------------------------------------------------------------------+
void BuildHistory()
  {
   int H = HIST_HOURS * g_perHour;
   ArrayResize(g_hSlot, H);
   ArrayResize(g_hRaw, H);
   ArrayResize(g_hPR, H * FXV_PAIRS);
   double ratios[FXV_PAIRS];
   int    n = 0, latestOpen = -1;
   bool   opening = false;
   int    stopK = MathMax(0, g_last - WALK_DAYS * g_perDay);
   for(int k = g_last; k >= stopK && n < H; k--)
     {
      if(g_open[k] == 0)
         continue;
      bool op;
      double raw;
      MarketAt(k, op, raw, ratios);
      if(latestOpen < 0)
        {
         latestOpen = k;
         opening = op;
        }
      if(op || raw < 0.0)
         continue;
      g_hSlot[n] = k;
      g_hRaw[n]  = raw;
      for(int p = 0; p < FXV_PAIRS; p++)
         g_hPR[p * H + n] = ratios[p];
      n++;
     }
   // oldest first
   for(int i = 0, j = n - 1; i < j; i++, j--)
     {
      int ts = g_hSlot[i];
      g_hSlot[i] = g_hSlot[j];
      g_hSlot[j] = ts;
      double tr = g_hRaw[i];
      g_hRaw[i] = g_hRaw[j];
      g_hRaw[j] = tr;
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         double t = g_hPR[p * H + i];
         g_hPR[p * H + i] = g_hPR[p * H + j];
         g_hPR[p * H + j] = t;
        }
     }
   g_hN = n;
   if(n == 0)
     {
      g_mode = MODE_LOADING;               // no pair has enough baseline days yet
      return;
     }
   bool closed = (latestOpen < 0 || latestOpen < g_last - g_perHour + 1);
   g_mode = closed ? MODE_CLOSED : (opening ? MODE_OPENING : MODE_LIVE);

   //--- market series: EMA, direction, level words, states
   ArrayResize(g_hSm, n);
   ArrayResize(g_hDir, n);
   ArrayResize(g_hLv, n);
   ArrayResize(g_hSt, n);
   double a = 2.0 / (g_smooth + 1.0);
   int    dir = 0, cur = -1;
   int    above = -1;
   double h = MathMax(0.0, InpWordHysteresis);
   for(int i = 0; i < n; i++)
     {
      double x = g_hRaw[i];
      g_hSm[i] = (i == 0 || g_smooth <= 1) ? x : g_hSm[i - 1] + a * (x - g_hSm[i - 1]);
      x = g_hSm[i];
      if(i >= g_slope)
        {
         double d = x - g_hSm[i - g_slope];
         if(dir == 0)
            dir = (d >= 0.0) ? 1 : -1;
         else
            if(d > InpSlopeDeadband)
               dir = 1;
            else
               if(d < -InpSlopeDeadband)
                  dir = -1;
        }
      g_hDir[i] = dir;
      int lvRaw = LevelOf(x);
      if(cur < 0 || h <= 0.0)
         cur = lvRaw;
      else
         if(lvRaw > cur)
           {
            int l = lvRaw;
            while(l > cur && x < LevelLow(l) + h)
               l--;
            cur = l;
           }
         else
            if(lvRaw < cur)
              {
               int l = lvRaw;
               while(l < cur && x >= LevelLow(l + 1) - h)
                  l++;
               cur = l;
              }
      g_hLv[i] = cur;
      if(above < 0 || h <= 0.0)
         above = (x >= 1.0) ? 1 : 0;
      else
         if(above == 1 && x < 1.0 - h)
            above = 0;
         else
            if(above == 0 && x >= 1.0 + h)
               above = 1;
      g_hSt[i] = StateOf(above == 1, dir);
     }
   g_kNow = g_hSlot[n - 1];
   g_raw  = g_hRaw[n - 1];
   g_x    = g_hSm[n - 1];
   g_xLag = (n - 1 - g_slope >= 0) ? g_hSm[n - 1 - g_slope] : NA;
   g_dir  = g_hDir[n - 1];
   g_lv   = g_hLv[n - 1];
   g_st   = g_hSt[n - 1];

   //--- pairs: smoothed ratio and busy flag, walked the same way
   g_ready = 0;
   g_busy  = 0;
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      g_pRatio[p] = NA;
      g_pBusy[p]  = -1;
      if(g_hPR[p * H + n - 1] < 0.0)
         continue;                         // no reading on the newest slot
      double e = NA;
      int    busy = -1;
      for(int i = 0; i < n; i++)
        {
         double v = g_hPR[p * H + i];
         if(v >= 0.0)
            e = (e < 0.0 || g_smooth <= 1) ? v : e + a * (v - e);
         if(e < 0.0)
            continue;
         if(busy < 0 || h <= 0.0)
            busy = (e >= InpBreadthThreshold) ? 1 : 0;
         else
            if(busy == 1 && e < InpBreadthThreshold - h)
               busy = 0;
            else
               if(busy == 0 && e >= InpBreadthThreshold + h)
                  busy = 1;
        }
      g_pRatio[p] = e;
      g_pBusy[p]  = busy;
      g_ready++;
      if(busy == 1)
         g_busy++;
     }
   Leaders();

   //--- strip: the newest valid slot of each of the last STRIP_BARS clock hours
   g_stripN = 0;
   long lastHour = -1;
   for(int i = n - 1; i >= 0 && g_stripN < STRIP_BARS; i--)
     {
      long hr = (long)SlotTime(g_hSlot[i]) / 3600;
      if(hr == lastHour)
         continue;
      lastHour = hr;
      g_stripVal[g_stripN]  = g_hSm[i];
      g_stripLv[g_stripN]   = g_hLv[i];
      g_stripHour[g_stripN] = (datetime)(hr * 3600);
      g_stripN++;
     }

   //--- today so far
   g_today = NA;
   g_todayN = 0;
   g_todayEarly = false;
   int s0 = DayStartSlot(DayOfSlot(g_kNow));
   if(g_kNow - s0 + 1 < TODAY_MIN_HRS * g_perHour)
      g_todayEarly = true;
   else
     {
      double tr[FXV_PAIRS];
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         if(!g_p[p].m5ok)
            continue;
         double v = PairToday(p, g_kNow);
         if(v >= 0.0)
            tr[g_todayN++] = v;
        }
      g_today = MedianOf(tr, g_todayN);
     }
  }
//+------------------------------------------------------------------+
//| Busy pairs per currency, and the one or two currencies with at    |
//| least InpLeadPairs of their pairs busy (capped at the pairs they  |
//| have): most busy pairs first, then the highest median ratio.      |
//+------------------------------------------------------------------+
void Leaders()
  {
   g_lead1 = "";
   g_lead2 = "";
   int    cand[FXV_CCYS];
   int    nc = 0;
   for(int c = 0; c < FXV_CCYS; c++)
     {
      double v[7];
      int n = 0, nb = 0;
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         if(StringFind(g_pairName[p], g_ccy[c]) < 0 || g_pBusy[p] < 0)
            continue;
         if(n < 7)
            v[n++] = g_pRatio[p];
         if(g_pBusy[p] == 1)
            nb++;
        }
      g_ccyN[c]    = n;
      g_ccyBusy[c] = nb;
      g_ccyMed[c]  = MedianOf(v, n);
      if(n > 0 && nb >= MathMin(InpLeadPairs, n))
         cand[nc++] = c;
     }
   // best two; on a full tie the earlier currency in g_ccy wins (as the JS copy's stable sort)
   for(int pick = 0; pick < 2 && nc > 0; pick++)
     {
      int bi = 0;
      for(int i = 1; i < nc; i++)
        {
         int ci = cand[i], cb = cand[bi];
         if(g_ccyBusy[ci] > g_ccyBusy[cb] || (g_ccyBusy[ci] == g_ccyBusy[cb] && g_ccyMed[ci] > g_ccyMed[cb]))
            bi = i;
        }
      if(pick == 0)
         g_lead1 = g_ccy[cand[bi]];
      else
         g_lead2 = g_ccy[cand[bi]];
      for(int i = bi; i < nc - 1; i++)
         cand[i] = cand[i + 1];
      nc--;
     }
  }
//+------------------------------------------------------------------+
//| The insight line under the chip.                                  |
//+------------------------------------------------------------------+
string InsightText()
  {
   if(g_mode == MODE_NODATA)
      return("None of the 28 pairs found at this broker.");
   if(g_mode == MODE_LOADING && g_nM5 > 0 && g_nM5 >= g_nFound)
      return(StringFormat("Needs %d weekdays of history first.", g_minB));   // loaded, but too short for a baseline
   if(g_mode == MODE_LOADING)
      return(StringFormat("History loading: %d of %d pairs ready.", g_nM5, g_nFound));
   if(g_mode == MODE_CLOSED)
      return("Market closed. Showing the last session.");
   if(g_mode == MODE_OPENING)
      return("Session just opened: too early to read.");
   if(g_ready > 0 && g_busy >= InpBroadShare * g_ready)
      return("Broad: most pairs are moving.");
   if(g_lead1 != "")
     {
      string who = g_lead1 + ((g_lead2 != "") ? " and " + g_lead2 : "");
      if(g_lv >= 3)
         return("Narrow: mostly " + who + " pairs.");
      if(g_lv <= 1)
         return("Quiet, but " + who + " pairs are busy.");
      return(who + " pairs busy, the rest normal.");
     }
   if(g_lv >= 3)
      return("Mixed: some pairs busy, others calm.");
   if(g_lv <= 1)
      return("Most pairs are quieter than usual.");
   return("Most pairs normal for this hour.");
  }

//+------------------------------------------------------------------+
//| Daily                                                             |
//+------------------------------------------------------------------+
//| One pair's completed D1 bars (before today), weekend bars left    |
//| out with InpSkipSundayBars.                                       |
//+------------------------------------------------------------------+
void LoadPairD1(const int p, const datetime today, const int need)
  {
   g_p[p].d1ok = false;
   ArrayResize(g_p[p].dDay, 0);
   ArrayResize(g_p[p].dRs, 0);
   MqlRates r[];
   int got = CopyRates(g_p[p].sym, PERIOD_D1, 0, need, r);
   if(got <= 0)
      return;
   ArrayResize(g_p[p].dDay, got);
   ArrayResize(g_p[p].dRs, got);
   int n = 0;
   for(int i = 0; i < got; i++)
     {
      if(r[i].time >= today)
         continue;
      int day = (int)((long)r[i].time / 86400);
      int w = (day + 4) % 7;
      if(InpSkipSundayBars && (w == 0 || w == 6))
         continue;
      double v;
      if(!BarRS(r[i], g_p[p].sym, v))
         continue;
      g_p[p].dDay[n] = day;
      g_p[p].dRs[n]  = v;
      n++;
     }
   ArrayResize(g_p[p].dDay, n);
   ArrayResize(g_p[p].dRs, n);
   g_p[p].d1ok = (n >= g_dLongN);
  }
//+------------------------------------------------------------------+
//| A pair's annualized vol (%) over its last n bars on or before day |
//| D: sqrt(260 x mean RS) x 100. NA without n bars.                  |
//+------------------------------------------------------------------+
double PairVol(const int p, const int D, const int n)
  {
   int lo = 0, hi = ArraySize(g_p[p].dDay);
   while(lo < hi)
     {
      int m = (lo + hi) / 2;
      if(g_p[p].dDay[m] <= D)
         lo = m + 1;
      else
         hi = m;
     }
   int j = lo - 1;
   if(j + 1 < n)
      return(NA);
   double s = 0.0;
   for(int i = j - n + 1; i <= j; i++)
      s += g_p[p].dRs[i];
   return(MathSqrt(260.0 * s / n) * 100.0);
  }
//+------------------------------------------------------------------+
double Aggregate(const double &v[], const int n)
  {
   if(n <= 0)
      return(NA);
   if(InpDailyAggMethod == FXV_AGG_MEDIAN)
      return(MedianOf(v, n));
   double s = 0.0;
   for(int i = 0; i < n; i++)
      s += (InpDailyAggMethod == FXV_AGG_RMS) ? v[i] * v[i] : v[i];
   return((InpDailyAggMethod == FXV_AGG_RMS) ? MathSqrt(s / n) : s / n);
  }
//+------------------------------------------------------------------+
//| FX vol on each of the last InpPercentileDays + DAILY_EXTRA dates  |
//| of the first pair with D1 bars (EURUSD normally); the percentile  |
//| of the newest; the week's state from 5-day / 20-day vol.          |
//+------------------------------------------------------------------+
void CalcDaily(const datetime now)
  {
   datetime today = DayStart(now);
   int M    = g_dPctN + DAILY_EXTRA;
   int need = (M + g_dLongN + 20) * 7 / 5 + 2;
   g_nD1 = 0;
   int ref = -1;
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      if(!g_p[p].found)
         continue;
      LoadPairD1(p, today, need);
      if(g_p[p].d1ok)
        {
         g_nD1++;
         if(ref < 0)
            ref = p;
        }
     }
   g_dOk = false;
   if(ref < 0)
      return;
   int nd    = ArraySize(g_p[ref].dDay);
   int first = MathMax(0, nd - M);
   int cnt   = nd - first;
   double lng[], sht[], ratio[];
   ArrayResize(lng, cnt);
   ArrayResize(sht, cnt);
   ArrayResize(ratio, cnt);
   double vl[FXV_PAIRS], vs[FXV_PAIRS];
   for(int i = 0; i < cnt; i++)
     {
      int D = g_p[ref].dDay[first + i];
      int nl = 0, ns = 0;
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         if(!g_p[p].d1ok)
            continue;
         double a = PairVol(p, D, g_dLongN);
         double b = PairVol(p, D, g_dShortN);
         if(a >= 0.0)
            vl[nl++] = a;
         if(b >= 0.0)
            vs[ns++] = b;
        }
      lng[i]   = Aggregate(vl, nl);
      sht[i]   = Aggregate(vs, ns);
      ratio[i] = (lng[i] > 0.0 && sht[i] >= 0.0) ? sht[i] / lng[i] : NA;
     }
   if(cnt == 0 || lng[cnt - 1] < 0.0)
      return;

   //--- percentile: the share of the other values in the window below the newest
   double win[];
   ArrayResize(win, g_dPctN);
   int nw = 0;
   for(int i = MathMax(0, cnt - g_dPctN); i < cnt; i++)
      if(lng[i] >= 0.0)
         win[nw++] = lng[i];
   g_dSeries = nw;
   g_dPct = NA;
   if(nw >= 2)
     {
      int below = 0;
      for(int i = 0; i < nw - 1; i++)
         if(win[i] < win[nw - 1])
            below++;
      g_dPct = 100.0 * below / (nw - 1);
     }

   //--- week: direction of the 5-day / 20-day ratio over the last DAILY_EXTRA dates
   int start = MathMax(0, cnt - DAILY_EXTRA);
   int dir = 0;
   for(int i = start; i < cnt; i++)
     {
      int j = i - start;
      if(j >= g_dSlope && ratio[i] >= 0.0 && ratio[i - g_dSlope] >= 0.0)
        {
         double d = ratio[i] - ratio[i - g_dSlope];
         if(dir == 0)
            dir = (d >= 0.0) ? 1 : -1;
         else
            if(d > InpSlopeDeadband)
               dir = 1;
            else
               if(d < -InpSlopeDeadband)
                  dir = -1;
        }
     }
   g_dLong     = lng[cnt - 1];
   g_dShort    = sht[cnt - 1];
   g_dRatio    = ratio[cnt - 1];
   g_dRatioLag = (cnt - 1 - g_dSlope >= 0) ? ratio[cnt - 1 - g_dSlope] : NA;
   g_dState    = StateOf(g_dRatio >= 1.0, dir);
   g_dDate     = (datetime)((long)g_p[ref].dDay[nd - 1] * 86400);
   g_dCalcDay  = today;
   g_dOk       = true;
  }

//+------------------------------------------------------------------+
//| Debug: one line per new reading, in fxv_replay.js's row format.   |
//+------------------------------------------------------------------+
void DebugLine()
  {
   if(!InpDebugLog || g_mode != MODE_LIVE || g_hN == 0)
      return;
   datetime t = SlotTime(g_kNow);
   if(t == g_dbgSlot)
      return;
   g_dbgSlot = t;
   PrintFormat("FXV bar %s  raw %.2f  smooth %.2f  busy %d/%d  %s %s  | %s | today %s | D %.2f%% 5d %.2f%% pct %.0f",
               TimeToString(t, TIME_DATE | TIME_MINUTES), g_raw, g_x, g_busy, g_ready,
               g_levelWord[g_lv], g_statePhrase[g_st], InsightText(),
               (g_today >= 0.0) ? DoubleToString(g_today, 2) : "-",
               g_dLong, g_dShort, g_dPct);
  }

//+------------------------------------------------------------------+
//| Panel                                                             |
//+------------------------------------------------------------------+
void MeasureFont()
  {
   g_fsS = MathMax(7, InpFontSize - 2);
   uint w = 0, h = 0;
   double px = InpFontSize * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;

   TextSetFont(FONT_MONO, -InpFontSize * 10);
   if(TextGetSize("0000000000", w, h) && w > 0)
     {
      g_cw = w / 10.0;
      g_lh = (int)h;
     }
   else
     {
      g_cw = px * 0.55;
      g_lh = (int)MathRound(px * 1.25);
     }
   TextSetFont(FONT_MONO, -g_fsS * 10);
   g_lhs = (TextGetSize("0", w, h) && h > 0) ? (int)h : (int)MathRound(g_lh * 0.8);
  }
//+------------------------------------------------------------------+
int CX(const double chars) { return((int)MathRound(chars * g_cw)); }
//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   if(t < 0.0)
      t = 0.0;
   if(t > 1.0)
      t = 1.0;
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound((ia & 0xFF) + (((ib & 0xFF) - (ia & 0xFF)) * t));
   int g  = (int)MathRound(((ia >> 8) & 0xFF) + ((((ib >> 8) & 0xFF) - ((ia >> 8) & 0xFF)) * t));
   int bl = (int)MathRound(((ia >> 16) & 0xFF) + ((((ib >> 16) & 0xFF) - ((ia >> 16) & 0xFF)) * t));
   return((color)(r | (g << 8) | (bl << 16)));
  }
//+------------------------------------------------------------------+
void MakeLabel(const string name, const int x, const int y,
               const string text, const color clr, const int fontSize,
               const string font = FONT_MONO,
               const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER,
               const string tip = "")
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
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
//| An empty OBJ_LABEL can show "Label": delete it instead.           |
//+------------------------------------------------------------------+
void TextOrDelete(const string name, const int x, const int y,
                  const string text, const color clr, const int fontSize,
                  const string font, const ENUM_ANCHOR_POINT anchor, const string tip)
  {
   if(text == "")
      ObjectDelete(0, name);
   else
      MakeLabel(name, x, y, text, clr, fontSize, font, anchor, tip);
  }
//+------------------------------------------------------------------+
void MakeRect(const string name, const int x, const int y,
              const int w, const int h, const color bg,
              const color border = clrNONE, const string tip = "")
  {
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, MathMax(1, w));
   ObjectSetInteger(0, name, OBJPROP_YSIZE, MathMax(1, h));
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (border == clrNONE) ? bg : border);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, (tip == "") ? "\n" : tip);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
  }
//+------------------------------------------------------------------+
string HourText(const datetime t) { return(TimeToString(t, TIME_MINUTES)); }
//+------------------------------------------------------------------+
string LegendText()
  {
   return(StringFormat("Words: very quiet < %.2f, quiet < %.2f, normal, busy >= %.2f, very busy >= %.2f, extreme >= %.2f; "
                       "a word changes once the reading is %.2f past its boundary.",
                       InpVeryQuietBelow, InpQuietBelow, InpBusyFrom, InpVeryBusyFrom, InpExtremeFrom, InpWordHysteresis));
  }
//+------------------------------------------------------------------+
string TitleTip()
  {
   string miss = "", noData = "";
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      if(!g_p[p].found)
         miss += ((miss == "") ? "" : ", ") + g_pairName[p] + ((g_p[p].forced != "") ? " (" + g_p[p].forced + ")" : "");
      else
         if(!g_p[p].m5ok || (g_mode == MODE_LIVE && g_pBusy[p] < 0))
            noData += ((noData == "") ? "" : ", ") + g_pairName[p];
     }
   string s = StringFormat("FX Volatility Index: one realized-volatility reading for the 28 major and minor pairs "
                           "(Rogers-Satchell variance of %s and D1 bid bars; not implied volatility). Pairs: %d/%d",
                           EnumToString(g_tf), (g_mode == MODE_LIVE) ? g_ready : g_nM5, FXV_PAIRS);
   StringReplace(s, "PERIOD_", "");
   if(miss != "")
      s += " (missing: " + miss + ")";
   if(noData != "")
      s += ". No reading yet: " + noData;
   return(s + ".");
  }
//+------------------------------------------------------------------+
string ChipTip()
  {
   if(g_mode != MODE_LIVE && g_mode != MODE_CLOSED)
      return("The last hour's activity against normal for this time of day, once the history is in.");
   string lag = (g_xLag >= 0.0) ? StringFormat("%.2fx %d bars ago", g_xLag, g_slope) : "";
   return(StringFormat("Last hour vs normal for this time of day: %.2fx (median of %d pairs, EMA %d; raw %.2fx)%s%s. "
                       "Normal = the %s of the same hour on the last %d weekdays, thin days left out. "
                       "Heating up = above 1.0 and rising, cooling = above and falling, settling = below and falling, "
                       "waking up = below and rising (change over %d bars beyond %.2f). %s",
                       g_x, g_ready, g_smooth, g_raw, (lag != "") ? ", " : "", lag,
                       (InpBaselineMethod == FXV_BASE_MEDIAN) ? "median" : "mean", g_SD,
                       g_slope, InpSlopeDeadband, LegendText()));
  }
//+------------------------------------------------------------------+
string InsightTip()
  {
   if(g_mode != MODE_LIVE)
      return(InsightText());
   string per = "";
   for(int c = 0; c < FXV_CCYS; c++)
      if(g_ccyN[c] > 0)
         per += ((per == "") ? "" : ", ") + StringFormat("%s %d", g_ccy[c], g_ccyBusy[c]);
   return(StringFormat("%d of %d pairs busy (smoothed ratio %.2f or more). Busy pairs per currency (of 7): %s. "
                       "Broad = %.0f%% of the pairs or more busy; a currency is named when %d of its pairs are busy.",
                       g_busy, g_ready, InpBreadthThreshold, per, InpBroadShare * 100.0, InpLeadPairs));
  }
//+------------------------------------------------------------------+
string TodayTip()
  {
   if(g_today < 0.0)
      return(StringFormat("Today so far against normal by this time of day, from %d hours after server midnight.", TODAY_MIN_HRS));
   return(StringFormat("Today so far vs normal by %s server time: %.2fx (median of %d pairs; since server midnight, "
                       "against the same days as the hourly baseline). %s "
                       "SmaEngulfScanner reads it: above its level (1.0), its alerts carry on after the London session.",
                       HourText(SlotTime(g_kNow) + g_sec), g_today, g_todayN, LegendText()));
  }
//+------------------------------------------------------------------+
string WeekTip()
  {
   if(!g_dOk)
      return("Last 5 days' volatility against the last 20 days', once the D1 history is in.");
   return(StringFormat("FX vol, last %d days %.1f%% a year vs last %d days %.1f%% = %.2fx%s. "
                       "Busier / quieter = above / below 1.0; rising / easing / picking up = moved more than %.2f over %d days.",
                       g_dShortN, g_dShort, g_dLongN, g_dLong, g_dRatio,
                       (g_dRatioLag >= 0.0) ? StringFormat("; %.2fx %d days ago", g_dRatioLag, g_dSlope) : "",
                       InpSlopeDeadband, g_dSlope));
  }
//+------------------------------------------------------------------+
string YearTip()
  {
   if(!g_dOk)
      return("Where today's 20-day volatility ranks in the last year, once the D1 history is in.");
   string agg = (InpDailyAggMethod == FXV_AGG_MEDIAN) ? "median" : ((InpDailyAggMethod == FXV_AGG_RMS) ? "RMS" : "mean");
   return(StringFormat("FX vol %.1f%% a year (%d-day Rogers-Satchell, %s of %d pairs, D1 to %s), "
                       "%s percentile of the last %d days. Calmest < 10th, calmer < 35th, average < 65th, livelier < 90th. "
                       "Read it against its own history: high-vol pairs like GBPJPY lift the level.",
                       g_dLong, g_dLongN, agg, g_nD1, TimeToString(g_dDate, TIME_DATE),
                       (g_dPct >= 0.0) ? Ordinal((int)MathRound(g_dPct)) : "no", g_dSeries));
  }
//+------------------------------------------------------------------+
//| Layout (main-font chars, CONTENT_CHARS wide):                     |
//|   title strip : FX VOLATILITY bold @0      pairs in use right     |
//|   chip        : arrow + LEVEL bold @0.6, " · phrase" after it     |
//|   insight     : one sentence @0                                   |
//|   strip       : "Last 12h" @0, 12 bars from @LABEL_CHARS          |
//|   rows        : label @0 muted, value @LABEL_CHARS                |
//+------------------------------------------------------------------+
void DrawPanel()
  {
   MeasureFont();
   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cBorder = Mix(cBg, clrWhite, 0.16);

   int pad    = MathMax(5, CX(0.8));
   int vpad   = MathMax(2, g_lh / 4);
   int gap    = MathMax(3, g_lh / 3);
   int W      = CX(CONTENT_CHARS);
   int pw     = W + 2 * pad;
   int hdrH   = g_lh + 2 * vpad;
   int chipH  = g_lh + 4;
   int stripH = MathMax(g_lh, (int)MathRound(g_lh * 1.3));
   int ph     = hdrH + gap + chipH + gap / 2 + g_lh + gap + stripH + gap / 2 + 3 * g_lh + pad;

   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(chartW <= 0 || chartH <= 0)
      return;                              // chart not laid out yet (template load)
   bool right  = (InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER);
   bool bottom = (InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER);
   int x0 = right ? MathMax(0, chartW - InpX - pw) : InpX;
   int y0 = bottom ? MathMax(0, chartH - InpY - ph) : InpY;
   int cx = x0 + pad;
   int rx = cx + W;
   string P = g_prefix;

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, P + "bg") < 0)
      ObjectsDeleteAll(0, P);
   MakeRect(P + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- title strip ------------------------------------------------
   MakeRect(P + "hd_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead);
   MakeRect(P + "hd_acc",   x0 + 1, y0 + 1, 3,      hdrH - 1, InpAccentColor);
   int titleY = y0 + vpad;
   string tTip = TitleTip();
   MakeLabel(P + "hd_t", cx, titleY, "FX VOLATILITY", clrWhite, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, tTip);
   int inUse = (g_mode == MODE_LIVE) ? g_ready : g_nM5;
   string rText = (g_nFound == FXV_PAIRS && inUse == FXV_PAIRS) ? "" : StringFormat("%d of %d", inUse, FXV_PAIRS);
   TextOrDelete(P + "hd_r", rx, titleY + (g_lh - g_lhs) * 3 / 4, rText, CLR_WARN, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, tTip);
   int y = y0 + hdrH + gap;

   //--- chip ---------------------------------------------------------
   bool   live  = (g_mode == MODE_LIVE);
   color  sCol  = live ? StateColor(g_st) : CLR_MUTED;
   string word  = "", phrase = "";
   switch(g_mode)
     {
      case MODE_NODATA:  word = "NO PAIRS";       break;
      case MODE_LOADING: word = "LOADING";        break;
      case MODE_OPENING: word = "MARKET OPENING"; break;
      case MODE_CLOSED:  word = "MARKET CLOSED";  break;
      default:
         word   = ((g_dir >= 0) ? "\x2191 " : "\x2193 ") + g_levelWord[g_lv];
         phrase = "\x00B7 " + g_statePhrase[g_st];
     }
   string cTip = ChipTip();
   int ty = y + (chipH - g_lh) / 2;
   MakeRect(P + "ch_bg",  cx - CX(0.4), y, W + CX(0.8), chipH, Mix(cBg, sCol, live ? 0.18 : 0.10), clrNONE, cTip);
   MakeRect(P + "ch_acc", cx - CX(0.4), y, 3, chipH, sCol);
   MakeLabel(P + "ch_w", cx + CX(0.6), ty, word, sCol, InpFontSize, live ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, cTip);
   TextOrDelete(P + "ch_p", cx + CX(0.6 + StringLen(word) + 1), ty, phrase, Mix(sCol, CLR_TEXT, 0.25),
                InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, cTip);
   y += chipH + gap / 2;

   //--- insight line ---------------------------------------------------
   MakeLabel(P + "in", cx, y, InsightText(), live ? CLR_TEXT : CLR_MUTED, InpFontSize, FONT_MONO,
             ANCHOR_LEFT_UPPER, InsightTip());
   y += g_lh + gap;

   //--- last 12 hours --------------------------------------------------
   bool haveHist = (g_mode >= MODE_LIVE && g_hN > 0);
   MakeLabel(P + "sl", cx, y + stripH - g_lh, "Last 12h", CLR_MUTED, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER,
             "The hourly reading at the end of each of the last 12 trading hours, oldest on the left. "
             "Taller = busier; the faint line is normal (1.0). SmaEngulfScanner's busy-day alerts stop for the day "
             "after a finished hour from 15:00 London at 1.0 or below.");
   int    sx    = cx + CX(LABEL_CHARS);
   double sw    = (double)(rx - sx) / STRIP_BARS;
   int    bw    = MathMax(3, (int)MathRound(sw * 0.62));
   int    area  = stripH - 2;
   double cap   = MathMax(InpExtremeFrom, 1.5);
   int    yBot  = y + stripH - 1;
   int    yNorm = yBot - (int)MathRound(area * 1.0 / cap);
   MakeRect(P + "sn", sx, yNorm, rx - sx, 1, Mix(cBg, clrWhite, 0.18));
   datetime nowHour = (datetime)(((long)TimeTradeServer() / 3600) * 3600);
   for(int b = 0; b < STRIP_BARS; b++)
     {
      string nm = P + "sb" + (string)b;
      int    idx = STRIP_BARS - 1 - b;       // b = slot from the left; idx = hours back
      if(!haveHist || idx >= g_stripN)
        {
         ObjectDelete(0, nm);
         continue;
        }
      double v  = g_stripVal[idx];
      int    hh = MathMax(2, (int)MathRound(area * MathMin(v, cap) / cap));
      int    bx = sx + (int)MathRound(b * sw + (sw - bw) / 2.0);
      datetime h0 = g_stripHour[idx];
      string until = (h0 == nowHour && g_mode == MODE_LIVE) ? "now" : HourText(h0 + 3600);
      string tip = StringFormat("%s %s-%s server: %s (%.2fx normal)", TimeToString(h0, TIME_DATE), HourText(h0), until,
                                g_levelWord[g_stripLv[idx]], v);
      MakeRect(nm, bx, yBot - hh + 1, bw, hh, BarColor(g_stripLv[idx]), clrNONE, tip);
     }
   y += stripH + gap / 2;

   //--- rows ----------------------------------------------------------------
   string tdText;
   color  tdCol = CLR_MUTED;
   if(g_mode == MODE_CLOSED)
      tdText = "Closed";
   else
      if(g_mode != MODE_LIVE || g_todayEarly || g_today < 0.0)
         tdText = (g_mode == MODE_LIVE || g_mode == MODE_OPENING) ? "Too early to tell" : "\x2014";
      else
        {
         int tl = LevelOf(g_today);
         tdText = TodayText(tl);
         tdCol  = LevelColor(tl);
        }
   Row(0, cx, y, "Today", tdText, tdCol, TodayTip());
   y += g_lh;

   string wkText = g_dOk ? WeekText(g_dState) : "\x2014";
   Row(1, cx, y, "This week", wkText, g_dOk ? StateColor(g_dState) : CLR_MUTED, WeekTip());
   y += g_lh;

   string yrText = "\x2014";
   color  yrCol  = CLR_MUTED;
   if(g_dOk && g_dPct >= 0.0 && g_dSeries >= 20)
     {
      int yb = YearBucket(g_dPct);
      yrText = YearText(yb);
      yrCol  = YearColor(yb);
     }
   else
      if(g_dOk)
         yrText = "Not enough history yet";
   Row(2, cx, y, "This year", yrText, yrCol, YearTip());

   ObjectSetInteger(0, P + "bg", OBJPROP_YSIZE, ph);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
void Row(const int i, const int cx, const int y, const string label, const string value,
         const color clr, const string tip)
  {
   string P = g_prefix + "r" + (string)i;
   MakeLabel(P + "_l", cx, y, label, CLR_MUTED, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(P + "_v", cx + CX(LABEL_CHARS), y, value, clr, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
  }
//+------------------------------------------------------------------+
