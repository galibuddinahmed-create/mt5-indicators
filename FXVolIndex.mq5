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
//|    - what this hour is usually like and when the day's usual peak |
//|      comes (1.03), from the same 20-day baseline                  |
//|    - today so far, this week (5-day vs 20-day vol) and this year  |
//|      (the 20-day vol's percentile)                                |
//|   Each row shows its key figure at the right (1.03), and a click  |
//|   on a row opens a box under the panel with its details. Every    |
//|   number is realized volatility (Rogers-Satchell variance of bid  |
//|   bars), not implied.                                             |
//|   Insight only: no alerts, signals or trades. Object prefix FXV_. |
//|   Since 1.01 it publishes Today for SmaEngulfScanner's busy-day   |
//|   alerts: terminal global variables FXV_TODAY (-1 = no reading)   |
//|   and FXV_TIME (local time, written every second); since 1.02     |
//|   also the strip's finished hours (FXV_HN, FXV_H<i>, FXV_HT<i>)   |
//|   and FXV_UPTO, so the scanner can stop after a quiet hour.       |
//|   1.05: the same as 1.03. 1.04's per-currency figures (FXV_C_*)   |
//|   and 1 s recalculation went with SmaEngulfScanner 1.31's filter. |
//|   1.06: the daily figures (5-day and 20-day vol, the week's word, |
//|   the year's rank) for each of the last ~2 years of days, written |
//|   once a day to Common\Files\FXVolIndex\<server>_daily.csv, so    |
//|   Ledger can show each trade's volatility at entry.               |
//|   Design notes: docs/FXVolIndex.md. The rules have a JavaScript   |
//|   copy in research/fxvol_test/fxv_rules.js: change both.          |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.06"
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
input bool             InpHistoryFile        = true;          // Daily figures to Common\Files\FXVolIndex\<server>_daily.csv (Ledger)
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
#define FILE_DIR       "FXVolIndex" // 1.06: the daily history file's folder in Common\Files
#define FILE_DATES     500       // 1.06: days in the history file (about 2 years of weekdays)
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
#define CONTENT_CHARS  62.0      // 46 until 1.02; 1.03 adds the figure column and the click marks
#define LABEL_CHARS    11.0
#define FIG_RIGHT      60.0      // figures end here (right-aligned)
#define MARK_AT        61.0      // the click mark, last column

//--- detail boxes (1.03): which row's box is open
#define DET_NONE       -1
#define DET_ABOUT      0
#define DET_HOUR       1
#define DET_MOVING     2
#define DET_STRIP      3
#define DET_USUAL      4         // the rows r0..r3 open DET_USUAL + i
#define DET_TODAY      5
#define DET_WEEK       6
#define DET_YEAR       7
#define DL_TEXT        0         // detail line kinds
#define DL_BAR         1         // text with a small bar at barAt chars
#define DL_CHART       2         // the 24-hour usual-day chart
#define DET_GAP        6         // px between the panel and the box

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

//--- 1.06: the daily series CalcDaily worked out, for the history file
int      g_fhDay[];               // day number (server date / 86400)
double   g_fhLng[], g_fhSht[], g_fhRatio[];
int      g_fhPairs[];             // pairs in the 20-day figure
int      g_fhN      = 0;
bool     g_fhPending = false;     // a write failed (file in use): try again on the next recalculation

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
int      g_stripIdx[STRIP_BARS];  // 1.03: the history slot each bar was read at
int      g_hH = 0;                // 1.03: slots per pair in g_hPR / g_hPE
double   g_hPE[];                 // 1.03: per pair and slot: smoothed ratio, [p * H + i], NA = none
int      g_dirSince = 0;          // 1.03: slots the current direction has held
double   g_usual[24];             // 1.03: usual level of each server clock hour, NA = none
int      g_usualN = 0;            // ... pairs in it

//--- daily
bool     g_dOk      = false;
datetime g_dCalcDay = 0;
double   g_dLong = NA, g_dShort = NA, g_dPct = NA, g_dRatio = NA, g_dRatioLag = NA;
int      g_dState = 0, g_dSeries = 0;
datetime g_dDate  = 0;
double   g_dVal[];                // 1.03: the 20-day FX vol on each date, oldest first
datetime g_dDt[];                 // ... and the dates
int      g_dValN = 0;
double   g_dDayR[5];              // 1.03: the last completed days, each against its own last 20 (oldest first)
datetime g_dDayD[5];
int      g_dDayN = 0;

//--- detail box (1.03)
int      g_detail    = DET_NONE;  // open box
int      g_detailBar = -1;        // strip bar clicked (hours back), -1 = none
string   g_dlText[];              // the box's lines, built by Det*()
color    g_dlClr[];
int      g_dlKind[];
double   g_dlBar[];               // DL_BAR: the bar's value (capped at InpExtremeFrom)
color    g_dlBarClr[];
int      g_dlN = 0;
string   g_dlTitle = "";
string   g_detKey  = "";          // what the drawn box shows, to skip identical redraws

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

   ArrayInitialize(g_usual, NA);           // 1.03: no usual day until the history is in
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
   if(id == CHARTEVENT_OBJECT_CLICK && StringFind(sparam, g_prefix) == 0)
      OnPanelClick(sparam);
  }
//+------------------------------------------------------------------+
//| 1.03: a click on a row opens its box under the panel; on another  |
//| row it switches; on the same row (or the same strip bar) or the   |
//| box's x it closes. Clicks inside the box itself do nothing.       |
//+------------------------------------------------------------------+
void OnPanelClick(const string name)
  {
   string P = g_prefix;
   if(StringFind(name, P + "d_x") == 0)     // the box's x and the area around it
     {
      g_detail = DET_NONE;
      g_detailBar = -1;
      DrawPanel();
      return;
     }
   int det = DetailOf(name);
   if(det == DET_NONE)
      return;
   int bar = -1;                            // a strip bar: hours back
   if(StringFind(name, P + "sb") == 0)
      bar = STRIP_BARS - 1 - (int)StringToInteger(StringSubstr(name, StringLen(P) + 2));
   if(g_detail == det && (det != DET_STRIP || bar < 0 || bar == g_detailBar))
     {
      g_detail = DET_NONE;
      g_detailBar = -1;
     }
   else
     {
      g_detail = det;
      g_detailBar = bar;
     }
   DrawPanel();
  }
