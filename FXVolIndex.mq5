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
//|    - FX 28, where is it (1.07): Day, Week and Month gauges, each  |
//|      ranked in its own past year (today so far against completed  |
//|      days of M15 sums; 5-day and 20-day vol against their year)   |
//|    - all markets (1.07): SmaEngulfScanner's other symbols in 4    |
//|      groups (SGD and MXN pairs, metals, indices, oil) beside FX   |
//|      28, each with the same Day / Week / Month gauges (1.08; 1.07 |
//|      had a grid of words). Every symbol is read against its own   |
//|      past in its own hours (its group's open slots), then the     |
//|      group's median; the FX 28's figures and everything published |
//|      are unchanged                                                |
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
//|   1.11: JP225 and AUS200 left the Indices group with              |
//|   SmaEngulfScanner 1.56 (FXV_INDICES = SES_INDICES).              |
//|   1.12: a group's Day gauge stayed empty when MT5 was still       |
//|   building its M15 bars at the first try; retried 30 s apart now. |
//|   1.13: redesigned dashboard look (card & pill layout, recessed   |
//|   chart wells, status & percentile pills) and removed Pivots.     |
//|   Design notes: docs/FXVolIndex.md. The rules have a JavaScript   |
//|   copy in research/fxvol_test/fxv_rules.js: change both.          |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.14"
#define   FXV_VERSION "1.14"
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
input bool             InpExtraPairs         = true;          // Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN (those the broker has)
input bool             InpIndices            = true;          // Add SmaEngulfScanner's 6 indices (those the broker has; 8 until 1.10)
input bool             InpOil                = true;          // Add oil, XTIUSD and XBRUSD (those the broker has)
#include <DashGrid.mqh>            // 1.14: 3x2 single-chart dashboard dock layout

input group "Display"
input ENUM_DASH_SLOT   InpDashSlot           = DASH_OFF;      // Dashboard slot (0 = standalone)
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

#define FXV_PAIRS      28        // the FX 28: g_p[0..27], the headline and everything published
#define FXV_CCYS       8
//--- 1.07: SmaEngulfScanner's other symbols, in groups after the FX 28 (g_p[28..])
#define FXV_EXTRA      "AUDSGD,CHFSGD,EURSGD,GBPSGD,NZDSGD,SGDJPY,USDSGD,XAUUSD,XAUEUR,XAUAUD,XAGUSD,USDMXN,EURMXN" // = SES_EXTRA
#define FXV_INDICES    "US500,NAS100,US30,US2000,GER40,UK100"                 // = SES_INDICES
#define FXV_OIL        "XTIUSD,XBRUSD"                                       // = SES_OIL
#define MAX_SYM        64
#define NGROUPS        5
#define G_FX           0         // FX 28
#define G_OFX          1         // the SGD and MXN pairs
#define G_METAL        2         // gold (XAU crosses, folded into one value) and silver
#define G_INDEX        3         // the 6 indices (8 until 1.10)
#define G_OIL          4         // WTI and Brent
#define DAY_DIST       250       // 1.07: completed days the Day gauge ranks today against
#define DAY_DIST_MIN   60        // ... fewer than this: no Day percentile yet
#define DD_QUICK       20        // 1.12: tries 30 s apart while a group's M15 history isn't in, then every 10 minutes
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
#define CLR_LIVE       C'56,204,140'
#define CONTENT_CHARS  62.0      // 46 until 1.02; 1.03 adds the figure column and the click marks
#define LABEL_CHARS    11.0
#define FIG_RIGHT      59.8      // figures end here (right-aligned)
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
#define DET_YEAR       7         // 1.07: the Month gauge's box (THIS YEAR until 1.06)
#define DET_GROUP      8         // 1.07: grid rows gr0..gr4 open DET_GROUP + g
#define GAUGE_AT       30.0      // 1.07: gauges run from this char ...
#define GAUGE_LEN      20.5      // ... for this many chars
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
   int               grp;       // 1.07: group (G_*)
   bool              isIndex;   // 1.07: found through IndexSessions' index and oil aliases
   double            cc[];      // 1.07: squared close-to-close log move per slot (consecutive bars only)
   uchar             hst[24];   // 1.07: each server hour: 0 open, 1 closed, 2 reopen, 3 spread spike
   double            now;       // 1.07: hourly ratio now (smoothed), NA = none or closed
   double            today;     // 1.07: today so far vs normal by this time, NA = none
   double            p5, p20;   // 1.07: 5-day / 20-day vol's rank in its own year, NA = none
   double            v5, v20;   // 1.07: 5-day / 20-day vol, % a year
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

FxvPair  g_p[MAX_SYM];             // 1.07: the FX 28 at 0..27, then the other groups' symbols
int      g_nSym     = FXV_PAIRS;
string   g_prefix   = "FXV_";