//+------------------------------------------------------------------+
//| Which box a panel object opens; DET_NONE for the background and   |
//| the box's own objects.                                            |
//+------------------------------------------------------------------+
int DetailOf(const string name)
  {
   string s = StringSubstr(name, StringLen(g_prefix));
   if(StringFind(s, "d_") == 0)
      return(DET_NONE);
   if(StringFind(s, "hd_") == 0)
      return(DET_ABOUT);
   if(StringFind(s, "ch_") == 0)
      return(DET_HOUR);
   if(StringFind(s, "in") == 0)
      return(DET_MOVING);
   if(StringFind(s, "sl") == 0 || StringFind(s, "sn") == 0 || StringFind(s, "sb") == 0 || StringFind(s, "st_") == 0)
      return(DET_STRIP);
   if(StringLen(s) >= 2 && StringGetCharacter(s, 0) == 'r')
     {
      ushort c = StringGetCharacter(s, 1);
      if(c >= '0' && c <= '3')
         return(DET_USUAL + (c - '0'));
     }
   return(DET_NONE);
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
   else
      if(g_fhPending)
         WriteHistory();          // 1.06: the last write found the file in use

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
   g_dirSince = 0;                         // 1.03: slots the current direction has held
   for(int i = n - 1; i >= 0 && g_hDir[i] == g_dir; i--)
      g_dirSince++;
   g_hH = H;
   ArrayResize(g_hPE, H * FXV_PAIRS);
   ArrayInitialize(g_hPE, NA);
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      g_pRatio[p] = NA;
      g_pBusy[p]  = -1;
      double e = NA;
      int    busy = -1;
      bool   newest = (g_hPR[p * H + n - 1] >= 0.0);
      for(int i = 0; i < n; i++)
        {
         double v = g_hPR[p * H + i];
         if(v >= 0.0)
           {
            e = (e < 0.0 || g_smooth <= 1) ? v : e + a * (v - e);
            g_hPE[p * H + i] = e;          // 1.03: kept for the strip's details
           }
         if(e < 0.0 || !newest)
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
      if(!newest)
         continue;                         // no reading on the newest slot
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
      g_stripIdx[g_stripN]  = i;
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
   UsualProfile();
  }
//+------------------------------------------------------------------+
//| 1.03: the usual day, for the Usually row. Per pair, on its        |
//| baseline days for today: each server clock hour's RS, the days'   |
//| median (or mean, InpBaselineMethod), against an average hour of   |
//| those days (their median day total / 24), square-rooted; then the |
//| median across pairs. 1.0 = an average hour.                       |
//+------------------------------------------------------------------+
void UsualProfile()
  {
   ArrayInitialize(g_usual, NA);
   g_usualN = 0;
   if(g_kNow < 0)
      return;
   int    day = DayOfSlot(g_kNow);
   double per[];                            // [h * FXV_PAIRS + pair count]
   int    cnt[24];
   ArrayResize(per, 24 * FXV_PAIRS);
   ArrayInitialize(cnt, 0);
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      if(!g_p[p].m5ok)
         continue;
      BaselineDays(p, day);
      int n = g_p[p].nvd;
      if(n < g_minB)
         continue;
      double tot[], v[];
      ArrayResize(tot, n);
      ArrayResize(v, n);
      for(int i = 0; i < n; i++)
        {
         int s = DayStartSlot(g_p[p].vdays[i]);
         tot[i] = SumRS(p, s, s + g_perDay - 1);
        }
      double avgHour = MedianOf(tot, n) / 24.0;
      if(!(avgHour > 0.0))
         continue;
      for(int hr = 0; hr < 24; hr++)
        {
         for(int i = 0; i < n; i++)
           {
            int s = DayStartSlot(g_p[p].vdays[i]) + hr * g_perHour;
            v[i] = SumRS(p, s, s + g_perHour - 1);
           }
         double b = BaseOf(v, n);
         if(b >= 0.0)
            per[hr * FXV_PAIRS + cnt[hr]++] = MathSqrt(b / avgHour);
        }
      g_usualN++;
     }
   double row[];
   for(int hr = 0; hr < 24; hr++)
     {
      if(cnt[hr] == 0)
         continue;
      ArrayResize(row, cnt[hr]);
      ArrayCopy(row, per, 0, hr * FXV_PAIRS, cnt[hr]);
      g_usual[hr] = MedianOf(row, cnt[hr]);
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
//| Index of a pair's last D1 bar on or before day D, -1 if none.     |
//+------------------------------------------------------------------+
int D1AtOrBefore(const int p, const int D)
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
   return(lo - 1);
  }
//+------------------------------------------------------------------+
//| A pair's annualized vol (%) over its last n bars on or before day |
//| D: sqrt(260 x mean RS) x 100. NA without n bars.                  |
//+------------------------------------------------------------------+
double PairVol(const int p, const int D, const int n)
  {
   int j = D1AtOrBefore(p, D);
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
   // 1.06: with the history file, FILE_DATES more dates (older ones), so its oldest rows have a full year before them;
   // each date's figures only use bars on or before it, so the panel's are the same either way
   int M    = g_dPctN + DAILY_EXTRA + (InpHistoryFile ? FILE_DATES : 0);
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
   int    used[];
   ArrayResize(lng, cnt);
   ArrayResize(sht, cnt);
   ArrayResize(ratio, cnt);
   ArrayResize(used, cnt);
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
      used[i]  = nl;
     }
   if(cnt == 0 || lng[cnt - 1] < 0.0)
      return;

   //--- percentile: the share of the other values in the window below the newest
   int nw = 0;
   g_dPct    = YearPctAt(lng, cnt - 1, nw);
   g_dSeries = nw;

   //--- week: direction of the 5-day / 20-day ratio over the last DAILY_EXTRA dates
   int dir = WeekDirAt(ratio, cnt - 1);
   g_dLong     = lng[cnt - 1];
   g_dShort    = sht[cnt - 1];
   g_dRatio    = ratio[cnt - 1];
   g_dRatioLag = (cnt - 1 - g_dSlope >= 0) ? ratio[cnt - 1 - g_dSlope] : NA;
   g_dState    = StateOf(g_dRatio >= 1.0, dir);
   g_dDate     = (datetime)((long)g_p[ref].dDay[nd - 1] * 86400);
   g_dCalcDay  = today;
   g_dOk       = true;

   //--- 1.03: the series for THIS YEAR, and the last days for THIS WEEK
   ArrayResize(g_dVal, cnt);
   ArrayResize(g_dDt, cnt);
   for(int i = 0; i < cnt; i++)
     {
      g_dVal[i] = lng[i];
      g_dDt[i]  = (datetime)((long)g_p[ref].dDay[first + i] * 86400);
     }
   g_dValN = cnt;

   //--- 1.06: the series for the history file
   if(InpHistoryFile)
     {
      ArrayResize(g_fhDay, cnt);
      ArrayResize(g_fhLng, cnt);
      ArrayResize(g_fhSht, cnt);
      ArrayResize(g_fhRatio, cnt);
      ArrayResize(g_fhPairs, cnt);
      for(int i = 0; i < cnt; i++)
        {
         g_fhDay[i]   = g_p[ref].dDay[first + i];
         g_fhLng[i]   = lng[i];
         g_fhSht[i]   = sht[i];
         g_fhRatio[i] = ratio[i];
         g_fhPairs[i] = used[i];
        }
      g_fhN = cnt;
      WriteHistory();
     }

   g_dDayN = 0;
   for(int i = MathMax(0, nd - 5); i < nd; i++)
     {
      int    D = g_p[ref].dDay[i];
      double dr[FXV_PAIRS];
      int    m = 0;
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         if(!g_p[p].d1ok)
            continue;
         double v = DayRatio(p, D);
         if(v >= 0.0)
            dr[m++] = v;
        }
      if(m * 2 < g_nD1)
         continue;
      g_dDayR[g_dDayN] = MedianOf(dr, m);
      g_dDayD[g_dDayN] = (datetime)((long)D * 86400);
      g_dDayN++;
     }
  }
//+------------------------------------------------------------------+
//| The year's rank of lng[last]: the share of the other values in    |
//| the g_dPctN dates ending at it that are below it (0-100), NA with |
//| fewer than 2. nw: how many values the window held.                |
//+------------------------------------------------------------------+
double YearPctAt(const double &lng[], const int last, int &nw)
  {
   double win[];
   ArrayResize(win, g_dPctN);
   nw = 0;
   for(int i = MathMax(0, last + 1 - g_dPctN); i <= last; i++)
      if(lng[i] >= 0.0)
         win[nw++] = lng[i];
   if(nw < 2)
      return(NA);
   int below = 0;
   for(int i = 0; i < nw - 1; i++)
      if(win[i] < win[nw - 1])
         below++;
   return(100.0 * below / (nw - 1));
  }