//--- 1.07: groups
string   g_gName[NGROUPS]  = {"FX 28", "SGD \x00B7 MXN", "Metals", "Indices", "Oil"};
string   g_gTitle[NGROUPS] = {"FX 28", "SGD \x00B7 MXN", "METALS", "INDICES", "OIL"};
uchar    g_openG[];                // open slots per group 1..4: [g * g_N + k]
int      g_gFound[NGROUPS], g_gM5[NGROUPS], g_gD1[NGROUPS];
int      g_gLast[NGROUPS];         // the group's newest open slot, -1 = none
bool     g_gOpenNow[NGROUPS];      // an open slot in the last hour
bool     g_gEarly[NGROUPS];        // its Today is not judged yet (first 2 hours of the server day)
double   g_gNow[NGROUPS], g_gToday[NGROUPS], g_gP5[NGROUPS], g_gP20[NGROUPS];
double   g_gUsual[];               // usual day per group: [g * 24 + h], NA = none
string   g_gMissing[NGROUPS];
bool     g_mdOk      = false;      // the groups' daily figures are in
datetime g_mdCalcDay = 0;
double   g_dPct5     = NA;         // FX 28's 5-day vol rank in the year (the Week gauge)
double   g_ddG[];                  // 1.08: each group's completed-day ratios (M15 sums), [g * DAY_DIST + i], oldest first
int      g_ddGN[NGROUPS];          // ... how many (FX 28's: the Day gauge since 1.07)
datetime g_ddGFirst[NGROUPS], g_ddGLast[NGROUPS];
datetime g_ddCalcDay = 0;
datetime g_ddTry     = 0;          // local time of the last try
bool     g_ddPend[NGROUPS];        // 1.12: a member's M15 history was missing or short at the last try
int      g_ddTries   = 0;          // 1.12: tries since the server day's first
bool     g_ddLogged  = false;      // 1.12: "Day yardsticks in" printed
bool     g_ddWarned  = false;      // 1.12: "still loading" printed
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
int      g_fs  = 9, g_fsS = 7;
double   g_contentChars = CONTENT_CHARS;
double   g_labelChars   = LABEL_CHARS;
double   g_gaugeAt      = GAUGE_AT;
double   g_gaugeLen     = GAUGE_LEN;
double   g_figRight     = FIG_RIGHT;
double   g_markAt       = MARK_AT;
int      g_grpTop = 0, g_grpVis = NGROUPS, g_grpTotal = 1;
int      g_tx = 0, g_ty = 0, g_tw = 0, g_th = 0;
int      g_lastMx = 0, g_lastMy = 0, g_lastCW = 0, g_lastCH = 0;
string   g_lastDrawSig = "";

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   if(InpDashSlot != DASH_OFF)
      DashInitChart(InpDashSlot);
   else
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   IndicatorSetString(INDICATOR_SHORTNAME, "FX Volatility");

   CheckSettings();
   LoadBrokerSymbols();
   ResolvePairs();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);

   ArrayInitialize(g_usual, NA);           // 1.03: no usual day until the history is in
   for(int g = 0; g < NGROUPS; g++)        // 1.07: no group figures until theirs are in
     {
      g_gNow[g]     = NA;
      g_gToday[g]   = NA;
      g_gP5[g]      = NA;
      g_gP20[g]     = NA;
      g_gLast[g]    = -1;
      g_gOpenNow[g] = false;
      g_gEarly[g]   = false;
      g_gM5[g]      = 0;
      g_gD1[g]      = 0;
     }
   ArrayResize(g_gUsual, NGROUPS * 24);
   ArrayInitialize(g_gUsual, NA);
   ArrayInitialize(g_ddPend, false);       // 1.12
   g_ddTries  = 0;
   g_ddLogged = false;
   g_ddWarned = false;
   g_initTime = TimeLocal();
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
   // 1-second resize watchdog in dock mode so all 6 tiles stay aligned
   if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
      DrawPanel();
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
void ScrollGroups(const int delta)
  {
   int maxTop = MathMax(0, g_grpTotal - g_grpVis);
   int top    = MathMax(0, MathMin(maxTop, g_grpTop + delta));
   if(top == g_grpTop)
      return;
   g_grpTop = top;
   g_lastDrawSig = "";
   DrawPanel();
  }
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      g_lastMx = (int)lparam;
      g_lastMy = (int)dparam;
      return;
     }
   if(id == CHARTEVENT_MOUSE_WHEEL && InpDashSlot != DASH_OFF)
     {
      int mx = 0, my = 0;
      DashWheelXY(lparam, g_lastMx, g_lastMy, mx, my);
      if(DashHitTile(mx, my, g_tx, g_ty, g_tw, g_th))
         ScrollGroups((dparam > 0) ? -1 : 1);
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(InpDashSlot != DASH_OFF)
        {
         if(!DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
            return;
        }
      DrawPanel();                         // keep it in its corner
      return;
     }
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix + "bg")
     {
      g_lastDrawSig = "";
      DrawPanel();
      return;
     }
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
   if(name == P + "g_up" || name == P + "g_up_t")
     {
      ScrollGroups(-1);
      return;
     }
   if(name == P + "g_dn" || name == P + "g_dn_t")
     {
      ScrollGroups(1);
      return;
     }
   if(StringFind(name, P + "d_x") == 0)     // the box's x and the area around it
     {
      g_detail = DET_NONE;
      g_detailBar = -1;
      g_lastDrawSig = "";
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
   if(StringLen(s) >= 3 && (StringFind(s, "gr") == 0 || StringFind(s, "gh") == 0))   // 1.08: a group's section
     {
      ushort c = StringGetCharacter(s, 2);
      if(c >= '0' && c < '0' + NGROUPS)
         return(DET_GROUP + (c - '0'));
     }
   if(StringFind(s, "wh_") == 0)                         // 1.08: FX 28's section header: its currencies
      return(DET_GROUP + G_FX);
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
//| 1.07: an index or oil symbol: the forced name alone, else its name |
//| and IndexSessions' aliases, with the suffix input, bare, then with |
//| any suffix the broker uses (SesCompanion's ResolveIndex, which is  |
//| SmaEngulfScanner's ResolveIndexRow).                               |
//+------------------------------------------------------------------+
void AddCand(string &arr[], int &n, const string c)
  {
   string t = Trim(c);
   if(t == "")
      return;
   for(int k = 0; k < n; k++)
      if(Upper(arr[k]) == Upper(t))
         return;
   ArrayResize(arr, n + 1);
   arr[n] = t;
   n++;
  }
//+------------------------------------------------------------------+
bool ResolveIndexSym(const int p)
  {
   string sym = "";
   if(g_p[p].forced != "")
      TrySymbol(g_p[p].forced, sym);
   else
     {
      string cands[];
      int nc = 0;
      AddCand(cands, nc, g_p[p].name);
      int known = KnownIndex(g_p[p].name);
      if(known >= 0)
        {
         AddCand(cands, nc, g_kName[known]);
         string a[];
         int na = StringSplit(g_kAlias[known], ',', a);
         for(int j = 0; j < na; j++)
            AddCand(cands, nc, a[j]);
        }
      string sfx = Trim(InpSymbolSuffix);
      for(int k = 0; k < nc && sym == ""; k++)
        {
         if(sfx != "" && TrySymbol(cands[k] + sfx, sym))
            break;
         TrySymbol(cands[k], sym);
        }
      for(int k = 0; k < nc && sym == ""; k++)
         ScanSymbol(cands[k], sym);
     }
   if(sym == "")
      return(false);
   if(!SymbolSelect(sym, true))
     {
      PrintFormat("FXV: %s found as %s but it can't be added to Market Watch (error %d)", g_p[p].name, sym, GetLastError());
      return(false);
     }
   g_p[p].sym = sym;
   return(true);
  }
//+------------------------------------------------------------------+
//| 1.07: the group of one of the extra pairs: gold and silver are    |
//| Metals, the rest (SGD and MXN pairs) SGD + MXN.                   |
//+------------------------------------------------------------------+
int ExtraGroup(const string name)
  {
   if(StringFind(name, "XAU") == 0 || StringFind(name, "XAG") == 0)
      return(G_METAL);
   return(G_OFX);
  }
//+------------------------------------------------------------------+
//| The FX 28 at 0..27 (as until 1.06), then with the inputs on the   |
//| extra pairs, the indices and oil (1.07). g_nFound counts the FX   |
//| 28 only: the headline waits for them alone.                       |
//+------------------------------------------------------------------+
void ResolvePairs()
  {
   string map[];
   int nm = StringSplit(InpSymbolMap, ',', map);
   g_nFound = 0;
   string missing = "";

   string names[];
   int    grps[];
   bool   idx[];
   int    n = 0;
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      ArrayResize(names, n + 1);
      ArrayResize(grps, n + 1);
      ArrayResize(idx, n + 1);
      names[n] = g_pairName[p];
      grps[n]  = G_FX;
      idx[n]   = false;
      n++;
     }
   string lists[3];
   lists[0] = InpExtraPairs ? FXV_EXTRA : "";
   lists[1] = InpIndices ? FXV_INDICES : "";
   lists[2] = InpOil ? FXV_OIL : "";
   for(int l = 0; l < 3; l++)
     {
      string a[];
      int na = StringSplit(lists[l], ',', a);
      for(int j = 0; j < na && n < MAX_SYM; j++)
        {
         ArrayResize(names, n + 1);
         ArrayResize(grps, n + 1);
         ArrayResize(idx, n + 1);
         names[n] = Upper(Trim(a[j]));
         grps[n]  = (l == 0) ? ExtraGroup(names[n]) : ((l == 1) ? G_INDEX : G_OIL);
         idx[n]   = (l > 0);
         n++;
        }
     }
   g_nSym = n;
   for(int g = 0; g < NGROUPS; g++)
     {
      g_gFound[g]   = 0;
      g_gMissing[g] = "";
     }

   for(int p = 0; p < g_nSym; p++)
     {
      g_p[p].name    = names[p];
      g_p[p].grp     = grps[p];
      g_p[p].isIndex = idx[p];
      g_p[p].forced  = "";
      g_p[p].sym     = "";
      g_p[p].m5ok    = false;
      g_p[p].d1ok    = false;
      g_p[p].bday    = -1;
      g_p[p].nvd     = 0;
      g_p[p].now     = NA;
      g_p[p].today   = NA;
      g_p[p].p5      = NA;
      g_p[p].p20     = NA;
      g_p[p].v5      = NA;
      g_p[p].v20     = NA;
      ArrayInitialize(g_p[p].hst, 0);
      for(int j = 0; j < nm; j++)
        {
         string t = Trim(map[j]);
         int eq = StringFind(t, "=");
         if(eq > 0 && Upper(Trim(StringSubstr(t, 0, eq))) == names[p])
            g_p[p].forced = Trim(StringSubstr(t, eq + 1));
        }
      g_p[p].found = g_p[p].isIndex ? ResolveIndexSym(p) : ResolvePair(p);
      if(g_p[p].found)
        {
         g_gFound[g_p[p].grp]++;
         if(p < FXV_PAIRS)
            g_nFound++;
        }
      else
        {
         g_gMissing[g_p[p].grp] += ((g_gMissing[g_p[p].grp] == "") ? "" : ", ") + names[p] +
                                   ((g_p[p].forced != "") ? " (" + g_p[p].forced + ")" : "");
         if(p < FXV_PAIRS)
            missing += ((missing == "") ? "" : ", ") + names[p];
        }
     }
   if(missing != "")
      PrintFormat("FXV: %d of %d pairs found; missing: %s", g_nFound, FXV_PAIRS, missing);
   for(int g = 1; g < NGROUPS; g++)
      if(g_gMissing[g] != "")
         PrintFormat("FXV: %s: not at this broker: %s", g_gName[g], g_gMissing[g]);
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
   bool   fx   = (g_p[p].grp == G_FX);     // 1.07: the FX 28 use the FX open slots, the others their group's
   int    base = g_p[p].grp * g_N;
   for(int j = k - g_W + 1; j <= k; j++)
     {
      if(j < 0 || (fx ? g_open[j] : g_openG[base + j]) == 0)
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
   ArrayInitialize(g_gM5, 0);
   for(int p = 0; p < g_nSym; p++)                 // 1.07: every symbol; the FX 28 count for the headline
     {
      if(!g_p[p].found)
         continue;
      int got = LoadPairM5(p, S, timedOut);
      if(got > 0)
        {
         g_gM5[g_p[p].grp]++;
         if(p < FXV_PAIRS)
            g_nM5++;
         bars += got;
        }
     }

   if(!g_dOk || DayStart(now) != g_dCalcDay)
      CalcDaily(now);
   else
      if(g_fhPending)
         WriteHistory();          // 1.06: the last write found the file in use
   if(!g_mdOk || DayStart(now) != g_mdCalcDay)
      CalcMarketsDaily(now);      // 1.07: each symbol's week and month
   if((DayDistShort() && TimeLocal() - g_ddTry >= ((g_ddTries < DD_QUICK) ? 30 : 600)) || DayStart(now) != g_ddCalcDay)
      CalcDayDist(now);           // completed days for the Day gauges (1.07 FX 28, 1.08 every group); M15 history retried (1.12: 30 s)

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
   BuildMarkets();                // 1.07: the other groups, whether or not the FX 28 are in yet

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
   ArrayResize(g_p[p].cc, g_N);
   ArrayInitialize(g_p[p].rs, 0.0);
   ArrayInitialize(g_p[p].has, 0);
   ArrayInitialize(g_p[p].cc, 0.0);
   int    prevK = -2;
   double prevC = 0.0;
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
      if(k == prevK + 1 && prevC > 0.0)               // 1.07: close-to-close between consecutive bars
         g_p[p].cc[k] = MathPow(MathLog(r[i].close / prevC), 2);
      prevK = k;
      prevC = r[i].close;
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
         g_p[p].today = v;                 // 1.07: for the FX 28 box's currencies
         if(v >= 0.0)
            tr[g_todayN++] = v;
        }
      g_today = MedianOf(tr, g_todayN);
     }
   for(int p = 0; p < FXV_PAIRS; p++)
     {
      g_p[p].now = g_pRatio[p];            // 1.07: the same, for the hour
      if(g_todayEarly)
         g_p[p].today = NA;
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
//| 1.07: the other groups (SGD + MXN, Metals, Indices, Oil). Each     |
//| symbol is read against its own past only, in its own hours:       |
//|  - open slots per group: half its loaded symbols have a bar, so a |
//|    symbol's window and baseline count only the group's open time  |
//|    (RvOpen) and a symbol that is shut while the group trades has  |
//|    no reading then (its baseline at those slots is 0);            |
//|  - now: the hourly ratio (PairRatio) at the group's newest open   |
//|    slot, smoothed with the chip's EMA over its last open slots;   |
//|  - today: PairToday at that slot, from 2 hours into the day;      |
//|  - hours (HourStates): closed, reopen and spread-spike hours from |
//|    its own bars, left out of its usual day (SymUsual).            |
//| Group values are medians (GroupMedian, gold folded). The FX 28's  |
//| engine is not touched.                                            |
//+------------------------------------------------------------------+
void BuildMarkets()
  {
   ArrayResize(g_openG, NGROUPS * g_N);
   ArrayInitialize(g_openG, 0);
   ArrayResize(g_gUsual, NGROUPS * 24);
   ArrayInitialize(g_gUsual, NA);
   for(int g = 1; g < NGROUPS; g++)
     {
      g_gLast[g]    = -1;
      g_gOpenNow[g] = false;
      g_gEarly[g]   = false;
      g_gNow[g]     = NA;
      g_gToday[g]   = NA;
      if(g_gM5[g] == 0)
         continue;
      int base = g * g_N;
      for(int k = 0; k <= g_last; k++)
        {
         int c = 0;
         for(int p = FXV_PAIRS; p < g_nSym; p++)
            if(g_p[p].grp == g && g_p[p].m5ok && g_p[p].has[k] != 0)
               c++;
         g_openG[base + k] = (uchar)((c * 2 >= g_gM5[g]) ? 1 : 0);
        }
      for(int k = g_last; k >= MathMax(0, g_last - WALK_DAYS * g_perDay); k--)
         if(g_openG[base + k] != 0)
           {
            g_gLast[g] = k;
            break;
           }
      g_gOpenNow[g] = (g_gLast[g] >= 0 && g_gLast[g] >= g_last - g_perHour + 1);
     }

   double nowV[MAX_SYM], todayV[MAX_SYM];
   ArrayInitialize(nowV, NA);
   ArrayInitialize(todayV, NA);
   double a = 2.0 / (g_smooth + 1.0);
   for(int p = FXV_PAIRS; p < g_nSym; p++)
     {
      g_p[p].now   = NA;
      g_p[p].today = NA;
      int g = g_p[p].grp;
      if(!g_p[p].m5ok || g_gLast[g] < 0)
         continue;
      HourStates(p);
      int kNow = g_gLast[g];
      if(PairRatio(p, kNow) >= 0.0)           // shut while the group trades: no reading
        {
         double vals[];
         int    nv = 0;
         int    base = g * g_N;
         for(int k = kNow; k >= MathMax(0, kNow - g_perDay) && nv < 2 * g_perHour; k--)
           {
            if(g_openG[base + k] == 0)
               continue;
            double r = PairRatio(p, k);
            if(r < 0.0)
               break;
            ArrayResize(vals, nv + 1);
            vals[nv++] = r;
           }
         double e = NA;
         for(int i = nv - 1; i >= 0; i--)
            e = (e < 0.0 || g_smooth <= 1) ? vals[i] : e + a * (vals[i] - e);
         g_p[p].now = e;
        }
      int s0 = DayStartSlot(DayOfSlot(kNow));
      if(kNow - s0 + 1 >= TODAY_MIN_HRS * g_perHour)
         g_p[p].today = PairToday(p, kNow);
      else
         g_gEarly[g] = true;
      nowV[p]   = g_p[p].now;
      todayV[p] = g_p[p].today;
     }
   for(int g = 1; g < NGROUPS; g++)
     {
      if(g_gLast[g] < 0)
         continue;
      g_gNow[g]   = GroupMedian(g, nowV);
      g_gToday[g] = GroupMedian(g, todayV);
      // usual day: the median of the members' usual hours
      int    day = DayOfSlot(g_gLast[g]);
      double prof[MAX_SYM * 24];
      for(int p = FXV_PAIRS; p < g_nSym; p++)
        {
         for(int h = 0; h < 24; h++)
            prof[p * 24 + h] = NA;
         if(g_p[p].grp == g && g_p[p].m5ok)
            SymUsual(p, day, prof);
        }
      double col[MAX_SYM];
      for(int h = 0; h < 24; h++)
        {
         ArrayInitialize(col, NA);
         for(int p = FXV_PAIRS; p < g_nSym; p++)
            col[p] = prof[p * 24 + h];
         g_gUsual[g * 24 + h] = GroupMedian(g, col);
        }
     }
  }
//+------------------------------------------------------------------+
//| 1.07: a symbol's hours over the last 20 weekdays on the grid:     |
//| closed (a bar on fewer than half the days), reopen (the first     |
//| open hour after a closed one), spread spike (its RS / close-to-   |
//| close above 1.4x the symbol's median over its open hours: wide    |
//| spreads at a break, as FX's rollover). Research R2: gold, the US  |
//| indices, JP225 and WTI shut at 00:00 MT5 and reopen at 01:00 with |
//| spreads 2.0-2.5x; GER40 and UK100 shut 23:00-02:00, Brent         |
//| 00:00-02:00.                                                      |
//+------------------------------------------------------------------+
void HourStates(const int p)
  {
   ArrayInitialize(g_p[p].hst, 0);
   int    seen[24];
   double rsH[24], ccH[24];
   ArrayInitialize(seen, 0);
   ArrayInitialize(rsH, 0.0);
   ArrayInitialize(ccH, 0.0);
   int nd = 0;
   for(int d = DayOfSlot(g_last) - 1; nd < 20 && DayStartSlot(d) >= 0; d--)
     {
      if(!WeekdayNo(d))
         continue;
      int s0 = DayStartSlot(d);
      bool any = false;
      for(int h = 0; h < 24; h++)
        {
         bool hb = false;
         for(int q = 0; q < g_perHour; q++)
           {
            int k = s0 + h * g_perHour + q;
            if(k >= g_N || g_p[p].has[k] == 0)
               continue;
            hb = true;
            rsH[h] += g_p[p].rs[k];
            ccH[h] += g_p[p].cc[k];
           }
         if(hb)
           {
            seen[h]++;
            any = true;
           }
        }
      if(any)
         nd++;
     }
   if(nd == 0)
      return;
   double ratio[24], ok[24];
   int    no = 0;
   for(int h = 0; h < 24; h++)
     {
      if(seen[h] * 2 < nd)
         g_p[p].hst[h] = 1;
      ratio[h] = (g_p[p].hst[h] == 0 && ccH[h] > 0.0) ? rsH[h] / ccH[h] : NA;
      if(ratio[h] >= 0.0)
         ok[no++] = ratio[h];
     }
   for(int h = 0; h < 24; h++)
      if(g_p[p].hst[h] == 0 && g_p[p].hst[(h + 23) % 24] == 1)
         g_p[p].hst[h] = 2;
   double md = MedianOf(ok, no);
   for(int h = 0; h < 24; h++)
      if(g_p[p].hst[h] == 0 && md > 0.0 && ratio[h] > 1.4 * md)
         g_p[p].hst[h] = 3;
  }
//+------------------------------------------------------------------+
//| 1.07: a symbol's usual day for "today" = day: each open hour's RS |
//| on its baseline days (their median or mean, InpBaselineMethod)    |
//| against an average open hour of those days (median day total /   |
//| its open hours), square-rooted, into prof[p * 24 + h]. Closed,    |
//| reopen and spike hours stay NA.                                   |
//+------------------------------------------------------------------+
void SymUsual(const int p, const int day, double &prof[])
  {
   BaselineDays(p, day);
   int n = g_p[p].nvd;
   if(n < g_minB)
      return;
   int openH = 0;
   for(int h = 0; h < 24; h++)
      if(g_p[p].hst[h] != 1)
         openH++;
   if(openH == 0)
      return;
   double tot[], v[];
   ArrayResize(tot, n);
   ArrayResize(v, n);
   for(int i = 0; i < n; i++)
     {
      int s = DayStartSlot(g_p[p].vdays[i]);
      tot[i] = SumRS(p, s, s + g_perDay - 1);
     }
   double avgHour = MedianOf(tot, n) / openH;
   if(!(avgHour > 0.0))
      return;
   for(int h = 0; h < 24; h++)
     {
      if(g_p[p].hst[h] != 0)
         continue;
      for(int i = 0; i < n; i++)
        {
         int s = DayStartSlot(g_p[p].vdays[i]) + h * g_perHour;
         v[i] = SumRS(p, s, s + g_perHour - 1);
        }
      double b = BaseOf(v, n);
      if(b >= 0.0)
         prof[p * 24 + h] = MathSqrt(b / avgHour);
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
   int nw5 = 0;
   g_dPct5   = YearPctAt(sht, cnt - 1, nw5);  // 1.07: the Week gauge, the 5-day vol's rank the same way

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
//| 1.07: one symbol's 5-day and 20-day vol (% a year, RS of its own  |
//| completed D1 bars) and their ranks among its own last g_dPctN     |
//| dates (YearPctAt, as the Month gauge). Fewer than DAY_DIST_MIN    |
//| dates: no rank. The FX 28 keep RS alone, and so do the others:    |
//| counting the gap from the previous close changed no symbol's      |
//| ranks much (rank agreement 0.95-1.00 on 500 dates, the docs).     |
//+------------------------------------------------------------------+
void SymDaily(const int p)
  {
   g_p[p].p5 = NA;
   g_p[p].p20 = NA;
   g_p[p].v5 = NA;
   g_p[p].v20 = NA;
   if(!g_p[p].d1ok)
      return;
   int n    = ArraySize(g_p[p].dRs);
   int from = MathMax(g_dLongN - 1, n - g_dPctN);
   int L    = n - from;
   if(L < 1)
      return;
   double s5[], s20[];
   ArrayResize(s5, L);
   ArrayResize(s20, L);
   for(int i = 0; i < L; i++)
     {
      int    j = from + i;
      double a = 0.0, b = 0.0;
      for(int k = j - g_dLongN + 1; k <= j; k++)
         a += g_p[p].dRs[k];
      for(int k = j - g_dShortN + 1; k <= j; k++)
         b += g_p[p].dRs[k];
      s20[i] = MathSqrt(260.0 * a / g_dLongN) * 100.0;
      s5[i]  = MathSqrt(260.0 * b / g_dShortN) * 100.0;
     }
   g_p[p].v20 = s20[L - 1];
   g_p[p].v5  = s5[L - 1];
   if(L < DAY_DIST_MIN)
      return;
   int nw = 0;
   g_p[p].p20 = YearPctAt(s20, L - 1, nw);
   g_p[p].p5  = YearPctAt(s5, L - 1, nw);
  }
//+------------------------------------------------------------------+
//| 1.07: the median of a group's values (vals[p], NA = none). In     |
//| Metals gold's crosses are folded into one value first (their      |
//| daily volatility moves together, 0.98), so gold and silver count  |
//| the same.                                                         |
//+------------------------------------------------------------------+
double GroupMedian(const int g, const double &vals[])
  {
   double v[MAX_SYM], gold[MAX_SYM];
   int    n = 0, ng = 0;
   for(int p = 0; p < g_nSym; p++)
     {
      if(g_p[p].grp != g || vals[p] < 0.0)
         continue;
      if(g == G_METAL && StringFind(g_p[p].name, "XAU") == 0)
         gold[ng++] = vals[p];
      else
         v[n++] = vals[p];
     }
   if(ng > 0)
      v[n++] = MedianOf(gold, ng);
   return(MedianOf(v, n));
  }
//+------------------------------------------------------------------+
//| 1.07: each symbol's week and month (SymDaily), the groups' ranks  |
//| (GroupMedian), once a server day. The FX 28's D1 bars come from   |
//| CalcDaily; the others' are loaded here.                           |
//+------------------------------------------------------------------+
void CalcMarketsDaily(const datetime now)
  {
   datetime today = DayStart(now);
   int need = (g_dPctN + g_dLongN + 15) * 7 / 5 + 2;
   ArrayInitialize(g_gD1, 0);
   for(int p = 0; p < g_nSym; p++)
     {
      if(!g_p[p].found)
         continue;
      if(p >= FXV_PAIRS)
         LoadPairD1(p, today, need);
      SymDaily(p);
      if(g_p[p].v20 >= 0.0)
         g_gD1[g_p[p].grp]++;
     }
   double p5[MAX_SYM], p20[MAX_SYM];
   for(int p = 0; p < g_nSym; p++)
     {
      p5[p]  = g_p[p].p5;
      p20[p] = g_p[p].p20;
     }
   bool all = true;
   for(int g = 1; g < NGROUPS; g++)
     {
      g_gP5[g]  = GroupMedian(g, p5);
      g_gP20[g] = GroupMedian(g, p20);
      if(g_gFound[g] > 0 && g_gD1[g] == 0)
         all = false;                             // still loading: try again next recalculation
     }
   g_mdOk      = all && g_dOk;
   g_mdCalcDay = today;
  }
//+------------------------------------------------------------------+
//| 1.07: the Day gauge's yardstick. For each FX 28 pair, each        |
//| completed server day's RS summed over its M15 bars, against the   |
//| median of the 20 days before it, square-rooted; the market's day  |
//| is the median of the pairs (half of them at least). Today's       |
//| reading (M5 sums vs normal by this time) is ranked among the last |
//| DAY_DIST of these. Built from intraday sums, not single D1 bars:  |
//| against D1 bars today bunched in the middle (research R4, the     |
//| docs). Once a server day.                                         |
//| 1.12: MT5 may still be building a symbol's M15 bars when asked    |
//| (on 4 Dec the SGD, MXN and metal symbols' were built at the       |
//| second try, and their Day gauges stayed empty until the third,    |
//| 20 minutes after loading). A symbol with no bars, or whose first  |
//| bar comes well after the first one asked for, marks its group     |
//| pending; pending or short groups are retried 30 s later (Recalc), |
//| only their own symbols, and a group's yardstick is only replaced  |
//| by one at least as long.                                          |
//+------------------------------------------------------------------+
void CalcDayDist(const datetime now)
  {
   g_ddTry = TimeLocal();
   datetime today = DayStart(now);
   datetime from  = today - (datetime)((DAY_DIST + 30) * 7 / 5 + 7) * 86400;
   bool     newDay = (today != g_ddCalcDay);
   if(newDay)
      g_ddTries = 0;
   bool     want[NGROUPS];
   for(int g = 0; g < NGROUPS; g++)
     {
      want[g] = newDay || g_ddPend[g] || g_ddGN[g] < DAY_DIST_MIN;
      if(want[g])
         g_ddPend[g] = false;
     }
   int      dDay[];                               // per symbol, flattened: day numbers ...
   double   dRat[];                               // ... and day ratios
   int      start[MAX_SYM], len[MAX_SYM];
   ArrayInitialize(start, 0);
   ArrayInitialize(len, 0);
   for(int p = 0; p < g_nSym; p++)                // 1.08: every symbol, for every group's Day gauge
     {
      if(!g_p[p].found || !want[g_p[p].grp])
         continue;
      MqlRates r[];
      int got = CopyRates(g_p[p].sym, PERIOD_M15, from, today - 1, r);
      // 1.12: still loading? (its history may really start later: the terminal's first date)
      datetime first = (datetime)SeriesInfoInteger(g_p[p].sym, PERIOD_M15, SERIES_TERMINAL_FIRSTDATE);
      datetime base  = (first > from) ? first : from;
      if(got <= 0 || r[0].time > base + 7 * 86400)
         g_ddPend[g_p[p].grp] = true;
      if(got <= 0)
         continue;
      // RS per server day (weekdays)
      int    days[];
      double tot[];
      int    nd = 0, cur = -1;
      ArrayResize(days, 0);
      ArrayResize(tot, 0);
      for(int i = 0; i < got; i++)
        {
         int d = (int)((long)r[i].time / 86400);
         if(!WeekdayNo(d))
            continue;
         double v;
         if(!BarRS(r[i], g_p[p].sym, v))
            continue;
         if(d != cur)
           {
            ArrayResize(days, nd + 1);
            ArrayResize(tot, nd + 1);
            days[nd] = d;
            tot[nd]  = 0.0;
            nd++;
            cur = d;
           }
         tot[nd - 1] += v;
        }
      if(nd <= 20)
         continue;
      start[p] = ArraySize(dDay);
      len[p]   = nd - 20;
      ArrayResize(dDay, start[p] + len[p]);
      ArrayResize(dRat, start[p] + len[p]);
      double prev[20];
      for(int i = 20; i < nd; i++)
        {
         for(int k = 0; k < 20; k++)
            prev[k] = tot[i - 20 + k];
         double md = MedianOf(prev, 20);
         dDay[start[p] + i - 20] = days[i];
         dRat[start[p] + i - 20] = (md > 0.0 && tot[i] > 0.0) ? MathSqrt(tot[i] / md) : NA;
        }
     }
   g_ddCalcDay = today;
   ArrayResize(g_ddG, NGROUPS * DAY_DIST);
   for(int g = 0; g < NGROUPS; g++)
      if(want[g])
         GroupDayDist(g, dDay, dRat, start, len);
   g_ddTries++;
   DayDistLog();
  }
//+------------------------------------------------------------------+
//| 1.12: one line when every group's Day yardstick is in, and one if |
//| some still aren't after the quick tries. Once per load.           |
//+------------------------------------------------------------------+
void DayDistLog()
  {
   bool isShort = DayDistShort();
   if(isShort && (g_ddWarned || g_ddTries < DD_QUICK))
      return;
   if(!isShort && g_ddLogged)
      return;
   string s = "";
   for(int g = 0; g < NGROUPS; g++)
     {
      if(((g == G_FX) ? g_nFound : g_gFound[g]) == 0)
         continue;
      s += StringFormat("%s%s %d%s", (s == "") ? "" : ", ", g_gTitle[g], g_ddGN[g],
                        g_ddPend[g] ? " (loading)" : "");
     }
   if(isShort)
     {
      g_ddWarned = true;
      PrintFormat("FXV: Day gauges' M15 history still not all in after %d tries, now every 10 minutes: %s days", g_ddTries, s);
     }
   else
     {
      g_ddLogged = true;
      PrintFormat("FXV: Day gauges' M15 history in after %d tries (%ds after loading): %s days",
                  g_ddTries, (int)(TimeLocal() - g_initTime), s);
     }
  }
//+------------------------------------------------------------------+
//| 1.08: one group's completed days: on each date any member has,    |
//| the median of its members' day ratios (gold's crosses folded into |
//| one, as GroupMedian), when at least half its members have one.    |
//| FX 28's is 1.07's (the median of the pairs). The last DAY_DIST    |
//| go into g_ddG[g * DAY_DIST ..], oldest first. 1.12: only when     |
//| they are at least as many as the group already has (a retry that  |
//| finds the bars still loading keeps the last good yardstick).      |
//+------------------------------------------------------------------+
void GroupDayDist(const int g, const int &dDay[], const double &dRat[], const int &start[], const int &len[])
  {
   int dates[];
   int nDates = 0, nMem = 0;
   bool gold = false;
   for(int p = 0; p < g_nSym; p++)
     {
      if(g_p[p].grp != g || len[p] == 0)
         continue;
      if(g == G_METAL && StringFind(g_p[p].name, "XAU") == 0)
        {
         if(!gold)
            nMem++;
         gold = true;
        }
      else
         nMem++;
      ArrayResize(dates, nDates + len[p]);
      for(int i = 0; i < len[p]; i++)
         dates[nDates + i] = dDay[start[p] + i];
      nDates += len[p];
     }
   if(nMem == 0)
      return;
   ArraySort(dates);
   double out[];
   int    outD[];
   int    no = 0;
   ArrayResize(out, nDates);
   ArrayResize(outD, nDates);
   double v[MAX_SYM], gv[MAX_SYM];
   for(int k = 0; k < nDates; k++)
     {
      if(k > 0 && dates[k] == dates[k - 1])
         continue;                                // each date once
      int D = dates[k], m = 0, mg = 0;
      for(int p = 0; p < g_nSym; p++)
        {
         if(g_p[p].grp != g || len[p] == 0)
            continue;
         int lo = start[p], hi = start[p] + len[p];      // exact day, binary search
         while(lo < hi)
           {
            int mid = (lo + hi) / 2;
            if(dDay[mid] < D)
               lo = mid + 1;
            else
               hi = mid;
           }
         if(lo >= start[p] + len[p] || dDay[lo] != D || dRat[lo] < 0.0)
            continue;
         if(g == G_METAL && StringFind(g_p[p].name, "XAU") == 0)
            gv[mg++] = dRat[lo];
         else
            v[m++] = dRat[lo];
        }
      if(mg > 0)
         v[m++] = MedianOf(gv, mg);
      if(m == 0 || m * 2 < nMem)
         continue;
      outD[no]  = D;
      out[no++] = MedianOf(v, m);
     }
   int keep = MathMin(no, DAY_DIST);
   if(keep == 0 || keep < g_ddGN[g])
      return;
   for(int i = 0; i < keep; i++)
      g_ddG[g * DAY_DIST + i] = out[no - keep + i];
   g_ddGN[g] = keep;
   if(keep > 0)
     {
      g_ddGFirst[g] = (datetime)((long)outD[no - keep] * 86400);
      g_ddGLast[g]  = (datetime)((long)outD[no - 1] * 86400);
     }
  }
//+------------------------------------------------------------------+
//| 1.07: the Day gauge: the share of a group's completed days whose  |
//| ratio was below its today so far (0-100); NA while it isn't       |
//| judged (closed, first 2 hours, loading) or with fewer than        |
//| DAY_DIST_MIN days. 1.08: for every group (FX 28's today is the    |
//| panel's Today, the others' their median today).                   |
//+------------------------------------------------------------------+
double GroupDayPct(const int g)
  {
   double t = NA;
   if(g == G_FX)
      t = (g_mode == MODE_LIVE && !g_todayEarly) ? g_today : NA;
   else
      t = (g_gOpenNow[g] && g_gM5[g] > 0) ? g_gToday[g] : NA;
   if(t < 0.0 || g_ddGN[g] < DAY_DIST_MIN)
      return(NA);
   int below = 0;
   for(int i = 0; i < g_ddGN[g]; i++)
      if(g_ddG[g * DAY_DIST + i] < t)
         below++;
   return(100.0 * below / g_ddGN[g]);
  }
double DayPct() { return(GroupDayPct(G_FX)); }
//+------------------------------------------------------------------+
//| 1.08: a group with symbols still lacks its DAY_DIST_MIN days.     |
//| 1.12: or one of its symbols' M15 history was still loading.       |
//+------------------------------------------------------------------+
bool DayDistShort()
  {
   for(int g = 0; g < NGROUPS; g++)
      if(((g == G_FX) ? g_nFound : g_gFound[g]) > 0 && (g_ddGN[g] < DAY_DIST_MIN || g_ddPend[g]))
         return(true);
   return(false);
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
void MeasureFont(const int fs = 0)
  {
   g_fs  = (fs > 0) ? fs : MathMax(6, InpFontSize);
   g_fsS = MathMax(6, g_fs - 2);
   uint w = 0, h = 0;
   double px = g_fs * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;

   TextSetFont(FONT_MONO, -g_fs * 10);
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
   bool isNew = (ObjectFind(0, name) < 0);
   string tipVal = (tip == "") ? "\n" : tip;
   if(isNew)
     {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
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
   if(isNew || ObjectGetString(0, name, OBJPROP_TOOLTIP)    != tipVal)   ObjectSetString(0, name, OBJPROP_TOOLTIP, tipVal);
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
   bool isNew = (ObjectFind(0, name) < 0);
   int rw = MathMax(1, w), rh = MathMax(1, h);
   color bd = (border == clrNONE) ? bg : border;
   string tipVal = (tip == "") ? "\n" : tip;
   if(isNew)
     {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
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
//| 1.13: measure a pill's pixel width and create/update/delete it.   |
//| Recreates the label whenever the background is newly created so   |
//| the text is always painted above the pill background.             |
//+------------------------------------------------------------------+
int PillWidth(const string text, const int fontSize, const string font = FONT_MONO, const int padX = 5)
  {
   uint w = 0, h = 0;
   TextSetFont(font, -fontSize * 10);
   if(TextGetSize(text, w, h) && w > 0)
      return((int)w + 2 * padX);
   return(CX(StringLen(text) * (fontSize == g_fsS ? 0.85 : 1.0)) + 2 * padX);
  }
//+------------------------------------------------------------------+
void DelPill(const string bgName, const string lblName)
  {
   ObjectDelete(0, bgName);
   ObjectDelete(0, lblName);
  }
//+------------------------------------------------------------------+
void MakePill(const string bgName, const string lblName, const int x, const int y,
              const int w, const int h, const color bg, const color border,
              const string text, const color textClr, const int fontSize,
              const string font = FONT_MONO, const string tip = "",
              const long zBg = 1, const long zLbl = 2, const int padX = 5)
  {
   if(text == "")
     {
      DelPill(bgName, lblName);
      return;
     }
   bool created = (ObjectFind(0, bgName) < 0);
   MakeRect(bgName, x, y, MathMax(4, w), MathMax(4, h), bg, border, tip, zBg);
   if(created && ObjectFind(0, lblName) >= 0)
      ObjectDelete(0, lblName);
   int th = (fontSize == g_fsS) ? g_lhs : g_lh;
   int ty = y + MathMax(0, (h - th) / 2);
   MakeLabel(lblName, x + padX, ty, text, textClr, fontSize, font, ANCHOR_LEFT_UPPER, tip, zLbl);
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
//| Layout (main-font chars, CONTENT_CHARS wide, 1.13 card chrome):   |
//|   header      : FX VOLATILITY + version @0  status pills right    |
//|   hero card   : chip (arrow + LEVEL · phrase + ratio pill) +      |
//|                 insight sub-row (sentence + busy pill)            |
//|   Last 12h    : recessed chart well with 1.0x reference line      |
//|   Usually     : bordered card row + usual ratio pill              |
//|   Markets     : bordered cards (FX 28 + 4 groups); low / normal / |
//|                 high legend sits inside FX 28's header            |
//+------------------------------------------------------------------+
void PanelMetrics(const bool compact, const int nSec, int &pad, int &vpad, int &gap, int &cardGap,
                  int &hdrH, int &chipH, int &insH, int &heroH, int &stripH,
                  int &uRowH, int &cardHdrH, int &rowH, int &cardH, int &ph)
  {
   pad      = compact ? MathMax(4, CX(0.5)) : MathMax(5, CX(0.7));
   vpad     = compact ? 2 : MathMax(2, g_lh / 6);
   gap      = compact ? 2 : MathMax(3, g_lh / 4);
   cardGap  = compact ? 2 : 3;
   hdrH     = g_lh + 2 * vpad;
   chipH    = g_lh + (compact ? 2 : 4);
   insH     = g_lh + (compact ? 0 : 2);
   heroH    = chipH + 1 + insH;
   stripH   = compact ? (g_lh + 2) : MathMax(g_lh + 3, (int)MathRound(g_lh * 1.15));
   uRowH    = g_lh + (compact ? 0 : 2);
   cardHdrH = g_lhs + (compact ? 2 : 4);
   rowH     = g_lh - (compact ? 1 : 0);
   cardH    = cardHdrH + 3 * rowH + 1;
   ph       = hdrH + gap + heroH + gap + stripH + cardGap + uRowH + gap +
              nSec * cardH + (nSec - 1) * cardGap + pad;
  }
//+------------------------------------------------------------------+
void DrawPanel()
  {
   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(chartW <= 0 || chartH <= 0)
      return;                                   // chart not laid out yet (template load)

   int grps[NGROUPS];
   int nSec = 0;                                // 1.08: a Day / Week / Month card per group listed
   grps[nSec++] = G_FX;
   for(int g = 1; g < NGROUPS; g++)
      if(GroupListed(g))
         grps[nSec++] = g;
   g_grpTotal = nSec;

   bool docked = (InpDashSlot != DASH_OFF);
   int  dtx = 0, dty = 0, dtw = 0, dth = 0;
   if(docked)
     {
      if(!DashEffectiveSize(InpDashSlot, g_lastCW, g_lastCH, chartW, chartH))
         return;
      if(!DashTileRect(InpDashSlot, chartW, chartH, dtx, dty, dtw, dth))
         return;
     }

   // Skip redundant redraws when nothing visible changed
   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%.2f|%.2f|%.2f|%.0f|%.0f|%d",
                             chartW, chartH, g_mode, g_lv, g_st, g_dir, g_busy, g_ready,
                             g_grpTop, g_dOk ? 1 : 0, g_mdOk ? 1 : 0, g_stripN, g_ddGN[0],
                             g_x, g_today, (g_stripN > 0 ? g_stripVal[0] : -1.0),
                             g_dPct5, g_dPct, g_detail * 100 + g_detailBar);
   for(int g = 1; g < NGROUPS; g++)
      sig += StringFormat("|%d:%d:%.2f:%.2f:%.0f:%.0f",
                          g_gOpenNow[g] ? 1 : 0, g_ddGN[g], g_gNow[g], g_gToday[g], g_gP5[g], g_gP20[g]);
   if(sig == g_lastDrawSig && ObjectFind(0, g_prefix + "bg") >= 0)
      return;
   g_lastDrawSig = sig;

   if(docked)
     {
      g_tx = dtx; g_ty = dty; g_tw = dtw; g_th = dth;
      g_lastCW = chartW; g_lastCH = chartH;
     }

   int pad, vpad, gap, cardGap, hdrH, chipH, insH, heroH, stripH, uRowH, cardHdrH, rowH, cardH, ph;
   int fs = MathMax(6, InpFontSize);
   bool tight = (docked && dth < 320);

   if(docked)
     {
      pad = 5;
      int Wd = dtw - 2 * pad;
      fs = DashFitFont(InpFontSize, Wd, 52.0, FONT_MONO, 6);
      MeasureFont(fs);
      g_contentChars = Wd / MathMax(1.0, g_cw);
      g_markAt       = g_contentChars - 1.0;
      g_figRight     = g_contentChars - 2.0;
      g_labelChars   = 8.5;
      g_gaugeAt      = g_contentChars * 0.45;
      g_gaugeLen     = MathMax(10.0, g_figRight - g_gaugeAt - 7.5);

      vpad     = 2;
      gap      = 2;
      cardGap  = 2;
      hdrH     = g_lh + 4;
      chipH    = g_lh + 2;
      insH     = tight ? 0 : (g_lh + 1);
      heroH    = tight ? chipH : (chipH + 1 + insH);
      stripH   = g_lh + 2;
      uRowH    = tight ? 0 : (g_lh + 1);
      cardHdrH = g_lhs + 2;
      rowH     = MathMax(g_lh - 2, g_lhs + 1);
      cardH    = cardHdrH + 3 * rowH + 1;
      ph       = dth;
     }
   else
     {
      g_contentChars = CONTENT_CHARS;
      g_labelChars   = LABEL_CHARS;
      g_gaugeAt      = GAUGE_AT;
      g_gaugeLen     = GAUGE_LEN;
      g_figRight     = FIG_RIGHT;
      g_markAt       = MARK_AT;
      int availH = chartH - InpY - 4;
      MeasureFont(fs);
      PanelMetrics(false, nSec, pad, vpad, gap, cardGap, hdrH, chipH, insH, heroH, stripH, uRowH, cardHdrH, rowH, cardH, ph);
      if(availH > 120 && ph > availH)
        {
         PanelMetrics(true, nSec, pad, vpad, gap, cardGap, hdrH, chipH, insH, heroH, stripH, uRowH, cardHdrH, rowH, cardH, ph);
         while(ph > availH && fs > 6)
           {
            fs--;
            MeasureFont(fs);
            PanelMetrics(true, nSec, pad, vpad, gap, cardGap, hdrH, chipH, insH, heroH, stripH, uRowH, cardHdrH, rowH, cardH, ph);
           }
        }
     }

   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cCard   = Mix(cBg, clrWhite, 0.032);
   color cCardHd = Mix(cBg, clrWhite, 0.058);
   color cWell   = Mix(cBg, clrBlack, 0.28);
   color cBorder = Mix(cBg, clrWhite, 0.18);
   color cCardBd = Mix(cBg, clrWhite, 0.11);
   color cDiv    = Mix(cBg, clrWhite, 0.13);

   int W     = docked ? (dtw - 2 * pad) : CX(CONTENT_CHARS);
   int pw    = docked ? dtw : (W + 2 * pad);
   bool right  = (!docked) && (InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER);
   bool bottom = (!docked) && (InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER);
   int x0 = docked ? dtx : (right ? MathMax(0, chartW - InpX - pw) : InpX);
   int y0 = docked ? dty : (bottom ? MathMax(0, chartH - InpY - ph) : MathMin(InpY, MathMax(0, chartH - ph)));
   int cx = x0 + pad;
   int cardX = docked ? (x0 + 3) : (cx - CX(0.4));
   int cardW = docked ? (pw - 6) : (W + CX(0.8));
   string P   = g_prefix;
   string tip = "Click for details";

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, P + "bg") < 0)
      ObjectsDeleteAll(0, P);
   MakeRect(P + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- header band --------------------------------------------------
   MakeRect(P + "hd_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 2, cHead, clrNONE, tip, 1);
   MakeRect(P + "hd_acc",   x0 + 1, y0 + 1, 3,      hdrH - 2, InpAccentColor, clrNONE, tip, 1);
   MakeRect(P + "hd_div",   x0 + 1, y0 + hdrH - 1, pw - 2, 1, cDiv, clrNONE, tip, 1);
   int titleY = y0 + vpad;
   MakeLabel(P + "hd_t", cx, titleY, "FX VOLATILITY", clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
   uint twM = 0, thM = 0;
   TextSetFont(FONT_BOLD, -g_fs * 10);
   int vx = cx + ((TextGetSize("FX VOLATILITY", twM, thM) && twM > 0) ? (int)twM : CX(13.5)) + CX(0.8);
   MakeLabel(P + "hd_v", vx, titleY + (g_lh - g_lhs) * 3 / 4, "v" + FXV_VERSION, CLR_MUTED, g_fsS, FONT_MONO,
             ANCHOR_LEFT_UPPER, tip);

   string stText = "LOADING";
   color  stClr  = CLR_WARN;
   switch(g_mode)
     {
      case MODE_LIVE:    stText = "\x25CF LIVE"; stClr = CLR_LIVE;  break;
      case MODE_CLOSED:  stText = "CLOSED";      stClr = CLR_MUTED; break;
      case MODE_OPENING: stText = "OPENING";     stClr = CLR_WARN;  break;
      case MODE_NODATA:  stText = "NO PAIRS";    stClr = CLR_NEG;   break;
     }
   int stPillH = MathMax(g_lhs, MathMin(hdrH - 4, g_lhs + 4));
   int stPillY = y0 + (hdrH - 1 - stPillH) / 2;
   int stPillW = PillWidth(stText, g_fsS, FONT_BOLD, 5);
   int stPillX = cx + CX(g_figRight) - stPillW;
   color stBg  = (g_mode == MODE_CLOSED) ? Mix(cHead, clrWhite, 0.04) : Mix(cHead, stClr, 0.16);
   color stBd  = (g_mode == MODE_CLOSED) ? cCardBd : Mix(cHead, stClr, 0.45);
   MakePill(P + "hd_st_bg", P + "hd_st_t", stPillX, stPillY, stPillW, stPillH, stBg, stBd, stText, stClr,
            g_fsS, FONT_BOLD, tip, 1, 2, 5);

   int inUse = (g_mode == MODE_LIVE) ? g_ready : g_nM5;
   string rText = (g_nFound == FXV_PAIRS && inUse == FXV_PAIRS) ? "" : StringFormat("%d/%d", inUse, FXV_PAIRS);
   if(rText != "")
     {
      int rW = PillWidth(rText, g_fsS, FONT_BOLD, 5);
      MakePill(P + "hd_r_bg", P + "hd_r", stPillX - 5 - rW, stPillY, rW, stPillH,
               Mix(cHead, CLR_WARN, 0.18), Mix(cHead, CLR_WARN, 0.48), rText, CLR_WARN, g_fsS, FONT_BOLD, tip, 1, 2, 5);
     }
   else
      DelPill(P + "hd_r_bg", P + "hd_r");
   Mark(P + "hd_c", cx, titleY, DET_ABOUT);
   int y = y0 + hdrH + gap;

   //--- hero card: chip + insight sub-row ----------------------------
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
   color heroBd = Mix(cBg, sCol, live ? 0.42 : 0.20);
   MakeRect(P + "ch_frame", cardX, y, cardW, heroH, cCard, heroBd, tip, 1);
   MakeRect(P + "ch_bg",    cardX + 1, y + 1, cardW - 2, chipH - 1, Mix(cBg, sCol, live ? 0.18 : 0.08), clrNONE, tip, 1);
   MakeRect(P + "ch_acc",   cardX + 1, y + 1, 3, chipH - 1, sCol, clrNONE, tip, 1);
   int ty = y + (chipH - g_lh) / 2;
   MakeLabel(P + "ch_w", cx + CX(0.7), ty, word, sCol, g_fs, live ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   TextSetFont(live ? FONT_BOLD : FONT_MONO, -g_fs * 10);
   int px = cx + CX(0.7) + ((TextGetSize(word, twM, thM) && twM > 0) ? (int)twM : CX(StringLen(word))) + CX(1.0);
   TextOrDelete(P + "ch_p", px, ty, phrase, Mix(sCol, CLR_TEXT, 0.30), g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   string chFig = ((live || g_mode == MODE_CLOSED) && g_hN > 0) ? Fx(g_x) : "";
   FigPill(P + "ch_fb", P + "ch_f", cx, y, chipH, chFig, live ? sCol : CLR_MUTED, cCard, FONT_BOLD);
   Mark(P + "ch_c", cx, ty, DET_HOUR);

   if(insH > 0)
     {
      int iy = y + chipH;
      MakeRect(P + "in_sep", cardX + 1, iy, cardW - 2, 1, Mix(cBg, sCol, live ? 0.25 : 0.14), clrNONE, tip, 1);
      iy += 1;
      MakeRect(P + "in_hit", cardX + 1, iy, cardW - 2, insH - 1,
               (g_detail == DET_MOVING) ? Mix(cCard, InpAccentColor, 0.10) : cCard, clrNONE, tip, 1);
      int ity = iy + (insH - 1 - g_lh) / 2;
      MakeLabel(P + "in", cx + CX(0.4), ity, InsightText(), live ? CLR_TEXT : CLR_MUTED, g_fs, FONT_MONO,
                ANCHOR_LEFT_UPPER, tip);
      string busyFig = live ? StringFormat("%d/%d busy", g_busy, g_ready) : "";
      color  busyClr = (live && g_ready > 0 && g_busy >= InpBroadShare * g_ready) ? CLR_WARN : CLR_MUTED;
      FigPill(P + "in_fb", P + "in_f", cx, iy, insH - 1, busyFig, busyClr, cCard, FONT_MONO);
      Mark(P + "in_c", cx, ity, DET_MOVING);
     }
   else
     {
      ObjectDelete(0, P + "in_sep"); ObjectDelete(0, P + "in_hit"); ObjectDelete(0, P + "in");
      DelPill(P + "in_fb", P + "in_f"); ObjectDelete(0, P + "in_c");
     }
   y += heroH + gap;

   //--- last 12 hours (recessed chart well) -------------------------
   bool haveHist = (g_mode >= MODE_LIVE && g_hN > 0);
   MakeRect(P + "st_hit", cardX, y - 1, cardW, stripH + 2,
            (g_detail == DET_STRIP) ? Mix(cBg, InpAccentColor, 0.08) : cBg, clrNONE, tip, 1);
   MakeLabel(P + "sl", cx + 2, y + (stripH - g_lh) / 2, "Last 12h", CLR_MUTED, g_fs, FONT_MONO,
             ANCHOR_LEFT_UPPER, tip);
   int    sx    = cx + CX(g_labelChars);
   int    sr    = cx + CX(g_figRight) - CX(4.2);
   int    swPx  = MathMax(40, sr - sx);
   double sw    = (double)(swPx - 4) / STRIP_BARS;
   int    bw    = MathMax(4, (int)MathRound(sw * 0.64));
   int    area  = MathMax(6, stripH - 4);
   double cap   = MathMax(InpExtremeFrom, 1.5);
   int    yBot  = y + stripH - 2;
   int    yNorm = yBot - (int)MathRound(area * 1.0 / cap);
   int    refY  = MathMax(y, MathMin(y + stripH - g_lhs, yNorm - g_lhs / 2));
   MakeRect(P + "st_well", sx, y, swPx, stripH, cWell, cCardBd, "Click for the last 12 hours", 1);
   MakeRect(P + "sn", sx + 2, yNorm, swPx - 4, 1, Mix(cWell, clrWhite, 0.24), clrNONE, tip, 1);
   MakeLabel(P + "st_ref", cx + CX(g_figRight), refY, "1.0x", CLR_DIM, g_fsS, FONT_MONO,
             ANCHOR_RIGHT_UPPER, "Normal level (1.0x)");
   for(int b = 0; b < STRIP_BARS; b++)
     {
      string nm = P + "sb" + (string)b;
      int    idx = STRIP_BARS - 1 - b;          // b = slot from the left; idx = hours back
      if(!haveHist || idx >= g_stripN)
        {
         ObjectDelete(0, nm);
         continue;
        }
      double v   = g_stripVal[idx];
      int    hh  = MathMax(2, (int)MathRound(area * MathMin(v, cap) / cap));
      int    bx  = sx + 2 + (int)MathRound(b * sw + (sw - bw) / 2.0);
      bool   sel = (g_detail == DET_STRIP && g_detailBar == idx);
      color  bc  = BarColor(g_stripLv[idx]);
      color  bb  = sel ? clrWhite : ((idx == 0) ? Mix(bc, clrWhite, 0.28) : clrNONE);
      MakeRect(nm, bx, yBot - hh + 1, bw, hh, bc, bb, "Click for the last 12 hours", 2);
     }
   Mark(P + "st_c", cx, y + (stripH - g_lh) / 2, DET_STRIP);
   y += stripH + cardGap;

   //--- usually row (bordered card) ----------------------------------
   if(uRowH > 0)
     {
      color  uCol  = CLR_MUTED;
      string uText = UsualText(uCol);
      int    hn    = HourNow();
      MakeRect(P + "r0_hit", cardX, y, cardW, uRowH,
               (g_detail == DET_USUAL) ? Mix(cCard, InpAccentColor, 0.12) : cCard,
               (g_detail == DET_USUAL) ? Mix(cBg, InpAccentColor, 0.55) : cCardBd, tip, 1);
      int uty = y + (uRowH - g_lh) / 2;
      MakeLabel(P + "r0_l", cx + 4, uty, "Usually", CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(P + "r0_v", cx + CX(g_labelChars), uty, uText, uCol, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      string uFig = (g_usual[hn] >= 0.0 && hn != RolloverHour()) ? Fx(g_usual[hn]) : "";
      FigPill(P + "r0_fb", P + "r0_f", cx, y, uRowH, uFig, uCol, cCard, FONT_MONO);
      Mark(P + "r0_c", cx, uty, DET_USUAL);
      y += uRowH + gap;
     }
   else
     {
      ObjectsDeleteAll(0, P + "r0_");
      y += gap - cardGap;
     }

   //--- market group pagination in dock mode -------------------------
   int visCards = nSec;
   int firstCard = 0;
   bool grpScroll = false;
   if(docked)
     {
      int availM = (y0 + ph - pad) - y;
      int allNeed = nSec * cardH + MathMax(0, nSec - 1) * cardGap;
      grpScroll = (allNeed > availM);
      if(grpScroll)
        {
         int navH = g_lhs + 4;
         visCards = MathMax(1, MathMin(nSec, (availM - navH + cardGap) / (cardH + cardGap)));
         firstCard = MathMax(0, MathMin(g_grpTop, nSec - visCards));
         g_grpTop = firstCard;
         g_grpVis = visCards;

         // compact MARKETS scroll header bar
         int navY = y;
         MakeLabel(P + "g_lbl", cx + 2, navY + (navH - g_lhs) / 2,
                   StringFormat("MARKETS %d-%d/%d \x00B7 wheel", firstCard + 1, firstCard + visCards, nSec),
                   CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, "Scroll market groups with mouse wheel or arrows");
         int scW = CX(2.6);
         int scH = MathMax(g_lhs + 2, navH - 2);
         int dnX = x0 + pw - pad - scW;
         int upX = dnX - scW - 4;
         bool atTop = (firstCard == 0);
         bool atEnd = (firstCard + visCards >= nSec);
         MakePill(P + "g_up", P + "g_up_t", upX, navY, scW, scH,
                  atTop ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
                  atTop ? cCardBd : Mix(cBg, InpAccentColor, 0.45),
                  "\x25B2", atTop ? CLR_DIM : CLR_TEXT, g_fsS, FONT_BOLD, "Previous market group", 2, 3, 3);
         MakePill(P + "g_dn", P + "g_dn_t", dnX, navY, scW, scH,
                  atEnd ? Mix(cBg, clrWhite, 0.03) : Mix(cBg, InpAccentColor, 0.14),
                  atEnd ? cCardBd : Mix(cBg, InpAccentColor, 0.45),
                  "\x25BC", atEnd ? CLR_DIM : CLR_TEXT, g_fsS, FONT_BOLD, "Next market group", 2, 3, 3);
         y += navH + 2;
        }
      else
        {
         g_grpTop = 0;
         g_grpVis = nSec;
         ObjectsDeleteAll(0, P + "g_");
        }
     }
   else
     {
      g_grpTop = 0;
      g_grpVis = nSec;
      ObjectsDeleteAll(0, P + "g_");
     }

   bool shownGrp[NGROUPS];
   ArrayInitialize(shownGrp, false);
   for(int ci = firstCard; ci < firstCard + visCards; ci++)
     {
      int g = grps[ci];
      shownGrp[g] = true;
      if(ci > firstCard)
         y += cardGap;

      if(g == G_FX)
        {
         //--- FX 28 card (with low / normal / high legend in header) -------
         int gx = cx + CX(g_gaugeAt), gw = CX(g_gaugeLen);
         bool fxOpen = (g_detail == DET_GROUP + G_FX);
         MakeRect(P + "wh_card", cardX, y, cardW, cardH, cCard, fxOpen ? Mix(cBg, InpAccentColor, 0.55) : cCardBd,
                  "Click for FX 28's currencies", 1);
         MakeRect(P + "wh_hd",  cardX + 1, y + 1, cardW - 2, cardHdrH - 1, cCardHd, clrNONE, "Click for FX 28's currencies", 1);
         MakeRect(P + "wh_pip", cardX + 1, y + 1, 3,         cardHdrH - 1, InpAccentColor, clrNONE, "Click for FX 28's currencies", 1);
         int hty = y + 1 + (cardHdrH - 1 - g_lhs) / 2;
         MakeLabel(P + "wh_t", cx + 4, hty, g_gTitle[G_FX] + " \x00B7 8 ccy", clrWhite, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER,
                   "Click for FX 28's currencies");
         MakeLabel(P + "wh_l", gx + (int)MathRound(gw * 0.175), hty, "low",    CLR_DIM, g_fsS, FONT_MONO, ANCHOR_UPPER, "below the 35th percentile");
         MakeLabel(P + "wh_n", gx + (int)MathRound(gw * 0.50),  hty, "normal", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_UPPER, "35th to 65th");
         MakeLabel(P + "wh_h", gx + (int)MathRound(gw * 0.825), hty, "high",   CLR_DIM, g_fsS, FONT_MONO, ANCHOR_UPPER, "above the 65th");
         Mark(P + "wh_c", cx, y + 1 + (cardHdrH - 1 - g_lh) / 2, DET_GROUP + G_FX);
         y += cardHdrH;

         double dp = DayPct();
         string dText;
         color  dCol = CLR_MUTED;
         if(g_mode == MODE_CLOSED)
            dText = "Closed";
         else
            if(g_mode != MODE_LIVE || g_todayEarly || g_today < 0.0)
               dText = (g_mode == MODE_LIVE || g_mode == MODE_OPENING) ? "Too early" : "\x2014";
            else
               if(dp >= 0.0)
                 {
                  dText = GaugeWord(YearBucket(dp), "day");
                  dCol  = YearColor(YearBucket(dp));
                 }
               else
                 {
                  int tl = LevelOf(g_today);
                  dText = DayWord(tl);
                  dCol  = LevelColor(tl);
                 }
         GaugeRow(1, cx, y, W, rowH, "Day", dText, dCol, dp,
                  (dp >= 0.0) ? Ordinal((int)MathRound(dp)) : ((g_mode == MODE_LIVE && !g_todayEarly && g_today >= 0.0) ? Fx(g_today) : ""),
                  false);
         y += rowH;

         string wText = "\x2014";
         color  wCol  = CLR_MUTED;
         if(g_dOk && g_dPct5 >= 0.0 && g_dSeries >= 20)
           {
            wText = GaugeWord(YearBucket(g_dPct5), "week");
            wCol  = YearColor(YearBucket(g_dPct5));
           }
         GaugeRow(2, cx, y, W, rowH, "Week", wText, wCol, (g_dOk && g_dSeries >= 20) ? g_dPct5 : NA,
                  (g_dOk && g_dPct5 >= 0.0 && g_dSeries >= 20) ? Ordinal((int)MathRound(g_dPct5)) : "", true);
         y += rowH;

         string mText = "\x2014";
         color  mCol  = CLR_MUTED;
         if(g_dOk && g_dPct >= 0.0 && g_dSeries >= 20)
           {
            mText = GaugeWord(YearBucket(g_dPct), "month");
            mCol  = YearColor(YearBucket(g_dPct));
           }
         else
            if(g_dOk)
               mText = "Short history";
         GaugeRow(3, cx, y, W, rowH, "Month", mText, mCol, (g_dOk && g_dSeries >= 20) ? g_dPct : NA,
                  (g_dOk && g_dPct >= 0.0 && g_dSeries >= 20) ? Ordinal((int)MathRound(g_dPct)) : "", false);
         y += rowH + 1;
        }
      else
         y = GroupSection(g, cx, y, W, cardHdrH, rowH, cardH);
     }

   // Clean up hidden groups' objects when scrolled
   if(!shownGrp[G_FX])
     {
      ObjectsDeleteAll(0, P + "wh_");
      ObjectsDeleteAll(0, P + "r1_");
      ObjectsDeleteAll(0, P + "r2_");
      ObjectsDeleteAll(0, P + "r3_");
     }
   for(int g = 1; g < NGROUPS; g++)
      if(!shownGrp[g])
        {
         ObjectsDeleteAll(0, P + "gh" + (string)g);
         ObjectsDeleteAll(0, P + "gr" + (string)g);
        }

   ObjectSetInteger(0, P + "bg", OBJPROP_YSIZE, ph);
   DrawDetail(x0, y0, pw, ph, chartH);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
//| 1.07: a gauge row (r1..r3: Day, Week, Month): label, words, a     |
//| bar of three tinted zones (low below the 35th percentile, normal  |
//| to the 65th, high above) with a crisp marker at pct, the figure   |
//| pill and the click mark. pct NA: zones only.                      |
//+------------------------------------------------------------------+
void GaugeRow(const int i, const int cx, const int y, const int W, const int rowH, const string label, const string text,
              const color clr, const double pct, const string fig, const bool zebra = false)
  {
   GaugeRowN(g_prefix + "r" + (string)i, DET_USUAL + i, cx, y, W, rowH, label, text, clr, pct, fig, zebra);
  }
//+------------------------------------------------------------------+
//| 1.08: a gauge row under any name (FX 28's r1..r3, the groups'     |
//| gr<g>d / w / m), opening box det.                                 |
//+------------------------------------------------------------------+
void GaugeRowN(const string P, const int det, const int cx, const int y, const int W, const int rowH, const string label,
               const string text, const color clr, const double pct, const string fig, const bool zebra = false)
  {
   color  cBg     = InpBgColor;
   color  cCard   = Mix(cBg, clrWhite, 0.032);
   color  cZebra  = Mix(cBg, clrWhite, 0.022);
   color  cWell   = Mix(cBg, clrBlack, 0.28);
   color  cCardBd = Mix(cBg, clrWhite, 0.11);
   int    cardX   = (InpDashSlot != DASH_OFF) ? (cx - 2) : (cx - CX(0.4));
   int    cardW   = (InpDashSlot != DASH_OFF) ? (W + 4) : (W + CX(0.8));
   string tip     = "Click for details";
   bool   selRow  = (det >= DET_TODAY && det <= DET_YEAR && g_detail == det);
   color  rowBg   = selRow ? Mix(cCard, InpAccentColor, 0.12) : (zebra ? cZebra : cCard);

   MakeRect(P + "_hit", cardX + 1, y, cardW - 2, rowH, rowBg, clrNONE, tip, 1);
   int ldy = y + (rowH - g_lh) / 2;
   MakeLabel(P + "_l", cx + 4, ldy, label, CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   bool extreme = (pct >= 90.0 || (pct >= 0.0 && pct < 10.0));
   MakeLabel(P + "_v", cx + CX(g_labelChars), ldy, text, clr, g_fs, extreme ? FONT_BOLD : FONT_MONO,
             ANCHOR_LEFT_UPPER, tip);

   int gx = cx + CX(g_gaugeAt), gw = CX(g_gaugeLen);
   int th = MathMax(5, MathMin(rowH - 6, g_lh / 2 - 1));
   int ty = y + (rowH - th) / 2;
   int z1 = (int)MathRound(gw * 0.35), z2 = (int)MathRound(gw * 0.65);
   MakeRect(P + "_tr", gx - 1, ty - 1, gw + 2, th + 2, cWell, cCardBd, tip, 1);
   MakeRect(P + "_z0", gx,      ty, z1,      th, Mix(cWell, CLR_QUIET,   0.42), clrNONE, tip, 1);
   MakeRect(P + "_z1", gx + z1, ty, z2 - z1, th, Mix(cWell, CLR_NEUTRAL, 0.28), clrNONE, tip, 1);
   MakeRect(P + "_z2", gx + z2, ty, gw - z2, th, Mix(cWell, CLR_WARN,    0.44), clrNONE, tip, 1);
   MakeRect(P + "_t1", gx + z1, ty, 1, th, Mix(cWell, clrWhite, 0.28), clrNONE, tip, 1);
   MakeRect(P + "_t2", gx + z2, ty, 1, th, Mix(cWell, clrWhite, 0.28), clrNONE, tip, 1);

   if(pct < 0.0)
     {
      ObjectDelete(0, P + "_m");
      ObjectDelete(0, P + "_mc");
     }
   else
     {
      int mx = gx + (int)MathRound(gw * MathMin(100.0, pct) / 100.0) - 2;
      mx = MathMax(gx, MathMin(gx + gw - 5, mx));
      int mh = MathMax(6, rowH - 4);
      int my = y + (rowH - mh) / 2;
      bool mNew = (ObjectFind(0, P + "_m") < 0);
      color mClr = (clr == CLR_TEXT || clr == CLR_MUTED) ? CLR_TEXT : clr;
      MakeRect(P + "_m", mx, my, 5, mh, mClr, clrNONE, tip, 2);
      if(mNew && ObjectFind(0, P + "_mc") >= 0)
         ObjectDelete(0, P + "_mc");
      MakeRect(P + "_mc", mx + 1, my + 1, 3, MathMax(4, mh - 2), clrWhite, clrNONE, tip, 2);
     }
   FigPill(P + "_fb", P + "_f", cx, y, rowH, fig, clr, rowBg, FONT_MONO);
   Mark(P + "_c", cx, ldy, det);
  }
//+------------------------------------------------------------------+
//| 1.08: a group has symbols listed (its input is on).               |
//+------------------------------------------------------------------+
bool GroupListed(const int g)
  {
   for(int p = FXV_PAIRS; p < g_nSym; p++)
      if(g_p[p].grp == g)
         return(true);
   return(false);
  }
//+------------------------------------------------------------------+
//| 1.08: a group's card, FX 28's design: header with status pill,    |
//| then Day / Week / Month gauges. Day: the group's today so far     |
//| (its symbols' median) ranked among its last 250 completed days    |
//| (GroupDayPct); Week / Month: the median of its symbols' 5- and    |
//| 20-day vol ranks in their own year. Every row and the header open |
//| the group's box. Returns the next y.                              |
//+------------------------------------------------------------------+
int GroupSection(const int g, const int cx, int y, const int W, const int cardHdrH, const int rowH, const int cardH)
  {
   string P       = g_prefix;
   color  cBg     = InpBgColor;
   color  cCard   = Mix(cBg, clrWhite, 0.032);
   color  cCardHd = Mix(cBg, clrWhite, 0.058);
   color  cCardBd = Mix(cBg, clrWhite, 0.11);
   int    cardX   = (InpDashSlot != DASH_OFF) ? (cx - 2) : (cx - CX(0.4));
   int    cardW   = (InpDashSlot != DASH_OFF) ? (W + 4) : (W + CX(0.8));
   string tip     = "Click for its symbols";
   int    det     = DET_GROUP + g;
   bool   isOpen  = (g_detail == det);

   MakeRect(P + "gh" + (string)g + "_card", cardX, y, cardW, cardH, cCard,
            isOpen ? Mix(cBg, InpAccentColor, 0.55) : cCardBd, tip, 1);
   string h = P + "gh" + (string)g + "_";
   color pipClr = (g_gFound[g] > 0 && g_gOpenNow[g])
                  ? ((g_gNow[g] >= 0.0) ? LevelColor(LevelOf(g_gNow[g])) : InpAccentColor)
                  : CLR_DIM;
   MakeRect(h + "hd",  cardX + 1, y + 1, cardW - 2, cardHdrH - 1, cCardHd, clrNONE, tip, 1);
   MakeRect(h + "pip", cardX + 1, y + 1, 3,         cardHdrH - 1, pipClr,  clrNONE, tip, 1);
   int hty = y + 1 + (cardHdrH - 1 - g_lhs) / 2;
   color titleClr = (g_gFound[g] > 0 && g_gOpenNow[g]) ? clrWhite : CLR_MUTED;
   MakeLabel(h + "t", cx + 4, hty, g_gTitle[g], titleClr, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);

   string stText = "loading";
   color  stClr  = CLR_MUTED;
   if(g_gFound[g] == 0)
      stText = "NONE";
   else
      if(g_gM5[g] > 0 && !g_gOpenNow[g])
         stText = "CLOSED";
      else
         if(g_gOpenNow[g] && g_gNow[g] >= 0.0)
           {
            stText = "now " + Fx(g_gNow[g]);
            stClr  = LevelColor(LevelOf(g_gNow[g]));
           }
   int stPillH = MathMax(g_lhs, cardHdrH - 2);
   int stPillY = y + 1 + (cardHdrH - 1 - stPillH) / 2;
   int stPillW = PillWidth(stText, g_fsS, FONT_MONO, 4);
   color stBg  = (stClr == CLR_MUTED) ? Mix(cCardHd, clrWhite, 0.04) : Mix(cCardHd, stClr, 0.16);
   color stBd  = (stClr == CLR_MUTED) ? cCardBd : Mix(cCardHd, stClr, 0.40);
   MakePill(h + "sb", h + "st", cx + CX(g_figRight) - stPillW, stPillY, stPillW, stPillH,
            stBg, stBd, stText, stClr, g_fsS, FONT_MONO, tip, 1, 2, 4);
   Mark(h + "c", cx, y + 1 + (cardHdrH - 1 - g_lh) / 2, det);
   y += cardHdrH;

   string r = P + "gr" + (string)g;
   //--- Day
   string dText = "\x2014", dFig = "";
   color  dCol  = CLR_MUTED;
   double dp    = NA;
   if(g_gFound[g] == 0)
      dText = "None at this broker";
   else
      if(g_gM5[g] == 0)
         dText = "Loading";
      else
         if(!g_gOpenNow[g])
            dText = "Closed";
         else
            if(g_gToday[g] < 0.0)
               dText = g_gEarly[g] ? "Too early to tell" : "\x2014";
            else
              {
               dp = GroupDayPct(g);
               if(dp >= 0.0)
                 {
                  dText = GaugeWord(YearBucket(dp), "day");
                  dCol  = YearColor(YearBucket(dp));
                  dFig  = Ordinal((int)MathRound(dp));
                 }
               else
                 {
                  int tl = LevelOf(g_gToday[g]);  // no yardstick yet (M15 history loading): the ratio's word
                  dText = DayWord(tl);
                  dCol  = LevelColor(tl);
                  dFig  = Fx(g_gToday[g]);
                 }
              }
   GaugeRowN(r + "d", det, cx, y, W, rowH, "Day", dText, dCol, dp, dFig, false);
   y += rowH;
   //--- Week, Month
   for(int k = 0; k < 2; k++)
     {
      double v    = (k == 0) ? g_gP5[g] : g_gP20[g];
      string noun = (k == 0) ? "week" : "month";
      string text = "\x2014";
      color  clr  = CLR_MUTED;
      if(g_gFound[g] > 0 && v >= 0.0)
        {
         text = GaugeWord(YearBucket(v), noun);
         clr  = YearColor(YearBucket(v));
        }
      else
         if(g_gFound[g] > 0 && !g_mdOk)
            text = "Loading";
      GaugeRowN(r + ((k == 0) ? "w" : "m"), det, cx, y, W, rowH, (k == 0) ? "Week" : "Month", text, clr, v,
                (g_gFound[g] > 0 && v >= 0.0) ? Ordinal((int)MathRound(v)) : "", k == 0);
      y += rowH;
     }
   return(y + 1);
  }
//+------------------------------------------------------------------+
//| 1.07: words for gauges and grid cells                             |
//+------------------------------------------------------------------+
string GaugeWord(const int b, const string noun)
  {
   string w[5] = {"Very calm ", "Calm ", "Average ", "Lively ", "Very lively "};
   return(w[MathMax(0, MathMin(4, b))] + noun);
  }
string DayWord(const int lv)
  {
   string w[6] = {"Very quiet day", "Quiet day", "Normal day", "Busy day", "Very busy day", "Extreme day"};
   return(w[MathMax(0, MathMin(5, lv))]);
  }
string CellLevel(const int lv)
  {
   string w[6] = {"v.low", "low", "normal", "high", "v.high", "v.high"};
   return(w[MathMax(0, MathMin(5, lv))]);
  }
string CellBucket(const int b)
  {
   string w[5] = {"v.low", "low", "normal", "high", "v.high"};
   return(w[MathMax(0, MathMin(4, b))]);
  }
//+------------------------------------------------------------------+
//| 1.07: a group's Today cell: its today ratio's level (the chip's   |
//| thresholds), or closed / early / loading. FX 28's is the panel's  |
//| Today (the Day gauge's reading).                                  |
//+------------------------------------------------------------------+
void CellToday(const int g, string &s, color &c)
  {
   c = CLR_MUTED;
   if(g == G_FX)
     {
      if(g_mode == MODE_CLOSED)
         s = "closed";
      else
         if(g_mode == MODE_OPENING)
            s = "opening";
         else
            if(g_mode != MODE_LIVE)
               s = "loading";
            else
               if(g_todayEarly || g_today < 0.0)
                  s = "early";
               else
                 {
                  int lv = LevelOf(g_today);
                  s = CellLevel(lv);
                  c = LevelColor(lv);
                 }
      return;
     }
   if(g_gFound[g] == 0)
      s = "\x2014";
   else
      if(g_gM5[g] == 0)
         s = "loading";
      else
         if(!g_gOpenNow[g])
            s = "closed";
         else
            if(g_gToday[g] < 0.0)
               s = g_gEarly[g] ? "early" : "\x2014";
            else
              {
               int lv = LevelOf(g_gToday[g]);
               s = CellLevel(lv);
               c = LevelColor(lv);
              }
  }
//+------------------------------------------------------------------+
//| 1.07: a group's Week or Month cell: the rank of its 5-day / 20-day|
//| volatility in its own year (FX 28: the gauges' ranks; the others: |
//| the median of their symbols' ranks).                              |
//+------------------------------------------------------------------+
void CellPct(const int g, const bool week, string &s, color &c)
  {
   c = CLR_MUTED;
   if(g != G_FX && g_gFound[g] == 0)
     {
      s = "\x2014";
      return;
     }
   double v = (g == G_FX) ? ((g_dSeries >= 20) ? (week ? g_dPct5 : g_dPct) : NA) : (week ? g_gP5[g] : g_gP20[g]);
   if(v < 0.0)
     {
      bool ready = (g == G_FX) ? g_dOk : g_mdOk;
      s = ready ? "\x2014" : "loading";
      return;
     }
   int b = YearBucket(v);
   s = CellBucket(b);
   c = YearColor(b);
  }
//+------------------------------------------------------------------+
//| 1.13: a row's figure as a right-aligned tinted pill at FIG_RIGHT.|
//+------------------------------------------------------------------+
void FigPill(const string bgName, const string lblName, const int cx, const int y, const int rowH,
             const string text, const color clr, const color cardBg, const string font = FONT_MONO)
  {
   if(text == "")
     {
      DelPill(bgName, lblName);
      return;
     }
   int   ph     = MathMax(g_lhs, MathMin(rowH - 2, g_lhs + 3));
   int   py     = y + MathMax(0, (rowH - ph) / 2);
   int   pw     = PillWidth(text, g_fsS, font, 5);
   bool  plain  = (clr == CLR_TEXT || clr == CLR_MUTED);
   color pillBg = plain ? Mix(cardBg, clrWhite, 0.05) : Mix(cardBg, clr, 0.16);
   color pillBd = plain ? Mix(cardBg, clrWhite, 0.14) : Mix(cardBg, clr, 0.42);
   MakePill(bgName, lblName, cx + CX(g_figRight) - pw, py, pw, ph, pillBg, pillBd, text, clr, g_fsS,
            font, "Click for details", 1, 2, 5);
  }
//+------------------------------------------------------------------+
//| The click mark: a dim › , or an accent ‹ while the row's box is   |
//| open.                                                             |
//+------------------------------------------------------------------+
void Mark(const string name, const int cx, const int y, const int det)
  {
   bool open = (g_detail == det);
   MakeLabel(name, cx + CX(g_markAt), y, open ? "\x2039" : "\x203A", open ? InpAccentColor : CLR_DIM,
             g_fs, open ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, open ? "Click to close" : "Click for details");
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
   int    maxC = MathMax(24, (int)g_contentChars - 1);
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
      default:
         if(g_detail >= DET_GROUP && g_detail < DET_GROUP + NGROUPS)
            DetGroup(g_detail - DET_GROUP);   // 1.07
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
   string key = StringFormat("%d|%d|%d|%d|%d|%d|%d|%d|", g_detail, g_detailBar, g_fs, x0, y0, pw, ph, chartH) + g_dlTitle;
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
   color cCard   = Mix(cBg, clrWhite, 0.032);
   color cWell   = Mix(cBg, clrBlack, 0.28);
   color cBorder = Mix(cBg, clrWhite, 0.18);
   color cCardBd = Mix(cBg, clrWhite, 0.11);
   color cDiv    = Mix(cBg, clrWhite, 0.13);
   int pad    = MathMax(5, CX(0.7));
   int vpad   = MathMax(2, g_lh / 6);
   int hdrH   = g_lh + 2 * vpad;
   int dlStep = g_lh + 1;
   int chH    = 3 * g_lh + 2 * g_lhs + 6;      // DL_CHART
   int bodyH  = 0;
   for(int i = 0; i < g_dlN; i++)
      bodyH += (g_dlKind[i] == DL_CHART) ? chH : dlStep;
   int bh = hdrH + vpad + bodyH + pad;
   int bx = x0;
   int y  = y0 + ph + DET_GAP;
   if(InpDashSlot != DASH_OFF)
     {
      int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      bx = MathMax(DASH_PAD, MathMin(x0, chartW - DASH_PAD - pw));
      if(y0 - DET_GAP - bh >= DASH_PAD)
         y = y0 - DET_GAP - bh;
      else
         y = MathMax(DASH_PAD, MathMin(y0, chartH - DASH_PAD - bh));
     }
   else if(y + bh > chartH)
     {
      if(y0 - DET_GAP - bh >= 0)
         y = y0 - DET_GAP - bh;
      else
        {
         // 1.08: neither under nor above the (taller) panel: beside it, on the side with room
         int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
         bx = (x0 - DET_GAP - pw >= 0) ? x0 - DET_GAP - pw : MathMin(x0 + pw + DET_GAP, MathMax(0, chartW - pw));
         y  = MathMax(0, MathMin(y0, chartH - bh));
        }
     }
   int cx = bx + pad;
   int W  = pw - 2 * pad;
   int rx = cx + W;
   long z0 = (InpDashSlot != DASH_OFF) ? 20 : 3;

   MakeRect(P + "bg",  bx, y, pw, bh, cBg, cBorder, "", z0);
   MakeRect(P + "hd",  bx + 1, y + 1, pw - 2, hdrH - 2, cHead, clrNONE, "", z0);
   MakeRect(P + "acc", bx + 1, y + 1, 3, hdrH - 2, InpAccentColor, clrNONE, "", z0);
   MakeRect(P + "div", bx + 1, y + hdrH - 1, pw - 2, 1, cDiv, clrNONE, "", z0);
   MakeLabel(P + "t", cx, y + vpad, g_dlTitle, clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, "", z0 + 1);
   int xBtnH = MathMax(g_lhs, MathMin(hdrH - 4, g_lhs + 4));
   int xBtnW = PillWidth("\x00D7", g_fs, FONT_BOLD, 6);
   int xBtnY = y + (hdrH - 1 - xBtnH) / 2;
   MakePill(P + "xr", P + "x", rx - xBtnW, xBtnY, xBtnW, xBtnH, Mix(cHead, clrWhite, 0.06), cCardBd,
            "\x00D7", CLR_TEXT, g_fs, FONT_BOLD, "Close", z0 + 1, z0 + 2, 6);

   int ly = y + hdrH + vpad;
   double cap = MathMax(InpExtremeFrom, 1.5);
   int barRow = 0;
   for(int i = 0; i < g_dlN; i++)
     {
      if(g_dlKind[i] == DL_CHART)
        {
         DrawUsualChart(P, cx, ly, W, chH);
         ly += chH;
         continue;
        }
      if(g_dlKind[i] == DL_BAR && g_dlBar[i] >= 0.0)
        {
         if(barRow % 2 == 1)
            MakeRect(P + "z" + (string)i, bx + 1, ly, pw - 2, dlStep, cCard, clrNONE, "", z0);
         barRow++;
        }
      int lyt = ly + (dlStep - g_lh) / 2;
      if(g_dlText[i] != "")
         MakeLabel(P + "l" + (string)i, cx, lyt, g_dlText[i], g_dlClr[i], g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, "", z0 + 1);
      if(g_dlKind[i] == DL_BAR && g_dlBar[i] >= 0.0)
        {
         int bwMax = CX(BAR_LEN) - CX(0.5);
         int bwi   = MathMax(2, (int)MathRound(bwMax * MathMin(g_dlBar[i], cap) / cap));
         int bhi   = MathMax(5, g_lh / 2);
         int btx   = cx + CX(BAR_AT);
         int bty   = ly + (dlStep - bhi) / 2;
         MakeRect(P + "bt" + (string)i, btx - 1, bty - 1, bwMax + 2, bhi + 2, cWell, cCardBd, "", z0 + 1);
         MakeRect(P + "b"  + (string)i, btx,     bty,     bwi,       bhi,     g_dlBarClr[i], clrNONE, "", z0 + 2);
         MakeRect(P + "bn" + (string)i, btx + (int)MathRound(bwMax * 1.0 / cap), bty, 1, bhi,
                  Mix(cWell, clrWhite, 0.28), clrNONE, "", z0 + 2);
        }
      ly += dlStep;
     }
  }
//+------------------------------------------------------------------+
//| USUALLY's chart: the 24 server hours' usual level as bars, the    |
//| faint line at 1.0, this hour outlined; hour labels every 3 hours  |
//| in MT5 time and local time.                                       |
//+------------------------------------------------------------------+
void DrawUsualChart(const string P, const int cx, const int y, const int W, const int H)
  {
   color  cWell   = Mix(InpBgColor, clrBlack, 0.28);
   color  cCardBd = Mix(InpBgColor, clrWhite, 0.11);
   int    tagW    = CX(6);
   int    x       = cx + tagW;
   int    w       = W - tagW;
   int    area    = H - 2 * g_lhs - 10;
   int    yBot    = y + 2 + area;
   double top     = 1.5;
   for(int h = 0; h < 24; h++)
      if(g_usual[h] > top)
         top = g_usual[h];
   top *= 1.05;
   double sw = (double)(w - 4) / 24.0;
   int    bw = MathMax(3, (int)MathRound(sw * 0.66));
   int    hn = HourNow(), roll = RolloverHour();
   MakeRect(P + "uwell", x, y, w, area + 4, cWell, cCardBd, "", 4);
   MakeRect(P + "un", x + 2, yBot - (int)MathRound(area / top), w - 4, 1, Mix(cWell, clrWhite, 0.24), clrNONE, "", 4);
   int off = LocalOff();
   for(int h = 0; h < 24; h++)
     {
      int bx = x + 2 + (int)MathRound(h * sw + (sw - bw) / 2.0);
      if(g_usual[h] >= 0.0)
        {
         int hh = MathMax(2, (int)MathRound(area * g_usual[h] / top));
         MakeRect(P + "u" + (string)h, bx, yBot - hh + 1, bw, hh, (h == roll) ? CLR_DIM : BarColor(LevelOf(g_usual[h])),
                  (h == hn) ? clrWhite : clrNONE, "", 5);
        }
      if(h % 3 == 0)
        {
         int lx = x + 2 + (int)MathRound(h * sw + sw / 2.0);
         int lh = (int)((((long)h * 3600 + off) % 86400 + 86400) % 86400 / 3600);
         MakeLabel(P + "hm" + (string)h, lx, yBot + 5, StringFormat("%02d", h), CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_UPPER, "", 4);
         MakeLabel(P + "hl" + (string)h, lx, yBot + 5 + g_lhs, StringFormat("%02d", lh), CLR_DIM, g_fsS, FONT_MONO, ANCHOR_UPPER, "", 4);
        }
     }
   MakeLabel(P + "tm", cx, yBot + 5, "MT5", CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, "", 4);
   MakeLabel(P + "tl", cx, yBot + 5 + g_lhs, "local", CLR_DIM, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, "", 4);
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
   for(int g = 1; g < NGROUPS; g++)                    // 1.07: the other groups
     {
      int all = 0;
      for(int p = FXV_PAIRS; p < g_nSym; p++)
         if(g_p[p].grp == g)
            all++;
      if(all == 0)
         continue;
      KV((g == 1) ? "Groups" : "", StringFormat("%s: %d of %d found, %d read", g_gName[g], g_gFound[g], all, g_gM5[g]),
         (g_gFound[g] < all) ? CLR_WARN : CLR_TEXT);
     }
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
   g_dlTitle = "DAY (FX 28)";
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
   double dp = DayPct();                       // 1.07: the gauge
   if(dp >= 0.0)
      KV("Rank", StringFormat("%s percentile of the last %d days: %s", Ordinal((int)MathRound(dp)), g_ddGN[G_FX],
                              Lower(GaugeWord(YearBucket(dp), "day"))), YearColor(YearBucket(dp)));
   else
      if(g_ddGN[G_FX] < DAY_DIST_MIN)
         KV("Rank", StringFormat("needs %d days of M15 history (%d so far)", DAY_DIST_MIN, g_ddGN[G_FX]), CLR_MUTED);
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
   if(g_ddGN[G_FX] > 0)
      DLWrap(StringFormat("The gauge ranks today among the completed days %s to %s, each one's M15 Rogers-Satchell sum "
                          "against its own last 20 days (the median of the pairs). Low below the 35th percentile, high "
                          "above the 65th.", DateText(g_ddGFirst[G_FX]), DateText(g_ddGLast[G_FX])));
   DLWrap("Published as FXV_TODAY for SmaEngulfScanner's busy days (off by default there since 1.35).");
  }
//+------------------------------------------------------------------+
void DetWeek()
  {
   g_dlTitle = "WEEK (FX 28)";
   if(!g_dOk)
     {
      DLWrap("The last 5 days' volatility against the last 20 days', once the D1 history is in.");
      return;
     }
   if(g_dPct5 >= 0.0 && g_dSeries >= 20)             // 1.07: the gauge
      KV("Rank", StringFormat("%s percentile of the last %d days: %s", Ordinal((int)MathRound(g_dPct5)), g_dSeries,
                              Lower(GaugeWord(YearBucket(g_dPct5), "week"))), YearColor(YearBucket(g_dPct5)));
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
   g_dlTitle = "MONTH (FX 28)";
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
   DL("Very calm < 10th \x00B7 calm < 35th \x00B7 average < 65th", CLR_MUTED);
   DL("lively < 90th \x00B7 very lively from the 90th", CLR_MUTED);
   DLWrap("Read it against its own history: high-vol pairs like GBPJPY lift the level.");
  }
//+------------------------------------------------------------------+
//| 1.07: a group's box. FX 28: its 8 currencies (pairs are never     |
//| shown). The others: each symbol's hour now, today, week and month |
//| rank and 20-day vol, the group's usual busiest hour, its breaks   |
//| and the symbols this broker hasn't got.                           |
//+------------------------------------------------------------------+
void DetGroup(const int g)
  {
   g_dlTitle = g_gTitle[g];
   string tc, wc, mc;
   color  tcc, wcc, mcc;
   CellToday(g, tc, tcc);
   CellPct(g, true, wc, wcc);
   CellPct(g, false, mc, mcc);
   DL(StringFormat("Today %s \x00B7 week %s \x00B7 month %s", tc, wc, mc), CLR_TEXT);
   double gdp = GroupDayPct(g);                      // 1.08: the group's Day gauge
   if(gdp >= 0.0)
      DL(StringFormat("Day: %s percentile of its last %d days (%s to %s)", Ordinal((int)MathRound(gdp)), g_ddGN[g],
                      DateText(g_ddGFirst[g]), DateText(g_ddGLast[g])), YearColor(YearBucket(gdp)));
   else
      if(g_ddGN[g] < DAY_DIST_MIN && ((g == G_FX) ? g_nFound : g_gFound[g]) > 0)
         DL(StringFormat("Day: its rank needs %d days of M15 history (%d so far)", DAY_DIST_MIN, g_ddGN[g]), CLR_MUTED);
   DL("         now     today   week    month   20-day vol", CLR_MUTED);
   if(g == G_FX)
     {
      for(int c = 0; c < FXV_CCYS; c++)
        {
         double nv[FXV_PAIRS], tv[FXV_PAIRS], wv[FXV_PAIRS], mv[FXV_PAIRS], vv[FXV_PAIRS];
         int    nn = 0, nt = 0, nw = 0, nm = 0, nvv = 0;
         for(int p = 0; p < FXV_PAIRS; p++)
           {
            if(StringFind(g_pairName[p], g_ccy[c]) < 0)
               continue;
            if(g_p[p].now >= 0.0)
               nv[nn++] = g_p[p].now;
            if(g_p[p].today >= 0.0)
               tv[nt++] = g_p[p].today;
            if(g_p[p].p5 >= 0.0)
               wv[nw++] = g_p[p].p5;
            if(g_p[p].p20 >= 0.0)
               mv[nm++] = g_p[p].p20;
            if(g_p[p].v20 >= 0.0)
               vv[nvv++] = g_p[p].v20;
           }
         double t = MedianOf(tv, nt);
         DL(StringFormat("%-8s %s %s %s %s %s", g_ccy[c], FxOr(MedianOf(nv, nn)), FxOr(t), PctOr(MedianOf(wv, nw)),
                         PctOr(MedianOf(mv, nm)), VolOr(MedianOf(vv, nvv))), (t >= 0.0) ? LevelColor(LevelOf(t)) : CLR_TEXT);
        }
      DLWrap("Each currency: the median of its 7 pairs. Pairs are never shown, only currencies. FX 28's own figures "
             "are the panel's top rows and the Day / Week / Month gauges.");
      return;
     }
   int shown = 0;
   for(int p = FXV_PAIRS; p < g_nSym; p++)
     {
      if(g_p[p].grp != g || !g_p[p].found)
         continue;
      string now = (g_p[p].m5ok && g_p[p].now < 0.0 && g_gOpenNow[g]) ? " shut  " : FxOr(g_p[p].now);
      DL(StringFormat("%-8s %s %s %s %s %s", g_p[p].name, now, FxOr(g_p[p].today), PctOr(g_p[p].p5),
                      PctOr(g_p[p].p20), VolOr(g_p[p].v20)), (g_p[p].today >= 0.0) ? LevelColor(LevelOf(g_p[p].today)) : CLR_TEXT);
      shown++;
     }
   if(shown == 0)
      DL("None of these symbols at this broker.", CLR_MUTED);
   // usual busiest hour and the breaks
   int pk = -1;
   for(int h = 0; h < 24; h++)
      if(g_gUsual[g * 24 + h] >= 0.0 && (pk < 0 || g_gUsual[g * 24 + h] > g_gUsual[g * 24 + pk]))
         pk = h;
   datetime d0 = DayStart(TimeTradeServer());
   if(pk >= 0)
      KV("Busiest", Both(d0 + pk * 3600, d0 + (pk + 1) * 3600) + "  " + Fx(g_gUsual[g * 24 + pk]),
         LevelColor(LevelOf(g_gUsual[g * 24 + pk])));
   string breaks = "", reopen = "";
   for(int h = 0; h < 24; h++)
     {
      int nClosed = 0, nRe = 0, n = 0;
      for(int p = FXV_PAIRS; p < g_nSym; p++)
        {
         if(g_p[p].grp != g || !g_p[p].m5ok)
            continue;
         n++;
         if(g_p[p].hst[h] == 1)
            nClosed++;
         if(g_p[p].hst[h] == 2)
            nRe++;
        }
      if(n > 0 && nClosed * 2 >= n)
         breaks += ((breaks == "") ? "" : " ") + StringFormat("%02d", h);
      if(nRe > 0)
         reopen += ((reopen == "") ? "" : " ") + StringFormat("%02d", h);
     }
   if(breaks != "")
      KV("Shut", breaks + " MT5 (most of them)", CLR_MUTED);
   if(reopen != "")
      KV("Reopen", reopen + " MT5: spreads wide, left out", CLR_MUTED);
   if(g_gMissing[g] != "")
      DLWrap("Not at this broker: " + g_gMissing[g] + ".", CLR_WARN);
   DLWrap("Each symbol against its own past only: now and today vs the same hours on its last 20 trading days, week "
          "and month ranked in its own year. The group is their median" + ((g == G_METAL) ? " (gold's crosses count once)." : "."));
  }
//+------------------------------------------------------------------+
string FxOr(const double v)  { return((v >= 0.0) ? StringFormat("%5.2fx ", v) : "   -   "); }
string PctOr(const double v) { return((v >= 0.0) ? StringFormat("%-7s", Ordinal((int)MathRound(v))) : "-      "); }
string VolOr(const double v) { return((v >= 0.0) ? StringFormat("%5.1f%%", v) : "    -"); }
//+------------------------------------------------------------------+