//+------------------------------------------------------------------+
//| The week's direction at ratio[last]: +1 rising, -1 easing, 0 not  |
//| known, walked over the DAILY_EXTRA dates ending at it. A move     |
//| over g_dSlope dates sets it; later it changes only by more than   |
//| InpSlopeDeadband.                                                 |
//+------------------------------------------------------------------+
int WeekDirAt(const double &ratio[], const int last)
  {
   int start = MathMax(0, last + 1 - DAILY_EXTRA);
   int dir = 0;
   for(int i = start; i <= last; i++)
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
   return(dir);
  }
//+------------------------------------------------------------------+
//| 1.06: the daily history file for Ledger,                          |
//| Common\Files\FXVolIndex\<server>_daily.csv, one row per date of   |
//| the last FILE_DATES, oldest first:                                |
//|   date      server date of the newest completed D1 bar included   |
//|   vol_5d    5-day FX vol, % a year (the week box's "5 days")       |
//|   vol_20d   20-day FX vol, % a year (its "20 days")                |
//|   ratio     vol_5d / vol_20d, and week, the THIS WEEK words        |
//|   year_pct  the 20-day vol's rank among the g_dPctN dates ending   |
//|             at it, and year, the THIS YEAR words; empty without a  |
//|             full window                                            |
//|   pairs     pairs in the 20-day figure                             |
//| The figures are the panel's for each date: the same series and    |
//| rules (YearPctAt, WeekDirAt). Written through a .tmp file and      |
//| moved over the old one, so Ledger never reads half of it; if the   |
//| move fails (Ledger reading it), the next recalculation tries again.|
//+------------------------------------------------------------------+
void WriteHistory()
  {
   g_fhPending = false;
   if(!InpHistoryFile || g_fhN == 0)
      return;
   string base = FILE_DIR + "\\" + FileServer() + "_daily";
   int h = FileOpen(base + ".tmp", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE)
     {
      g_fhPending = true;
      return;
     }
   FileWriteString(h, "date,vol_5d,vol_20d,ratio,week,year_pct,year,pairs\r\n");
   for(int i = MathMax(0, g_fhN - FILE_DATES); i < g_fhN; i++)
     {
      if(g_fhLng[i] <= 0.0 || g_fhSht[i] < 0.0 || g_fhRatio[i] < 0.0)
         continue;
      int    nw  = 0;
      double pct = YearPctAt(g_fhLng, i, nw);
      bool   yr  = (nw >= g_dPctN && pct >= 0.0);
      string day = TimeToString((datetime)((long)g_fhDay[i] * 86400), TIME_DATE);
      StringReplace(day, ".", "-");
      FileWriteString(h, StringFormat("%s,%.2f,%.2f,%.3f,%s,%s,%s,%d\r\n", day, g_fhSht[i], g_fhLng[i], g_fhRatio[i],
                                      WeekText(StateOf(g_fhRatio[i] >= 1.0, WeekDirAt(g_fhRatio, i))),
                                      yr ? StringFormat("%.1f", pct) : "", yr ? YearText(YearBucket(pct)) : "", g_fhPairs[i]));
     }
   FileClose(h);
   if(!FileMove(base + ".tmp", FILE_COMMON, base + ".csv", FILE_COMMON | FILE_REWRITE))
      g_fhPending = true;
  }
//+------------------------------------------------------------------+
//| The trade server's name as a file name, e.g. "FusionMarkets-Demo" |
//| (SmaEngulfScanner's LogServer rule).                              |
//+------------------------------------------------------------------+
string FileServer()
  {
   string s = AccountInfoString(ACCOUNT_SERVER);
   if(s == "")
      return("unknown");
   string bad = "\\/:*?\"<>|";
   for(int i = 0; i < StringLen(bad); i++)
      StringReplace(s, StringSubstr(bad, i, 1), "_");
   return(s);
  }
//+------------------------------------------------------------------+
//| 1.03: one pair's day D against its own last 20 days:              |
//| sqrt(RS of D / median RS of the 20 bars before it). NA without D  |
//| or 20 bars before it.                                             |
//+------------------------------------------------------------------+
double DayRatio(const int p, const int D)
  {
   int j = D1AtOrBefore(p, D);
   if(j < 20 || g_p[p].dDay[j] != D)
      return(NA);
   double prev[20];
   for(int i = 0; i < 20; i++)
      prev[i] = g_p[p].dRs[j - 20 + i];
   double med = MedianOf(prev, 20);
   if(!(med > 0.0))
      return(NA);
   return(MathSqrt(g_p[p].dRs[j] / med));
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
               const string tip = "", const long zorder = 2)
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
   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);   // 1.03: clicks go to the highest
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
              const color border = clrNONE, const string tip = "", const long zorder = 0)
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
   ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);   // 1.03: bg 0, row hit areas 1, marks 2, the box 3-4
  }
//+------------------------------------------------------------------+
string HourText(const datetime t) { return(TimeToString(t, TIME_MINUTES)); }
//+------------------------------------------------------------------+
//| Text helpers (1.03)                                               |
//+------------------------------------------------------------------+
//| Local PC time = server time + this, in whole quarter hours.       |
//+------------------------------------------------------------------+
int LocalOff()
  {
   long off = (long)TimeLocal() - (long)TimeTradeServer();
   return((int)(MathRound(off / 900.0) * 900));
  }
//+------------------------------------------------------------------+
string LocalHM(const datetime serverT) { return(HourText((datetime)((long)serverT + LocalOff()))); }
//+------------------------------------------------------------------+
//| "17:00 MT5 · 19:00 local", or "17:00-18:00 MT5 · 19:00-20:00 local"|
//+------------------------------------------------------------------+
string Both(const datetime a, const datetime b = 0)
  {
   if(b == 0)
      return(HourText(a) + " MT5 \x00B7 " + LocalHM(a) + " local");
   return(HourText(a) + "-" + HourText(b) + " MT5 \x00B7 " + LocalHM(a) + "-" + LocalHM(b) + " local");
  }
//+------------------------------------------------------------------+
string ClockText()
  {
   int off = LocalOff();
   int m   = MathAbs(off) / 60;
   string s = StringFormat("local = MT5 %s %d h", (off < 0) ? "-" : "+", m / 60);
   if(m % 60 != 0)
      s += StringFormat(" %02d min", m % 60);
   return(s + " (your PC's clock)");
  }
//+------------------------------------------------------------------+
//| "Wed 5 Nov"                                                       |
//+------------------------------------------------------------------+
string DateText(const datetime t)
  {
   string wd[7]  = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   string mo[12] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
   MqlDateTime d;
   TimeToStruct(t, d);
   return(StringFormat("%s %d %s", wd[d.day_of_week], d.day, mo[d.mon - 1]));
  }
//+------------------------------------------------------------------+
string Lower(string s) { StringToLower(s); return(s); }
string Fx(const double v) { return(StringFormat("%.2fx", v)); }
string MedOrMean() { return((InpBaselineMethod == FXV_BASE_MEDIAN) ? "median" : "mean"); }
//+------------------------------------------------------------------+
string Pad(const string s, const int n)
  {
   string r = s;
   while(StringLen(r) < n)
      r += " ";
   return(r);
  }
//+------------------------------------------------------------------+
string Spaces(const int n)
  {
   string s = "";
   StringInit(s, MathMax(0, n), ' ');
   return(s);
  }
//+------------------------------------------------------------------+
string ModeText()
  {
   switch(g_mode)
     {
      case MODE_NODATA:  return("no pairs found");
      case MODE_LOADING: return("loading history");
      case MODE_OPENING: return("market opening");
      case MODE_CLOSED:  return("market closed");
     }
   return("live");
  }

//+------------------------------------------------------------------+
//| Usually row (1.03)                                                |
//+------------------------------------------------------------------+
//| The server clock hour the panel speaks of: the newest reading's,  |
//| or now when there is no live reading.                             |
//+------------------------------------------------------------------+
int HourNow()
  {
   datetime t = (g_mode == MODE_LIVE && g_kNow >= 0) ? SlotTime(g_kNow) : TimeTradeServer();
   return((int)(((long)t % 86400) / 3600));
  }
//+------------------------------------------------------------------+
//| The server hour that starts at 17:00 New York, the daily rollover |
//| (00:00 on New York close servers such as Fusion and FTMO). Its    |
//| spreads widen, so bid bars overstate its movement: on Fusion's    |
//| M5 bars it reads about 1.1x an average hour where close-to-close  |
//| says about 0.66x. The usual day leaves it out of the peaks.       |
//+------------------------------------------------------------------+
int RolloverHour()
  {
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);            // the server's offset from GMT
   long ny  = UsDst(DayStart(TimeGMT())) ? -4 * 3600 : -5 * 3600;
   long r   = ((17 * 3600 - ny + off) % 86400 + 86400) % 86400;
   return((int)(r / 3600));
  }
//+------------------------------------------------------------------+
//| The hour with the highest usual level; with away >= 0, hours      |
//| within 2 of it are left out (the second peak). The rollover hour  |
//| never counts. -1 = none.                                          |
//+------------------------------------------------------------------+
int UsualPeak(const int away = -1)
  {
   int best = -1, roll = RolloverHour();
   for(int h = 0; h < 24; h++)
     {
      if(g_usual[h] < 0.0 || h == roll)
         continue;
      if(away >= 0)
        {
         int d = MathAbs(h - away);
         if(MathMin(d, 24 - d) < 3)
            continue;
        }
      if(best < 0 || g_usual[h] > g_usual[best])
         best = h;
     }
   return(best);
  }
//+------------------------------------------------------------------+
int UsualLow()
  {
   int best = -1, roll = RolloverHour();
   for(int h = 0; h < 24; h++)
      if(h != roll && g_usual[h] >= 0.0 && (best < 0 || g_usual[h] < g_usual[best]))
         best = h;
   return(best);
  }
//+------------------------------------------------------------------+
string UsualWord(const int lv)
  {
   string w[6] = {"Very quiet hour", "Quiet hour", "Normal hour", "Busy hour", "Very busy hour", "Extreme hour"};
   return(w[MathMax(0, MathMin(5, lv))]);
  }
//+------------------------------------------------------------------+
//| "Busy hour · peak 19:00 local, in 2h10" / "· peak now" /          |
//| "· peak was 19:00 local"; closed: "Usually busiest 19:00 local".  |
//+------------------------------------------------------------------+
string UsualText(color &clr)
  {
   clr = CLR_MUTED;
   int hn = HourNow(), pk = UsualPeak();
   if(pk < 0 || g_usual[hn] < 0.0)
      return("\x2014");
   datetime now = TimeTradeServer();
   datetime pkT = DayStart(now) + pk * 3600;
   if(g_mode != MODE_LIVE && g_mode != MODE_OPENING)
      return("Usually busiest " + LocalHM(pkT) + " local");
   string s;
   if(hn == RolloverHour())
      s = "Rollover hour \x00B7 ";             // muted: bid bars overstate it
   else
     {
      int lv = LevelOf(g_usual[hn]);
      clr = LevelColor(lv);
      s = UsualWord(lv) + " \x00B7 ";
     }
   if(pk == hn)
      return(s + "peak now");
   if(pk > hn)
      return(s + "peak " + LocalHM(pkT) + " local, in " + MinsText(MathMax(0, (int)(((long)pkT - (long)now) / 60))));
   return(s + "peak was " + LocalHM(pkT) + " local");
  }

//+------------------------------------------------------------------+
//| Panel                                                             |
//+------------------------------------------------------------------+
//| Layout (main-font chars, CONTENT_CHARS wide):                     |
//|   title strip : FX VOLATILITY bold @0      pairs in use right@60  |
//|   chip        : arrow + LEVEL bold @0.6, " · phrase" after it     |
//|   insight     : one sentence @0                                   |
//|   strip       : "Last 12h" @0, 12 bars from @11 to @60            |
//|   rows        : label @0 muted, value @11; Usually, Today, This   |
//|                 week, This year                                   |
//|   every row   : its figure, small and muted, right-aligned @60,   |
//|                 and the click mark @61 (1.03)                     |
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
   int ph     = hdrH + gap + chipH + gap / 2 + g_lh + gap + stripH + gap / 2 + 4 * g_lh + pad;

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
   string P   = g_prefix;
   string tip = "Click for details";

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, P + "bg") < 0)
      ObjectsDeleteAll(0, P);
   MakeRect(P + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- title strip ------------------------------------------------
   MakeRect(P + "hd_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead, clrNONE, tip, 1);
   MakeRect(P + "hd_acc",   x0 + 1, y0 + 1, 3,      hdrH - 1, InpAccentColor, clrNONE, tip, 1);
   int titleY = y0 + vpad;
   MakeLabel(P + "hd_t", cx, titleY, "FX VOLATILITY", clrWhite, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
   int inUse = (g_mode == MODE_LIVE) ? g_ready : g_nM5;
   string rText = (g_nFound == FXV_PAIRS && inUse == FXV_PAIRS) ? "" : StringFormat("%d of %d", inUse, FXV_PAIRS);
   TextOrDelete(P + "hd_r", cx + CX(FIG_RIGHT), titleY + (g_lh - g_lhs) * 3 / 4, rText, CLR_WARN, g_fsS, FONT_MONO,
                ANCHOR_RIGHT_UPPER, tip);
   Mark(P + "hd_c", cx, titleY, DET_ABOUT);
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
   int ty = y + (chipH - g_lh) / 2;
   MakeRect(P + "ch_bg",  cx - CX(0.4), y, W + CX(0.8), chipH, Mix(cBg, sCol, live ? 0.18 : 0.10), clrNONE, tip, 1);
   MakeRect(P + "ch_acc", cx - CX(0.4), y, 3, chipH, sCol, clrNONE, tip, 1);
   MakeLabel(P + "ch_w", cx + CX(0.6), ty, word, sCol, InpFontSize, live ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   TextOrDelete(P + "ch_p", cx + CX(0.6 + StringLen(word) + 1), ty, phrase, Mix(sCol, CLR_TEXT, 0.25),
                InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   Fig(P + "ch_f", cx, ty, ((live || g_mode == MODE_CLOSED) && g_hN > 0) ? Fx(g_x) : "");
   Mark(P + "ch_c", cx, ty, DET_HOUR);
   y += chipH + gap / 2;

   //--- insight line ---------------------------------------------------
   MakeRect(P + "in_hit", cx - CX(0.4), y - 1, W + CX(0.8), g_lh + 2, cBg, clrNONE, tip, 1);
   MakeLabel(P + "in", cx, y, InsightText(), live ? CLR_TEXT : CLR_MUTED, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   Fig(P + "in_f", cx, y, live ? StringFormat("%d/%d busy", g_busy, g_ready) : "");
   Mark(P + "in_c", cx, y, DET_MOVING);
   y += g_lh + gap;

   //--- last 12 hours --------------------------------------------------
   bool haveHist = (g_mode >= MODE_LIVE && g_hN > 0);
   MakeRect(P + "st_hit", cx - CX(0.4), y - 1, W + CX(0.8), stripH + 2, cBg, clrNONE, tip, 1);
   MakeLabel(P + "sl", cx, y + stripH - g_lh, "Last 12h", CLR_MUTED, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   int    sx    = cx + CX(LABEL_CHARS);
   int    sr    = cx + CX(FIG_RIGHT);
   double sw    = (double)(sr - sx) / STRIP_BARS;
   int    bw    = MathMax(3, (int)MathRound(sw * 0.62));
   int    area  = stripH - 2;
   double cap   = MathMax(InpExtremeFrom, 1.5);
   int    yBot  = y + stripH - 1;
   int    yNorm = yBot - (int)MathRound(area * 1.0 / cap);
   MakeRect(P + "sn", sx, yNorm, sr - sx, 1, Mix(cBg, clrWhite, 0.18), clrNONE, tip, 1);
   for(int b = 0; b < STRIP_BARS; b++)
     {
      string nm = P + "sb" + (string)b;
      int    idx = STRIP_BARS - 1 - b;       // b = slot from the left; idx = hours back
      if(!haveHist || idx >= g_stripN)
        {
         ObjectDelete(0, nm);
         continue;
        }
      double v   = g_stripVal[idx];
      int    hh  = MathMax(2, (int)MathRound(area * MathMin(v, cap) / cap));
      int    bx  = sx + (int)MathRound(b * sw + (sw - bw) / 2.0);
      bool   sel = (g_detail == DET_STRIP && g_detailBar == idx);
      MakeRect(nm, bx, yBot - hh + 1, bw, hh, BarColor(g_stripLv[idx]), sel ? clrWhite : clrNONE,
               "Click for the last 12 hours", 2);
     }
   Mark(P + "st_c", cx, y + stripH - g_lh, DET_STRIP);
   y += stripH + gap / 2;

   //--- rows ----------------------------------------------------------------
   color  uCol  = CLR_MUTED;
   string uText = UsualText(uCol);
   int    hn    = HourNow();
   Row(0, cx, y, W, "Usually", uText, uCol, (g_usual[hn] >= 0.0 && hn != RolloverHour()) ? Fx(g_usual[hn]) : "");
   y += g_lh;

   string tdText;
   color  tdCol = CLR_MUTED;
   bool   tdOk  = false;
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
         tdOk   = true;
        }
   Row(1, cx, y, W, "Today", tdText, tdCol, tdOk ? Fx(g_today) : "");
   y += g_lh;

   string wkText = g_dOk ? WeekText(g_dState) : "\x2014";
   Row(2, cx, y, W, "This week", wkText, g_dOk ? StateColor(g_dState) : CLR_MUTED,
       (g_dOk && g_dRatio >= 0.0) ? Fx(g_dRatio) : "");
   y += g_lh;

   string yrText = "\x2014", yrFig = "";
   color  yrCol  = CLR_MUTED;
   if(g_dOk && g_dPct >= 0.0 && g_dSeries >= 20)
     {
      int yb = YearBucket(g_dPct);
      yrText = YearText(yb);
      yrCol  = YearColor(yb);
      yrFig  = Ordinal((int)MathRound(g_dPct)) + " pct";
     }
   else
      if(g_dOk)
         yrText = "Not enough history yet";
   Row(3, cx, y, W, "This year", yrText, yrCol, yrFig);

   ObjectSetInteger(0, P + "bg", OBJPROP_YSIZE, ph);
   DrawDetail(x0, y0, pw, ph, chartH);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
//| A row: a hit area for clicks, label, value, figure, click mark.   |
//| Rows r0..r3 open DET_USUAL + i.                                   |
//+------------------------------------------------------------------+
void Row(const int i, const int cx, const int y, const int W, const string label, const string value,
         const color clr, const string fig)
  {
   string P   = g_prefix + "r" + (string)i;
   string tip = "Click for details";
   MakeRect(P + "_hit", cx - CX(0.4), y, W + CX(0.8), g_lh, InpBgColor, clrNONE, tip, 1);
   MakeLabel(P + "_l", cx, y, label, CLR_MUTED, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(P + "_v", cx + CX(LABEL_CHARS), y, value, clr, InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   Fig(P + "_f", cx, y, fig);
   Mark(P + "_c", cx, y, DET_USUAL + i);
  }
//+------------------------------------------------------------------+
//| A row's figure: small, muted, right-aligned at FIG_RIGHT.         |
//+------------------------------------------------------------------+
void Fig(const string name, const int cx, const int y, const string text)
  {
   TextOrDelete(name, cx + CX(FIG_RIGHT), y + (g_lh - g_lhs) * 3 / 4, text, CLR_MUTED, g_fsS, FONT_MONO,
                ANCHOR_RIGHT_UPPER, "Click for details");
  }
//+------------------------------------------------------------------+
//| The click mark: a dim › , or an accent ‹ while the row's box is   |
//| open.                                                             |
//+------------------------------------------------------------------+
void Mark(const string name, const int cx, const int y, const int det)
  {
   bool open = (g_detail == det);
   MakeLabel(name, cx + CX(MARK_AT), y, open ? "\x2039" : "\x203A", open ? InpAccentColor : CLR_DIM,
             InpFontSize, open ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, open ? "Click to close" : "Click for details");
  }

//+------------------------------------------------------------------+
//| Detail box (1.03)                                                 |
//+------------------------------------------------------------------+
#define BAR_AT   4.0    // DL_BAR: the bar starts at this char
#define BAR_LEN  12.0   // ... and is at most this many chars long
//+------------------------------------------------------------------+
void DL(const string text, const color clr = CLR_TEXT, const int kind = DL_TEXT,
        const double bar = NA, const color barClr = clrNONE)
  {
   int i = g_dlN++;
   ArrayResize(g_dlText, g_dlN);
   ArrayResize(g_dlClr, g_dlN);
   ArrayResize(g_dlKind, g_dlN);
   ArrayResize(g_dlBar, g_dlN);
   ArrayResize(g_dlBarClr, g_dlN);
   g_dlText[i]   = text;
   g_dlClr[i]    = clr;
   g_dlKind[i]   = kind;
   g_dlBar[i]    = bar;
   g_dlBarClr[i] = barClr;
  }
//+------------------------------------------------------------------+
//| A labelled line: the label in an 11-char column, as on the panel. |
//+------------------------------------------------------------------+
void KV(const string label, const string value, const color clr = CLR_TEXT)
  {
   DL(Pad(label, (int)LABEL_CHARS) + value, clr);
  }
//+------------------------------------------------------------------+
//| A sentence wrapped to the box's width.                            |
//+------------------------------------------------------------------+
void DLWrap(const string text, const color clr = CLR_MUTED)
  {
   int    maxC = (int)CONTENT_CHARS - 1;
   string w[];
   int    n = StringSplit(text, ' ', w);
   string line = "";
   for(int i = 0; i < n; i++)
     {
      if(w[i] == "")
         continue;
      if(line != "" && StringLen(line) + 1 + StringLen(w[i]) > maxC)
        {
         DL(line, clr);
         line = "";
        }
      line += ((line == "") ? "" : " ") + w[i];
     }
   if(line != "")
      DL(line, clr);
  }
//+------------------------------------------------------------------+
void BuildDetail()
  {
   g_dlN = 0;
   g_dlTitle = "";
   switch(g_detail)
     {
      case DET_ABOUT:  DetAbout();  break;
      case DET_HOUR:   DetHour();   break;
      case DET_MOVING: DetMoving(); break;
      case DET_STRIP:  DetStrip();  break;
      case DET_USUAL:  DetUsual();  break;
      case DET_TODAY:  DetToday();  break;
      case DET_WEEK:   DetWeek();   break;
      case DET_YEAR:   DetYear();   break;
     }
  }
//+------------------------------------------------------------------+
//| The box goes under the panel, or above it when it doesn't fit     |
//| below (a bottom corner or a short chart). Its objects (FXV_d_*)   |
//| are rebuilt on every draw.                                        |
//+------------------------------------------------------------------+
void DrawDetail(const int x0, const int y0, const int pw, const int ph, const int chartH)
  {
   string P = g_prefix + "d_";
   if(g_detail == DET_NONE)
     {
      ObjectsDeleteAll(0, P);
      g_detKey = "";
      return;
     }
   BuildDetail();
   // scrolling the chart redraws the panel often: rebuild the box only when it changed
   string key = StringFormat("%d|%d|%d|%d|%d|%d|%d|", g_detail, g_detailBar, x0, y0, pw, ph, chartH) + g_dlTitle;
   for(int i = 0; i < g_dlN; i++)
      key += "|" + g_dlText[i];
   if(g_detail == DET_USUAL)                // the chart's bars
      for(int h = 0; h < 24; h++)
         key += "|" + DoubleToString(g_usual[h], 3);
   if(key == g_detKey && ObjectFind(0, P + "bg") >= 0)
      return;
   g_detKey = key;
   ObjectsDeleteAll(0, P);

   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cBorder = Mix(cBg, clrWhite, 0.16);
   int pad   = MathMax(5, CX(0.8));
   int vpad  = MathMax(2, g_lh / 4);
   int hdrH  = g_lh + 2 * vpad;
   int chH   = 3 * g_lh + 2 * g_lhs + 4;      // DL_CHART
   int bodyH = 0;
   for(int i = 0; i < g_dlN; i++)
      bodyH += (g_dlKind[i] == DL_CHART) ? chH : g_lh;
   int bh = hdrH + vpad + bodyH + pad;
   int y  = y0 + ph + DET_GAP;
   if(y + bh > chartH && y0 - DET_GAP - bh >= 0)
      y = y0 - DET_GAP - bh;
   int cx = x0 + pad;
   int W  = pw - 2 * pad;
   int rx = cx + W;

   MakeRect(P + "bg",  x0, y, pw, bh, cBg, cBorder, "", 3);
   MakeRect(P + "hd",  x0 + 1, y + 1, pw - 2, hdrH - 1, cHead, clrNONE, "", 3);
   MakeRect(P + "acc", x0 + 1, y + 1, 3, hdrH - 1, InpAccentColor, clrNONE, "", 3);
   MakeLabel(P + "t", cx, y + vpad, g_dlTitle, clrWhite, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, "", 4);
   MakeRect(P + "xr", rx - CX(2.2), y + 1, CX(2.6), hdrH - 1, cHead, clrNONE, "Close", 4);
   MakeLabel(P + "x", rx, y + vpad, "\x00D7", CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_RIGHT_UPPER, "Close", 5);

   int ly = y + hdrH + vpad;
   double cap = MathMax(InpExtremeFrom, 1.5);
   for(int i = 0; i < g_dlN; i++)
     {
      if(g_dlKind[i] == DL_CHART)
        {
         DrawUsualChart(P, cx, ly, W, chH);
         ly += chH;
         continue;
        }
      if(g_dlText[i] != "")
         MakeLabel(P + "l" + (string)i, cx, ly, g_dlText[i], g_dlClr[i], InpFontSize, FONT_MONO, ANCHOR_LEFT_UPPER, "", 4);
      if(g_dlKind[i] == DL_BAR && g_dlBar[i] >= 0.0)
        {
         int bwMax = CX(BAR_LEN) - CX(0.5);
         int bwi   = MathMax(2, (int)MathRound(bwMax * MathMin(g_dlBar[i], cap) / cap));
         int bhi   = MathMax(4, g_lh / 2);
         MakeRect(P + "b" + (string)i, cx + CX(BAR_AT), ly + (g_lh - bhi) / 2, bwi, bhi, g_dlBarClr[i], clrNONE, "", 4);
        }
      ly += g_lh;
     }
  }
//+------------------------------------------------------------------+
//| USUALLY's chart: the 24 server hours' usual level as bars, the    |
//| faint line at 1.0, this hour outlined; hour labels every 3 hours  |
//| in MT5 time and local time.                                       |
//+------------------------------------------------------------------+
void DrawUsualChart(const string P, const int cx, const int y, const int W, const int H)
  {
   int    tagW  = CX(6);
   int    x     = cx + tagW;
   int    w     = W - tagW;
   int    area  = H - 2 * g_lhs - 6;
   int    yBot  = y + area;
   double top   = 1.5;
   for(int h = 0; h < 24; h++)
      if(g_usual[h] > top)
         top = g_usual[h];
   top *= 1.05;
   double sw = (double)w / 24.0;
   int    bw = MathMax(3, (int)MathRound(sw * 0.66));
   int    hn = HourNow(), roll = RolloverHour();
   MakeRect(P + "un", x, yBot - (int)MathRound(area / top), w, 1, Mix(InpBgColor, clrWhite, 0.18), clrNONE, "", 4);
   int off = LocalOff();
   for(int h = 0; h < 24; h++)
     {
      int bx = x + (int)MathRound(h * sw + (sw - bw) / 2.0);
      if(g_usual[h] >= 0.0)
        {
         int hh = MathMax(2, (int)MathRound(area * g_usual[h] / top));
         MakeRect(P + "u" + (string)h, bx, yBot - hh + 1, bw, hh, (h == roll) ? CLR_DIM : BarColor(LevelOf(g_usual[h])),
                  (h == hn) ? clrWhite : clrNONE, "", 4);
        }
      if(h % 3 == 0)
        {
         int lx = x + (int)MathRound(h * sw + sw / 2.0);
         int lh = (int)((((long)h * 3600 + off) % 86400 + 86400) % 86400 / 3600);
         MakeLabel(P + "hm" + (string)h, lx, yBot + 3, StringFormat("%02d", h), CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_UPPER, "", 4);
         MakeLabel(P + "hl" + (string)h, lx, yBot + 3 + g_lhs, StringFormat("%02d", lh), CLR_DIM, g_fsS, FONT_MONO, ANCHOR_UPPER, "", 4);
        }
     }
   MakeLabel(P + "tm", cx, yBot + 3, "MT5", CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, "", 4);
   MakeLabel(P + "tl", cx, yBot + 3 + g_lhs, "local", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, "", 4);
  }

//+------------------------------------------------------------------+
//| The boxes                                                         |
//+------------------------------------------------------------------+
void DetAbout()
  {
   g_dlTitle = "ABOUT";
   string miss = "", noData = "";
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      if(!g_p[p].found)
         miss += ((miss == "") ? "" : ", ") + g_pairName[p] + ((g_p[p].forced != "") ? " (" + g_p[p].forced + ")" : "");
      else
         if(!g_p[p].m5ok || (g_mode == MODE_LIVE && g_pBusy[p] < 0))
            noData += ((noData == "") ? "" : ", ") + g_pairName[p];
     }
   KV("Pairs", StringFormat("%d of %d found, %d with a reading", g_nFound, FXV_PAIRS,
                            (g_mode == MODE_LIVE) ? g_ready : g_nM5));
   if(miss != "")
      DLWrap("Missing: " + miss + ". Set them in \"Broker names it can't find\".", CLR_WARN);
   if(noData != "")
      DLWrap("No reading yet: " + noData + ".", CLR_WARN);
   KV("Status", ModeText());
   string tf = EnumToString(g_tf);
   StringReplace(tf, "PERIOD_", "");
   KV("Measure", "Rogers-Satchell variance of " + tf + " and D1 bid bars");
   KV("", StringFormat("the last hour vs the same hour on %d weekdays", g_SD));
   KV("", StringFormat("(the days' %s, thin days left out)", MedOrMean()));
   if(g_hN > 0)
      KV("Last bar", Both(SlotTime(g_kNow)));
   KV("Clock", ClockText());
   bool   live = (g_mode == MODE_LIVE);
   double pub  = (live && !g_todayEarly && g_today >= 0.0) ? g_today : NA;
   long   upto = live ? (long)SlotTime(g_kNow) + g_sec : 0;
   int    fin  = 0;
   for(int i = 0; live && i < g_stripN; i++)
      if((long)g_stripHour[i] + 3600 <= upto)
         fin++;
   KV("Published", StringFormat("FXV_TODAY %s, %d finished hours", (pub >= 0.0) ? DoubleToString(pub, 2) : "-1 (none)", fin));
   KV("", "for SmaEngulfScanner's busy-day alerts");
   DLWrap("Realized volatility from bid bars, not implied volatility. Insight only: no signals, alerts or trades.");
  }
//+------------------------------------------------------------------+
void DetHour()
  {
   g_dlTitle = "THE LAST HOUR";
   if(g_hN == 0 || (g_mode != MODE_LIVE && g_mode != MODE_CLOSED))
     {
      DLWrap(InsightText(), CLR_TEXT);
      DLWrap("The last hour's activity against normal for this time of day, once the history is in.");
      return;
     }
   if(g_mode == MODE_CLOSED)
      DL("Market closed: the last session's reading.", CLR_MUTED);
   KV("Now", Fx(g_x) + " normal for this time of day: " + Lower(g_levelWord[g_lv]), LevelColor(g_lv));
   KV("Raw", StringFormat("%s before the %d-bar EMA", Fx(g_raw), g_smooth));
   string earlier = (g_xLag >= 0.0) ? StringFormat("%s %d bars ago", Fx(g_xLag), g_slope) : "";
   int iH = g_hN - 1 - g_perHour;
   if(iH >= 0)
      earlier += ((earlier != "") ? " \x00B7 " : "") + Fx(g_hSm[iH]) + " an hour ago";
   if(earlier != "")
      KV("Earlier", earlier);
   string held = (g_dirSince >= g_hN) ? "over " + MinsText(g_hN * g_sec / 60) : MinsText(g_dirSince * g_sec / 60);
   KV("Direction", StringFormat("%s for %s: %s", (g_dir >= 0) ? "rising" : "falling", held, g_statePhrase[g_st]),
      StateColor(g_st));
   KV("Pairs", StringFormat("%d read, %d busy (%.2fx or more)", g_ready, g_busy, InpBreadthThreshold));
   KV("Normal", StringFormat("the %s of the same hour on the last %d", MedOrMean(), g_SD));
   KV("", "weekdays, thin days left out");
   KV("Words", StringFormat("very quiet < %.2f \x00B7 quiet < %.2f \x00B7 normal", InpVeryQuietBelow, InpQuietBelow));
   KV("", StringFormat("busy %.2f \x00B7 very busy %.2f \x00B7 extreme %.2f", InpBusyFrom, InpVeryBusyFrom, InpExtremeFrom));
   KV("", StringFormat("a word changes %.2f past its boundary", InpWordHysteresis));
   KV("States", "heating up / cooling: above 1.0, rising / falling");
   KV("", "waking up / settling: below 1.0, rising / falling");
  }
//+------------------------------------------------------------------+
void DetMoving()
  {
   g_dlTitle = "WHO'S MOVING";
   if(g_mode != MODE_LIVE && g_mode != MODE_CLOSED)
     {
      DLWrap(InsightText(), CLR_TEXT);
      return;
     }
   if(g_mode == MODE_CLOSED)
      DL("Market closed: the last session's reading.", CLR_MUTED);
   DL(StringFormat("%d of %d pairs busy (%.2fx or more); broad from %.0f%%", g_busy, g_ready, InpBreadthThreshold,
                   InpBroadShare * 100.0));
   int ord[FXV_CCYS];
   int n = 0;
   for(int c = 0; c < FXV_CCYS; c++)
      if(g_ccyN[c] > 0)
         ord[n++] = c;
   for(int i = 0; i < n - 1; i++)                     // busiest first
      for(int j = i + 1; j < n; j++)
         if(g_ccyMed[ord[j]] > g_ccyMed[ord[i]])
           {
            int t = ord[i];
            ord[i] = ord[j];
            ord[j] = t;
           }
   for(int i = 0; i < n; i++)
     {
      int    c  = ord[i];
      int    lv = LevelOf(g_ccyMed[c]);
      string t  = StringFormat("%s %s%s  %d/%d busy  %s", g_ccy[c], Spaces((int)BAR_LEN), Fx(g_ccyMed[c]),
                               g_ccyBusy[c], g_ccyN[c], Lower(g_levelWord[lv]));
      DL(t, LevelColor(lv), DL_BAR, g_ccyMed[c], BarColor(lv));
     }
   DLWrap(StringFormat("Each currency: the median of its pairs' smoothed ratios. It is named on the panel when %d of its pairs "
                       "are busy. Pairs are never shown, only currencies.", InpLeadPairs));
  }
//+------------------------------------------------------------------+
void DetStrip()
  {
   g_dlTitle = "LAST 12 HOURS";
   if(g_stripN == 0 || g_hN == 0)
     {
      DLWrap("No hours yet: the strip fills once the history is in.");
      return;
     }
   DL("  MT5    local  reading           pairs busy", CLR_MUTED);
   int    H   = g_hH;
   double thr = InpBreadthThreshold;
   for(int idx = 0; idx < g_stripN; idx++)
     {
      int i = g_stripIdx[idx];
      int read = 0, busy = 0;
      for(int p = 0; p < FXV_PAIRS; p++)
        {
         double e = g_hPE[p * H + i];
         if(e < 0.0)
            continue;
         read++;
         if(e >= thr)
            busy++;
        }
      string tag = "";
      if(read > 0 && busy >= InpBroadShare * read)
         tag = "broad";
      else
        {
         int bestC = -1, bestB = 0;
         double bestM = 0.0;
         for(int c = 0; c < FXV_CCYS; c++)
           {
            double v[7];
            int m = 0, nb = 0;
            for(int p = 0; p < FXV_PAIRS && m < 7; p++)
              {
               if(StringFind(g_pairName[p], g_ccy[c]) < 0 || g_hPE[p * H + i] < 0.0)
                  continue;
               v[m++] = g_hPE[p * H + i];
               if(g_hPE[p * H + i] >= thr)
                  nb++;
              }
            if(m == 0 || nb < MathMin(InpLeadPairs, m))
               continue;
            double md = MedianOf(v, m);
            if(bestC < 0 || nb > bestB || (nb == bestB && md > bestM))
              {
               bestC = c;
               bestB = nb;
               bestM = md;
              }
           }
         if(bestC >= 0)
            tag = g_ccy[bestC];
        }
      datetime h0 = g_stripHour[idx];
      int      lv = g_stripLv[idx];
      string   t  = StringFormat("%s %s  %s  %s %s  %d/%d%s", (idx == g_detailBar) ? "\x203A" : " ",
                                 HourText(h0), LocalHM(h0), Pad(g_levelWord[lv], 10), Fx(g_stripVal[idx]),
                                 busy, read, (tag != "") ? " \x00B7 " + tag : "");
      DL(t, LevelColor(lv));
     }
   DLWrap("Each hour's reading at its last bar, newest first. SmaEngulfScanner's busy-day alerts stop after a finished "
          "hour from 15:00 London at 1.0 or below.");
  }
//+------------------------------------------------------------------+
void DetUsual()
  {
   g_dlTitle = "USUALLY";
   int pk = UsualPeak();
   if(g_usualN == 0 || pk < 0)
     {
      DLWrap(StringFormat("The usual day needs %d weekdays of history, as the chip does.", g_minB));
      return;
     }
   datetime d0 = DayStart(TimeTradeServer());
   int hn = HourNow(), roll = RolloverHour();
   if(g_usual[hn] >= 0.0)
     {
      int lv = LevelOf(g_usual[hn]);
      KV("This hour", Both(d0 + hn * 3600, d0 + (hn + 1) * 3600));
      if(hn == roll)
         KV("", "the rollover: bid bars overstate it (" + Fx(g_usual[hn]) + ")", CLR_MUTED);
      else
         KV("", "usually " + Fx(g_usual[hn]) + " an average hour: " + Lower(UsualWord(lv)), LevelColor(lv));
     }
   int p2 = UsualPeak(pk), lo = UsualLow();
   KV("Busiest", Both(d0 + pk * 3600, d0 + (pk + 1) * 3600) + "  " + Fx(g_usual[pk]), LevelColor(LevelOf(g_usual[pk])));
   if(p2 >= 0)
      KV("Second", Both(d0 + p2 * 3600, d0 + (p2 + 1) * 3600) + "  " + Fx(g_usual[p2]), LevelColor(LevelOf(g_usual[p2])));
   if(lo >= 0)
      KV("Quietest", Both(d0 + lo * 3600, d0 + (lo + 1) * 3600) + "  " + Fx(g_usual[lo]), LevelColor(LevelOf(g_usual[lo])));
   DL("", CLR_TEXT, DL_CHART);
   DLWrap(StringFormat("From the same %d weekdays as the chip: each hour's %s against an average hour of those days "
                       "(1.0, the faint line); this hour outlined. %d pairs. The grey bar is the rollover (%s), "
                       "left out: spreads widen then, so bid bars overstate it.", g_SD, MedOrMean(), g_usualN,
                       Both(d0 + roll * 3600)));
  }
//+------------------------------------------------------------------+
void DetToday()
  {
   g_dlTitle = "TODAY";
   if(g_hN == 0)
     {
      DLWrap(StringFormat("Today so far against normal by this time of day, from %d hours after server midnight, "
                          "once the history is in.", TODAY_MIN_HRS));
      return;
     }
   if(g_mode == MODE_CLOSED)
      DL("Market closed: the last session's day.", CLR_MUTED);
   int      s0     = DayStartSlot(DayOfSlot(g_kNow));
   datetime dStart = SlotTime(s0);
   if(g_todayEarly || g_today < 0.0)
      KV("So far", "too early: judged from " + Both(dStart + TODAY_MIN_HRS * 3600), CLR_MUTED);
   else
     {
      int lv = LevelOf(g_today);
      KV("So far", Fx(g_today) + " a normal day by this time: " + Lower(g_levelWord[lv]), LevelColor(lv));
     }
   KV("Since", Both(dStart) + " (server midnight)");
   KV("", MinsText((g_kNow - s0 + 1) * g_sec / 60) + " of bars, " + (string)g_todayN + " pairs read");
   int hi = -1, lo = -1;
   for(int i = 0; i < g_stripN; i++)
     {
      if(g_stripHour[i] < dStart)
         continue;
      if(hi < 0 || g_stripVal[i] > g_stripVal[hi])
         hi = i;
      if(lo < 0 || g_stripVal[i] < g_stripVal[lo])
         lo = i;
     }
   if(hi >= 0)
     {
      KV("Busiest", Both(g_stripHour[hi], g_stripHour[hi] + 3600) + "  " + Fx(g_stripVal[hi]), LevelColor(g_stripLv[hi]));
      KV("Quietest", Both(g_stripHour[lo], g_stripHour[lo] + 3600) + "  " + Fx(g_stripVal[lo]), LevelColor(g_stripLv[lo]));
      DL(Spaces((int)LABEL_CHARS) + "of today's hours in the last 12", CLR_MUTED);
     }
   DLWrap("SmaEngulfScanner reads this as FXV_TODAY: above its level (1.0 by default) its alerts carry on after 15:00 London.");
  }
//+------------------------------------------------------------------+
void DetWeek()
  {
   g_dlTitle = "THIS WEEK";
   if(!g_dOk)
     {
      DLWrap("The last 5 days' volatility against the last 20 days', once the D1 history is in.");
      return;
     }
   KV(StringFormat("%d days", g_dShortN), StringFormat("%.1f%% a year", g_dShort));
   KV(StringFormat("%d days", g_dLongN), StringFormat("%.1f%% a year", g_dLong));
   string lag = (g_dRatioLag >= 0.0) ? StringFormat(" \x00B7 %s %d days ago", Fx(g_dRatioLag), g_dSlope) : "";
   KV("Ratio", Fx(g_dRatio) + " now" + lag, StateColor(g_dState));
   KV("", WeekText(g_dState), StateColor(g_dState));
   if(g_dDayN > 0)
     {
      DL("Each day against its own last 20 days:", CLR_MUTED);
      for(int k = g_dDayN - 1; k >= 0; k--)
        {
         int lv = LevelOf(g_dDayR[k]);
         KV(DateText(g_dDayD[k]), Fx(g_dDayR[k]) + "  " + Lower(g_levelWord[lv]), LevelColor(lv));
        }
     }
   string agg = (InpDailyAggMethod == FXV_AGG_MEDIAN) ? "median" : ((InpDailyAggMethod == FXV_AGG_RMS) ? "RMS" : "mean");
   DLWrap(StringFormat("Vol = sqrt(260 x mean Rogers-Satchell variance of completed D1 bars) x 100, %s of %d pairs. "
                       "Rising / easing = the ratio moved more than %.2f over %d days.", agg, g_nD1, InpSlopeDeadband, g_dSlope));
  }
//+------------------------------------------------------------------+
void DetYear()
  {
   g_dlTitle = "THIS YEAR";
   if(!g_dOk)
     {
      DLWrap("Where the 20-day volatility ranks in the last year, once the D1 history is in.");
      return;
     }
   KV("Now", StringFormat("%.1f%% a year (%d-day)", g_dLong, g_dLongN));
   if(g_dPct >= 0.0)
      KV("Rank", StringFormat("%s percentile of the last %d days", Ordinal((int)MathRound(g_dPct)), g_dSeries),
         YearColor(YearBucket(g_dPct)));
   int n = g_dValN;
   if(n - 22 >= 0 && g_dVal[n - 22] >= 0.0)
      KV("Month ago", StringFormat("%.1f%% on %s", g_dVal[n - 22], DateText(g_dDt[n - 22])));
   if(n - 64 >= 0 && g_dVal[n - 64] >= 0.0)
      KV("3 months", StringFormat("%.1f%% on %s", g_dVal[n - 64], DateText(g_dDt[n - 64])));
   int lo = -1, hi = -1;
   for(int i = MathMax(0, n - g_dPctN); i < n; i++)
     {
      if(g_dVal[i] < 0.0)
         continue;
      if(lo < 0 || g_dVal[i] < g_dVal[lo])
         lo = i;
      if(hi < 0 || g_dVal[i] > g_dVal[hi])
         hi = i;
     }
   if(lo >= 0)
     {
      KV("Year low", StringFormat("%.1f%% on %s", g_dVal[lo], DateText(g_dDt[lo])), CLR_QUIET);
      KV("Year high", StringFormat("%.1f%% on %s", g_dVal[hi], DateText(g_dDt[hi])), CLR_WARN);
     }
   DL("Calmest < 10th \x00B7 calmer < 35th \x00B7 average < 65th", CLR_MUTED);
   DL("livelier < 90th \x00B7 liveliest from the 90th", CLR_MUTED);
   DLWrap("Read it against its own history: high-vol pairs like GBPJPY lift the level.");
  }
//+------------------------------------------------------------------+
