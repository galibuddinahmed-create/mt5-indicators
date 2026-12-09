//+------------------------------------------------------------------+
//|                                          BandReversalScanner.mq5 |
//|  One panel for the 28 FX pairs: per pair and timeframe, a close  |
//|  outside the outer Bollinger Band followed by an engulfing back  |
//|  the other way (a reversal). SmaEngulfScanner turned around:     |
//|  alerts from the Asia (Tokyo) open to an hour before the         |
//|  Frankfurt open and from the London close to an hour before the  |
//|  New York rollover, by default only for pairs on neither         |
//|  CurrencyStrengthMatrix's nor FxMomentumMatrix_H1's list.        |
//|                                                                  |
//|  A SELL (a BUY is the mirror):                                   |
//|  - the engulfed candle (in a 3- / 4-candle engulfing, it or one  |
//|    of the pin bars / hanging men after it) closed above the      |
//|    upper band (SMA 20 + 2 standard deviations of the closes);    |
//|  - the bands were wide there: their width at least InpWideX      |
//|    times its average over the InpWideBars candles before;        |
//|  - then a bearish engulfing (CandleSetups 3.10's rule, as in     |
//|    SmaEngulfScanner) closing at or beyond the 78.6% fib level of |
//|    its own range, and not touching both the middle band and an   |
//|    outer band (SmaEngulfScanner's Bollinger rule);               |
//|  - StochDivergence's blue line at or above 80 on the engulfing   |
//|    candle or the 2 before it, and above 50 on the engulfing.     |
//|  Copied unchanged from SmaEngulfScanner 1.37: the engulfing,     |
//|  indecision, close-in-range, Bollinger-rule, stochastic and      |
//|  trendline-break code,                                           |
//|  the built-in CSM / FMM lists, the pair lookup, alerts and push. |
//|  If those change there, port the change here by hand.            |
//|  1.01: the lists line counts the pairs the list rule lets alert  |
//|  ("Eligible: 15/28 pairs"), and its tooltip names them.          |
//|  1.02: the Ledger link, as SmaEngulfScanner's: a heartbeat for   |
//|  Ledger (<server>_scanner.json in the log folder), Ledger's      |
//|  ledger.txt read back, and its status on the info line.          |
//|  1.03: the alert window was off by default (alerts at any hour). |
//|  1.04: on again (InpAlertWindow, renamed back from 1.03's        |
//|  InpSessionOnly), Galib's choice: alerts in Asian hours only.    |
//|  1.05: a signal alerts if its candle closed in the window, both  |
//|  ends included, so the candle closing at 07:00 Frankfurt too.    |
//|  1.06: a second window, on by default (InpLateWindow, Galib's    |
//|  request): from the London close (16:00 London) to an hour       |
//|  before the New York rollover (17:00 New York).                  |
//|  Design notes: docs/BandReversalScanner.md.                      |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.06"
#define   BRS_VERSION   "1.06"   // keep equal to #property version: the heartbeat tells Ledger which copy runs
#property description "The 28 FX pairs on the timeframes you pick: a close outside the outer Bollinger Band while the bands are"
#property description "wide, then an engulfing back the other way (SmaEngulfScanner's rules), with StochDivergence's blue line at or"
#property description "above 80 (SELL) / at or below 20 (BUY). Alerts from the Asia open to an hour before the Frankfurt open and"
#property description "from the London close to an hour before the New York rollover, by default only for pairs on neither"
#property description "CSM's nor FMM_H1's list (built in). Click a cell to open it."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_LIST_RULE
  {
   LST_ALL         = 0,   // All pairs (lists ignored)
   LST_NEITHER     = 1,   // On neither list (CSM and FMM both leave it out)
   LST_NOT_BOTH    = 2,   // Not on both lists (at most one lists it)
   LST_NOT_AGAINST = 3    // Not on both lists the other way (no fading a trend both agree on)
  };

//--- CandleSetups 3.10's rules: same values and labels (as SmaEngulfScanner)
enum EOutsideRule
  {
   OB_RULE_ANY     = 0,  // Either: scanner rule OR original rule (most signals)
   OB_RULE_SCANNER = 1,  // Higher high + lower low, direction = candle colour (same as scanner)
   OB_RULE_TUNED   = 2   // Original: close near the end, uses the OB_ settings below
  };

enum EEngulfRule
  {
   EB_RULE_ANY   = 3,   // Either: scanner rule OR original rule (most signals)
   EB_RULE_CLOSE = 0,   // Close beyond previous open (same as scanner)
   EB_RULE_BODY  = 1,   // Strict: body engulfs previous body (scanner strict)
   EB_RULE_TUNED = 2    // Original: full body cover, uses the EB_ settings below
  };

//--- inputs
input group "Pairs"
input string InpSymbols      = "EURUSD,GBPUSD,AUDUSD,NZDUSD,USDJPY,USDCAD,USDCHF,EURGBP,EURJPY,EURCHF,EURAUD,EURNZD,EURCAD,GBPJPY,GBPCHF,GBPAUD,GBPNZD,GBPCAD,AUDJPY,AUDNZD,AUDCAD,AUDCHF,NZDJPY,NZDCAD,NZDCHF,CADJPY,CADCHF,CHFJPY"; // Pairs, comma-separated (NAME=BROKERSYMBOL forces a name)
input bool   InpSortPairs    = true;          // Pairs in alphabetical order (off = in the order listed)
input string InpSymbolSuffix = "";            // Broker suffix, e.g. .a (common ones are found anyway)
input ENUM_LIST_RULE InpListRule = LST_NEITHER; // Alert only for pairs

input group "Timeframes"
input bool  InpM1  = false;                // Scan M1
input bool  InpM2  = false;                // Scan M2
input bool  InpM3  = false;                // Scan M3
input bool  InpM4  = false;                // Scan M4
input bool  InpM5  = true;                 // Scan M5
input bool  InpM6  = true;                 // Scan M6
input bool  InpM10 = true;                 // Scan M10
input bool  InpM12 = true;                 // Scan M12
input bool  InpM15 = true;                 // Scan M15
input bool  InpM20 = true;                 // Scan M20
input bool  InpM30 = true;                 // Scan M30
input bool  InpH1  = false;                // Scan H1
input bool  InpH2  = false;                // Scan H2
input bool  InpH3  = false;                // Scan H3
input bool  InpH4  = false;                // Scan H4
input bool  InpH6  = false;                // Scan H6
input bool  InpH8  = false;                // Scan H8
input bool  InpH12 = false;                // Scan H12
input bool  InpD1  = false;                // Scan D1
input bool  InpW1  = false;                // Scan W1

input group "Setup"
input int    InpMAPeriod  = 20;            // Bollinger period (the middle line: SMA on close)
input double InpBandDev   = 2.0;           // Bollinger deviation
input double InpWideX     = 1.5;           // Wide bands: width at least this many times its average (0 = any width)
input int    InpWideBars  = 100;           // ...its average over this many candles before the one that closed outside
input double InpCloseFib  = 78.6;          // Engulfing must close at or beyond this fib % of its own range (0 = off)
input bool   InpBandRule  = true;          // Invalid if the engulfing touches the middle band and an outer band
input int    InpShowBars  = 5;             // Keep BUY / SELL in the grid for N candles (1-10)

input group "Stochastic filter (StochDivergence's blue Sto Main line)"
input bool   InpStochFilter  = true;       // SELL only after the line reached the high level, BUY the low level
input int    InpStochK       = 5;          // %K period (StochDivergence's KPeriod)
input int    InpStochSlowing = 3;          // Slowing (StochDivergence's Slowing)
input double InpStochHigh    = 80.0;       // SELL: the line at or above this
input double InpStochLow     = 20.0;       // BUY: the line at or below this
input int    InpStochBars    = 3;          // ... on the engulfing candle or the N-1 before it
input bool   InpStochSigSide = true;       // ...and the engulfing candle's own line past the middle level
input double InpStochMid     = 50.0;       // Middle level: a SELL's engulfing candle above it, a BUY's below it

input group "Engulfing (CandleSetups 3.10's rule)"
input EEngulfRule EngulfRule     = EB_RULE_TUNED;
input bool   EB_SkipIfOutside    = false;    // No engulfing on a bar that is also an outside bar (CandleSetups: on)
input double EB_CloseWithinXpct  = 40.0;
input double EB_MinBodyPct       = 0.0;
input double EB_MaxBodyPct       = 100.0;
input int    EB_SizeRatioPct     = 100;
input double EB_TolerancePips    = 2.0;
input bool   EB_MustBreak        = false;    // Close beyond previous bar's high/low
input bool   EB_PrevOppColor     = false;    // Previous bar must be opposite color

input group "Outside bars (CandleSetups 3.10's rule)"
input bool   InpOutsideTrigger   = false;    // Outside bars count as triggers too
input EOutsideRule OutsideRule   = OB_RULE_TUNED;
input double OB_CloseWithinXpct  = 40.0;
input double OB_MinBodyPct       = 0.0;
input double OB_MaxBodyPct       = 100.0;

input group "Engulfing after indecision candles (CandleSetups' pin bars and hanging men)"
input int    InpMaxMiddle        = 2;        // Up to this many pin bars / hanging men between the engulfed candle and the engulfing (0-2)
input double PB_CloseWithinXpct  = 50.0;
input double PB_MinOuterWickPct  = 50.0;
input int    PB_ClearBars        = 5;        // Nose must clear this many prior bars
input int    PB_ClearPips        = 0;        // ...by at least this many pips (CandleSetups: 10)
input bool   PB_CheckColor       = false;    // Body color must match direction
input double HM_CloseWithinXpct  = 50.0;
input double HM_MinInnerWickPct  = 50.0;
input int    HM_MinTrendBars     = 5;
input double HM_TolerancePips    = 2.0;

input group "Trendline break (the line against the trade, as Galib draws it)"
input bool   InpTlOnly       = false;    // Alert only when the pattern broke a trendline (weak or strong)
input int    InpTlMinBars    = 3;        // The line starts at least this many candles before the break
input int    InpTlMaxBars    = 11;       // ...and at most this many
input int    InpTlMaxPierce  = 2;        // Wicks that may go through the line before the break
input double InpTlMinMoveAtr = 2.0;      // The move along the line is at least this many ATR(14)
input double InpTlMinPastPct = 10.0;     // A break has at least this % of the candle's body past the line
input double InpTlStrongPct  = 50.0;     // Strong: at least this % of the body past the line
input double InpTlLargeBody  = 1.2;      // ...and a body this many times the average of the 5 candles before

input group "Scanning & alerts"
input int    InpRescanSeconds  = 5;        // Rescan every N seconds
input bool   InpAlerts         = true;     // Popup alert on a new BUY / SELL
input bool   InpPush           = true;     // Push to your phone (MT5 app; MetaQuotes ID in Tools > Options > Notifications)
input bool   InpPrintToLog     = true;     // Print the signals to the Experts log when they change
input bool   InpLogSignals     = true;     // Alert log: every alert to a CSV (Common\Files\BandReversalScanner\<server>_alerts.csv)
input bool   InpLedgerLink     = true;     // Ledger link: a heartbeat for Ledger, and Ledger's status on the info line
input bool   InpAlertWindow    = true;     // Alerts only in the Asian session (and the late window below), Monday to Friday
input bool   InpMondays        = true;     // Alerts on Mondays too
input string InpAsiaOpen       = "09:00";  // Asia (Tokyo) open, Tokyo time
input string InpFrankfurtOpen  = "08:00";  // Frankfurt open, Frankfurt time
input int    InpStopBefore     = 60;       // Stop alerts this many minutes before the Frankfurt open
input bool   InpLateWindow     = true;     // Late window too: from the London close to before the New York rollover
input string InpLondonClose    = "16:00";  // London close, London time
input string InpRollover       = "17:00";  // New York rollover, New York time
input int    InpLateStopBefore = 60;       // Stop late alerts this many minutes before the rollover
input int    InpAlertWithin    = 15;       // Alert only within N seconds of the candle close; later ones are not alerted (0 = no limit)

input group "Panel"
input int   InpX            = 10;          // Panel X offset (pixels)
input int   InpY            = 25;          // Panel Y offset (pixels)
input int   InpFontSize     = 9;           // Font size
input color InpBgColor      = C'22,24,32'; // Background
input color InpBorderColor  = C'70,70,90'; // Border
input color InpHeaderColor  = clrGold;     // Header text
input color InpInfoColor    = clrSilver;   // Info text
input color InpPairColor    = C'226,229,237'; // Pair name
input color InpBuyColor     = clrLime;     // BUY on the last closed candle
input color InpBuyOldColor  = clrMediumSeaGreen; // BUY on an earlier candle
input color InpSellColor    = clrTomato;   // SELL on the last closed candle
input color InpSellOldColor = clrSalmon;   // SELL on an earlier candle
input color InpBandColor    = C'245,166,35'; // band (closed outside a wide band, no engulfing yet); also warnings
input color InpDimColor     = C'105,105,120'; // No setup, not allowed by the lists, loading
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb
input string InpTemplate    = "regular currency pair ltf fx (clean)"; // Click: template for the chart it opens ("" = none)

#include <IndexSessions.mqh>       // Trim, Upper, SuffixOk, ParseHHMM, DayStart, ZoneOffsetSec

//+------------------------------------------------------------------+
//| The lists, built in as in SmaEngulfScanner 1.36: CurrencyStrength-|
//| Matrix's and FxMomentumMatrix_H1's own math files, included       |
//| unchanged, each in its own namespace (the two use the same global |
//| names, so they can't share one). The "inputs" those files read    |
//| are constants here, equal to CSM 2.93's and FMM_H1 1.11's         |
//| defaults (Galib's FTMO chart settings). A change to either file   |
//| changes these lists too. The list rules on top are copied from    |
//| CurrencyStrengthMatrix.mq5 (ComputeScanner) and                   |
//| FxMomentumMatrix.mqh (SectionOf, Recalc's loading rule), through  |
//| SmaEngulfScanner.                                                 |
//+------------------------------------------------------------------+
namespace BrsCsm
  {
   const int             InpROCPeriod     = 14;         // Return lookback (bars)
   const ENUM_TIMEFRAMES InpTimeframe     = PERIOD_H1;  // Primary timeframe
   const bool            InpUseMTF        = true;       // Blend a confirmation timeframe
   const ENUM_TIMEFRAMES InpConfirmTF     = PERIOD_H4;  // Confirmation timeframe
   const double          InpPrimaryWeight = 0.65;       // Weight on primary TF
   const bool            InpVolNormalize  = true;       // ATR-normalize returns
   const int             InpATRPeriod     = 14;         // ATR period for normalization
   const bool            InpZScoreScale   = true;       // Scale output to bounded z-score
   const double          InpScaleCap      = 10.0;       // Output clamp (+/-)
   const double          InpMinRawSd      = 0.0;        // 0 = off: keep BRS's original un-dampened CSM rules
   const int             InpSmoothPeriod  = 3;          // EMA smoothing on strength (bars)
   const string          InpSuffix        = "";         // Broker symbol suffix
   const double          InpMinSpread     = 1.0;        // Potential trade: min strength gap (strong - weak)
#include <CurrencyStrengthCore.mqh>

   int g_list[PAIR_COUNT];   // POTENTIAL TRADES per g_pairs index: +1 BUY, -1 SELL, 0 not listed

   //+---------------------------------------------------------------+
   //| CurrencyStrengthMatrix 2.93's ComputeScanner + PublishList:     |
   //| every strong (> 0) vs weak (< 0) currency with a gap >=         |
   //| InpMinSpread, as the pair FindTradablePair finds. InpScanCount  |
   //| is 0 (every pair), so no cap.                                   |
   //+---------------------------------------------------------------+
   void BuildList()
     {
      ArrayInitialize(g_list, 0);
      for(int sCi = 0; sCi < CCY_COUNT; sCi++)
        {
         if(!g_valid[sCi] || g_strength[sCi] <= 0.0)
            continue;
         for(int wCi = 0; wCi < CCY_COUNT; wCi++)
           {
            if(!g_valid[wCi] || g_strength[wCi] >= 0.0)
               continue;
            double gap = g_strength[sCi] - g_strength[wCi];
            if(gap < InpMinSpread)
               continue;
            int pIdx, dir;
            if(!FindTradablePair(g_ccy[sCi], g_ccy[wCi], pIdx, dir))
               continue;
            g_list[pIdx] = dir;
           }
        }
     }
  }

namespace BrsFmm
  {
   enum ENUM_IMM_TF_MODE
     {
      IMM_TF_FIXED = 0,
      IMM_TF_CHART = 1
     };
   const ENUM_IMM_TF_MODE InpTFMode        = IMM_TF_FIXED;
   const int              InpROCPeriod     = 14;          // Return lookback (bars)
   const ENUM_TIMEFRAMES  InpTimeframe     = PERIOD_H1;   // Primary timeframe
   const bool             InpUseMTF        = true;        // Blend a confirmation timeframe
   const ENUM_TIMEFRAMES  InpConfirmTF     = PERIOD_H2;   // Confirmation timeframe
   const double           InpPrimaryWeight = 0.65;        // Weight on primary TF
   const int              InpATRPeriod     = 14;          // ATR period for normalization
   const int              InpSmoothPeriod  = 3;           // EMA smoothing on momentum (bars)
   const double           InpMinValue      = 0.5;         // Sections from this |VALUE|
   const int              InpADXPeriod     = 14;          // move state only (not used for the list)
   const double           InpADXTrend      = 23.0;
   const int              InpADXSlope      = 3;
   const int              InpExtEMA        = 50;
   const double           InpStretchEarly  = 3.0;
   const double           InpStretchMax    = 5.5;
#include <IndexMomentumCore.mqh>

#define FMM_LOAD_TIMEOUT 60   // s, FxMomentumMatrix.mqh's LOAD_TIMEOUT

   //+---------------------------------------------------------------+
   //| FxMomentumMatrix.mqh's SectionOf, as PublishList writes it: +1  |
   //| UPTRENDS (VALUE >= +InpMinValue), -1 DOWNTRENDS, 0 otherwise.   |
   //+---------------------------------------------------------------+
   int ListOf(const bool ok, const IMC_State &s)
     {
      if(!ok || !s.primOk)
         return(0);
      if(MathAbs(s.value) < InpMinValue)
         return(0);
      return((s.value >= 0.0) ? 1 : -1);
     }
  }

//--- constants
#define PREFIX        "BRS_"
#define GV_PREFIX     "BRS_A_"
#define GV_SCROLL     "BRS_S_"
#define LOG_DIR       "BandReversalScanner"   // alert log folder in Common\Files
#define LEDGER_FILE   "ledger.txt"            // Ledger's heartbeat in LOG_DIR (1.02)
#define BEAT_SECONDS  10                      // heartbeat written and ledger.txt read every N seconds
#define LEDGER_FRESH  60                      // s: Ledger counts as running while it rewrote ledger.txt this recently
#define LEDGER_LAG    30                      // s Ledger may take to read an alert before it counts as behind
#define POP_TAG       "Band reversal: "       // popups start with this
#define PUSH_TAG      "Band rev: "            // pushes start with this
#define LIST_GRACE    60           // s a list may be gone (PC waking up) before it counts as off
#define CLOSE_SECONDS 15           // scan every second in the first N seconds of each minute
#define FONT_NAME     "Consolas"
#define MAX_PAIRS     40
#define MAX_RETRIES   12
#define MAX_SHOW      10
#define MAX_WIDE_BARS 500
#define TL_ATR        14           // ATR period for the trendline break's move size
#define PUSH_GAP      6            // s between pushes: MT5 allows at most 10 a minute
#define PUSH_MAX      255          // MT5's longest push message

//--- can MT5 send pushes (PushState)
#define PUSH_OK       0
#define PUSH_OFF      1            // "Enable Push notifications" is off in MT5's options
#define PUSH_NO_ID    2            // no MetaQuotes ID entered in MT5's options

//--- Ledger (LedgerState, 1.02)
#define LEDGER_OK     0            // Ledger is running and has the last alert
#define LEDGER_OFF    1            // no ledger.txt from Ledger for LEDGER_FRESH s
#define LEDGER_BEHIND 2            // the last alert is LEDGER_LAG s old and Ledger doesn't have it
#define LEDGER_NEWER  3            // Ledger found a newer BandReversalScanner installed: MT5 must reload it

//--- a CSM / FMM list (ListState)
#define LIST_LIVE     0
#define LIST_WAIT     1            // not built for less than LIST_GRACE: its alerts wait
#define LIST_OFF      2            // not built for LIST_GRACE or longer: alerts pause

//--- trigger patterns (bits)
#define PAT_ENGULF    1
#define PAT_OUTSIDE   2

//--- cell states
#define CELL_LOADING  0            // history not loaded yet
#define CELL_NA       1            // pair not found at this broker
#define CELL_NONE     2            // no setup
#define CELL_BAND     3            // closed outside a wide band, the stochastic at its level, no engulfing yet
#define CELL_SIGNAL   4            // engulfing back after the close outside

// trendline break in a signal's pattern (SmaEngulfScanner 1.24)
#define TL_NONE       0
#define TL_WEAK       1
#define TL_STRONG     2

//--- grid columns, in characters from the panel's text edge
#define COL_CSM       8
#define COL_FMM       10
#define COL_TF0       13
#define TF_PITCH      8

struct PairRow
  {
   string            name;      // as typed in the pair list, upper case
   string            forced;    // broker symbol forced with NAME=SYMBOL
   string            sym;       // broker symbol in use
   string            tried;     // names tried when it wasn't found
   bool              ok;        // found at this broker
   int               digits;
   double            pip;       // CandleSetups' pip: 10 points on 3 / 5 digit symbols
   int               csm;       // CSM's list: +1 buy, -1 sell, 0 not listed
   int               fmm;       // FMM's list: +1 UPTRENDS, -1 DOWNTRENDS, 0 not listed
  };

struct Cell
  {
   int               state;     // CELL_*
   double            sto;       // stochastic main line on the last closed candle
   double            upper;     // the bands on the last closed candle
   double            lower;
   double            wideNow;   // ...their width over its average, 0 = unknown
   int               bandDir;   // CELL_BAND: the reversal it is set for: -1 SELL (closed above the upper band), +1 BUY
   datetime          bandAt;    // CELL_BAND / CELL_SIGNAL: open time of the candle that closed outside
   double            bandLevel; // ...the band it closed beyond
   double            bandX;     // ...the bands' width there over its average
   int               sigDir;    // CELL_SIGNAL: +1 BUY, -1 SELL
   int               sigAge;    // candles closed since the signal candle
   datetime          sigTime;   // signal candle's open time
   int               sigKind;   // PAT_ENGULF | PAT_OUTSIDE
   double            sigSto;    // the stochastic's low (BUY) / high (SELL) in the signal's window
   double            sigStoBar; // the stochastic on the signal candle itself
   double            sigClose;  // where the trigger closed in its range, % from its low (BUY) / high (SELL)
   int               sigMid;    // indecision candles between the engulfed candle and the engulfing (0-2)
   double            sigPx, sigHi, sigLo; // the signal candle's close, high and low
   int               tlState;   // trendline break in the pattern: TL_NONE / TL_WEAK / TL_STRONG
   int               tlBars;    // candles from the line's start to the break
   double            tlPast;    // % of the break candle's body past the line
   double            tlSize;    // its body / the average body of the 5 candles before
   double            tlAnchor;  // the wick tip the line starts from
   datetime          tlAnchorAt; // that candle's open time
   double            tlLine;    // the line at the break candle
   datetime          seenTime;  // the age-0 signal candle the scanner has seen closed
   datetime          seenAt;    // local time it was first seen; the lists must be newer
  };

//--- state
ENUM_TIMEFRAMES g_tfs[];
PairRow         g_rows[];
Cell            g_cells[];               // row * g_nTf + timeframe
int             g_nRows        = 0;
int             g_nTf          = 0;
int             g_pending      = 0;
int             g_retries      = 0;
int             g_timerSeconds = 0;
datetime        g_lastScan     = 0;
bool            g_firstScan    = true;
bool            g_csmLive      = false;
bool            g_fmmLive      = false;
datetime        g_csmBeat      = 0;      // local time each list was last built
datetime        g_fmmBeat      = 0;
datetime        g_csmLost      = 0;      // local time CSM's list was first seen not built, 0 while built
datetime        g_fmmLost      = 0;      // the same for FMM's
datetime        g_lastRead     = 0;      // local time of the last UpdateLists
BrsFmm::IMC_State g_fmmM[];              // FMM's momentum per row
bool            g_fmmPair[];             // ...the row is found and one of FMM_H1's 28 pairs
int             g_csmIdx[];              // row -> CurrencyStrengthCore's g_pairs index, -1 = not one of its 28
datetime        g_fmmInit      = 0;      // local time FMM's part started loading (its 60 s timeout)
bool            g_listsInit    = false;  // InitLists ran: handles to release
bool            g_pauseShown   = false;
string          g_lastLog      = "";
string          g_newMsgs[];
string          g_pushQueue[];           // phone messages waiting to be sent, oldest first
datetime        g_lastPush     = 0;      // local time of the last push attempt
int             g_pushState    = PUSH_OK; // PUSH_*, checked every scan while push is on
bool            g_pushWarned   = false;  // the "not set up" popup has been shown
datetime        g_started      = 0;      // Ledger link (1.02): TimeGMT() at start-up
datetime        g_lastBeat     = 0;      // local time of the last heartbeat
string          g_lastAlertId  = "";     // the last alert written to the log
datetime        g_lastAlertUtc = 0;      // ...when it went out, UTC
int             g_alertsToday  = 0;      // alerts logged since midnight, this PC's clock
int             g_alertsDay    = 0;      // the day they count for, yyyymmdd
int             g_ledgerState  = LEDGER_OFF;
long            g_ledgerSent   = 0;      // ledger.txt: when Ledger last wrote it, UTC ms
string          g_ledgerVer    = "";     // ...Ledger's version
string          g_ledgerHas    = "";     // ...the newest alert it holds for this server
long            g_ledgerHasUtc = 0;      // ...when that alert went out, UTC ms
string          g_installed    = "";     // ...the newest BandReversalScanner it found installed
int             g_openMin      = 540;    // when alerts start: InpAsiaOpen, minutes after midnight Tokyo time
int             g_closeMin     = 420;    // when alerts end: InpFrankfurtOpen - InpStopBefore, minutes after midnight Frankfurt time
int             g_lateOpenMin  = 960;    // late window start: InpLondonClose, minutes after midnight London time
int             g_lateCloseMin = 960;    // late window end: InpRollover - InpLateStopBefore, minutes after midnight New York time
string          g_bkName[];              // broker symbols, for the name scan at start-up
string          g_bkUpper[];

//--- panel and scrolling
double          g_cw           = 7.0;    // character width (px)
int             g_lineH        = 18;     // line height (px)
int             g_scroll       = 0;      // first visible row
int             g_visible      = 0;      // rows shown
int             g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel bounds
int             g_thumbY       = 0;
int             g_slotRow[];             // visible row slot -> index in g_rows
string          g_used[];                // object names in the current layout
bool            g_hover        = false;
long            g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;

//+------------------------------------------------------------------+
int OnInit()
  {
   ArrayResize(g_tfs, 0);
   AddTf(InpM1,  PERIOD_M1);
   AddTf(InpM2,  PERIOD_M2);
   AddTf(InpM3,  PERIOD_M3);
   AddTf(InpM4,  PERIOD_M4);
   AddTf(InpM5,  PERIOD_M5);
   AddTf(InpM6,  PERIOD_M6);
   AddTf(InpM10, PERIOD_M10);
   AddTf(InpM12, PERIOD_M12);
   AddTf(InpM15, PERIOD_M15);
   AddTf(InpM20, PERIOD_M20);
   AddTf(InpM30, PERIOD_M30);
   AddTf(InpH1,  PERIOD_H1);
   AddTf(InpH2,  PERIOD_H2);
   AddTf(InpH3,  PERIOD_H3);
   AddTf(InpH4,  PERIOD_H4);
   AddTf(InpH6,  PERIOD_H6);
   AddTf(InpH8,  PERIOD_H8);
   AddTf(InpH12, PERIOD_H12);
   AddTf(InpD1,  PERIOD_D1);
   AddTf(InpW1,  PERIOD_W1);
   g_nTf = ArraySize(g_tfs);

   if(g_nTf == 0)
     {
      Print("BandReversalScanner: turn on at least one timeframe.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMAPeriod < 2 || InpBandDev <= 0.0 || InpWideX < 0.0 || InpWideBars < 1 || InpWideBars > MAX_WIDE_BARS
      || InpShowBars < 1 || InpShowBars > MAX_SHOW || InpCloseFib < 0.0 || InpCloseFib > 100.0
      || InpMaxMiddle < 0 || InpMaxMiddle > 2 || PB_ClearBars < 0 || HM_MinTrendBars < 1)
     {
      PrintFormat("BandReversalScanner: Bollinger period >= 2 and deviation > 0, wide bands 0 or more times their "
                  "average over 1 to %d candles, close fib level 0 to 100, indecision candles 0 to 2, PB_ClearBars >= 0, "
                  "HM_MinTrendBars >= 1, and BUY / SELL kept for 1 to %d candles.", MAX_WIDE_BARS, MAX_SHOW);
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_openMin  = ParseHHMM(InpAsiaOpen);
   g_closeMin = ParseHHMM(InpFrankfurtOpen);
   if(InpAlertWindow && (g_openMin < 0 || g_openMin >= 1440 || g_closeMin < 0 || g_closeMin >= 1440))
     {
      Print("BandReversalScanner: the Asia open and the Frankfurt open must be times like 09:00 and 08:00.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_closeMin -= InpStopBefore;              // no new trades in the last hour before Frankfurt opens
   if(InpAlertWindow && (InpStopBefore < 0 || g_closeMin < 0))
     {
      Print("BandReversalScanner: stop alerts 0 or more minutes before the Frankfurt open, and not before midnight Frankfurt time.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_lateOpenMin  = ParseHHMM(InpLondonClose);
   g_lateCloseMin = ParseHHMM(InpRollover);
   bool late = InpAlertWindow && InpLateWindow;
   if(late && (g_lateOpenMin < 0 || g_lateOpenMin >= 1440 || g_lateCloseMin < 0 || g_lateCloseMin >= 1440))
     {
      Print("BandReversalScanner: the London close and the New York rollover must be times like 16:00 and 17:00.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_lateCloseMin -= InpLateStopBefore;      // no new trades in the last hour before the rollover
   if(late && (InpLateStopBefore < 0 || g_lateCloseMin < 0))
     {
      Print("BandReversalScanner: stop late alerts 0 or more minutes before the rollover, and not before midnight New York time.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpAlertWithin < 0)
     {
      Print("BandReversalScanner: alert within N seconds of the close must be 0 or more.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpStochK < 1 || InpStochSlowing < 1 || InpStochBars < 1
      || InpStochLow < 0.0 || InpStochHigh > 100.0 || InpStochLow >= InpStochHigh
      || InpStochMid < 0.0 || InpStochMid > 100.0)
     {
      Print("BandReversalScanner: stochastic %K, slowing and candles >= 1, 0 <= low level < high level <= 100, middle level 0 to 100.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   // templates save chart objects: drop a stale panel copy
   ObjectsDeleteAll(0, PREFIX);
   IndicatorSetString(INDICATOR_SHORTNAME, "BandReversalScanner");

   LoadBrokerSymbols();
   ParseSymbols();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);
   InitLists();

   ArrayResize(g_cells, g_nRows * g_nTf);
   for(int p = 0; p < g_nRows; p++)
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         ClearCell(g_cells[k]);
         g_cells[k].state    = g_rows[p].ok ? CELL_LOADING : CELL_NA;
         g_cells[k].seenTime = 0;
         g_cells[k].seenAt   = 0;
        }

   // mouse events for wheel scrolling; chart scrolling is paused while over the panel
   g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
   g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
   g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);

   // keep the scroll position across re-initialisation
   string gv = ScrollGv();
   if(GlobalVariableCheck(gv))
      g_scroll = (int)GlobalVariableGet(gv);

   g_started  = TimeGMT();
   g_lastBeat = 0;           // first heartbeat with the first timer
   UpdateLists();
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
   if(g_listsInit)
     {
      BrsCsm::CS_Release();
      for(int p = 0; p < ArraySize(g_fmmM); p++)
         BrsFmm::IMC_Release(g_fmmM[p]);
     }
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
   // a 1-second timer: scan every second in the first seconds of each
   // minute, when candles close, otherwise every InpRescanSeconds (at
   // most 5 s while history for some pairs is still downloading)
   LinkTick();
   int  normal  = MathMax(InpRescanSeconds, 2);
   bool loading = (g_pending > 0 && g_retries < MAX_RETRIES);
   bool due     = (g_lastScan == 0 || TimeLocal() - g_lastScan >= (loading ? MathMin(5, normal) : normal));
   if(!due && !CloseSeconds())
      return;
   Scan();
   DrawPanel();
   if(!due)
      return;                                // only the regular scans count as retries
   if(g_pending > 0 && g_retries < MAX_RETRIES)
      g_retries++;
   else if(g_pending == 0)
      g_retries = 0;
  }

//+------------------------------------------------------------------+
// the first CLOSE_SECONDS of a minute, server time, when candles close
bool CloseSeconds()
  {
   MqlDateTime t;
   TimeToStruct(TimeTradeServer(), t);
   return(t.sec < CLOSE_SECONDS);
  }

//+------------------------------------------------------------------+
//| Row objects are named BRS_r<slot>_<part>: n = pair, c / f = the  |
//| CSM / FMM marks, t<k> = timeframe k.                              |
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

   if(id == CHARTEVENT_CHART_CHANGE)
     {
      DrawPanel();                // keep it fitted to the chart's height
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
      int page = MathMax(1, g_visible - 1);
      ScrollBy((int)dparam < g_thumbY ? -page : page);
      return;
     }

   string head = PREFIX + "r";
   if(StringFind(sparam, head) != 0)
      return;
   int us = StringFind(sparam, "_", StringLen(head));
   if(us <= StringLen(head))
      return;
   int slot = (int)StringToInteger(StringSubstr(sparam, StringLen(head), us - StringLen(head)));
   if(slot < 0 || slot >= ArraySize(g_slotRow))
      return;
   int p = g_slotRow[slot];
   if(p < 0 || p >= g_nRows || !g_rows[p].ok)
      return;

   // a timeframe cell opens that timeframe, the rest of the row the first one
   string part = StringSubstr(sparam, us + 1);
   int t = 0;
   if(StringSubstr(part, 0, 1) == "t")
      t = (int)StringToInteger(StringSubstr(part, 1));
   if(t < 0 || t >= g_nTf)
      t = 0;
   OpenChart(g_rows[p].sym, g_tfs[t], InpTemplate);
  }

//+------------------------------------------------------------------+
// "Click to open with regular currency pair ltf fx (clean)."
string ClickText()
  {
   string name = Trim(InpTemplate);
   if(name == "")
      return("Click to open (no template).");
   return("Click to open with " + name + ".");
  }

//+------------------------------------------------------------------+
// open the symbol/TF in its own chart window with template tplName;
// reuse one if it's already open
void OpenChart(const string sym, const ENUM_TIMEFRAMES tf, const string tplName)
  {
   for(long id = ChartFirst(); id >= 0; id = ChartNext(id))
     {
      if(id != ChartID() && ChartSymbol(id) == sym && ChartPeriod(id) == tf)
        {
         ChartSetInteger(id, CHART_BRING_TO_TOP, true);
         return;
        }
     }

   long chart = ChartOpen(sym, tf);
   if(chart == 0)
     {
      PrintFormat("BandReversalScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
      return;
     }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = TemplatePath(tplName);
   if(tpl != "" && !ChartApplyTemplate(chart, tpl))
      PrintFormat("BandReversalScanner: could not apply template %s to %s %s (error %d)", tpl, sym, TfName(tf), GetLastError());
  }

//+------------------------------------------------------------------+
// a template name as a path relative to the terminal's MQL5 folder
// (where MT5 keeps Profiles\Templates); "" when the name is empty
string TemplatePath(const string tplName)
  {
   string name = Trim(tplName);
   if(name == "")
      return("");
   int n = StringLen(name);
   if(n > 4 && StringCompare(StringSubstr(name, n - 4), ".tpl", false) == 0)
      name = StringSubstr(name, 0, n - 4);
   return("\\Profiles\\Templates\\" + name + ".tpl");
  }

//+------------------------------------------------------------------+
//| Pairs (FxMomentumMatrix's name lookup, through SmaEngulfScanner)  |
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
//| Broker symbol = base + some suffix (".a", "-ECN", "m" ...; the    |
//| SuffixOk rule), any case. Spot before futures, then the shortest  |
//| suffix.                                                           |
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
//| The broker's name for one pair: the forced name, else the name    |
//| with the suffix input, bare, then with any suffix the broker      |
//| uses. Only the name found is selected in Market Watch.            |
//+------------------------------------------------------------------+
bool ResolveRow(PairRow &r)
  {
   string sfx = Trim(InpSymbolSuffix);
   string sym = "";
   if(r.forced != "")
     {
      r.tried = r.forced;
      TrySymbol(r.forced, sym);
     }
   else
     {
      r.tried = r.name + ((sfx != "") ? ", " + r.name + sfx : "") + " and " + r.name + " with a broker suffix";
      if(sfx == "" || !TrySymbol(r.name + sfx, sym))
         if(!TrySymbol(r.name, sym))
            ScanSymbol(r.name, sym);
     }
   if(sym == "")
      return(false);
   if(!SymbolSelect(sym, true))
     {
      PrintFormat("BandReversalScanner: %s found as %s but it can't be added to Market Watch (error %d)",
                  r.name, sym, GetLastError());
      return(false);
     }
   r.sym    = sym;
   r.digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(sym, SYMBOL_POINT);
   r.pip    = (r.digits == 3 || r.digits == 5) ? point * 10.0 : point;
   return(true);
  }

//+------------------------------------------------------------------+
void InitRow(PairRow &r)
  {
   r.name = ""; r.forced = ""; r.sym = ""; r.tried = "";
   r.ok = false;
   r.digits = 5;
   r.pip = 0.0;
   r.csm = 0;
   r.fmm = 0;
  }

//+------------------------------------------------------------------+
//| InpSymbols -> rows, in alphabetical order (InpSortPairs).         |
//+------------------------------------------------------------------+
void ParseSymbols()
  {
   string names[], forced[];
   int n = 0;
   string parts[];
   int np = StringSplit(InpSymbols, ',', parts);
   for(int k = 0; k < np; k++)
     {
      string t = Trim(parts[k]);
      if(t == "")
         continue;
      string nm = t, fz = "";
      int eq = StringFind(t, "=");
      if(eq >= 0)
        {
         nm = Trim(StringSubstr(t, 0, eq));
         fz = Trim(StringSubstr(t, eq + 1));
        }
      bool dup = false;
      for(int j = 0; j < n && !dup; j++)
         dup = (names[j] == Upper(nm));
      if(nm == "" || dup)
         continue;                               // empty or listed twice
      ArrayResize(names, n + 1);
      ArrayResize(forced, n + 1);
      names[n]  = Upper(nm);
      forced[n] = fz;
      n++;
     }
   if(n > MAX_PAIRS)
     {
      PrintFormat("BandReversalScanner: %d pairs listed, only the first %d are used", n, MAX_PAIRS);
      n = MAX_PAIRS;
     }

   if(InpSortPairs)
      for(int i = 1; i < n; i++)
        {
         string nm = names[i], fz = forced[i];
         int    j  = i - 1;
         for(; j >= 0 && StringCompare(names[j], nm) > 0; j--)
           {
            names[j + 1]  = names[j];
            forced[j + 1] = forced[j];
           }
         names[j + 1]  = nm;
         forced[j + 1] = fz;
        }

   g_nRows = n;
   ArrayResize(g_rows, n);
   for(int i = 0; i < n; i++)
     {
      InitRow(g_rows[i]);
      g_rows[i].name   = names[i];
      g_rows[i].forced = forced[i];
      g_rows[i].ok     = ResolveRow(g_rows[i]);
      if(!g_rows[i].ok)
         PrintFormat("BandReversalScanner: %s not found at this broker (tried %s)", g_rows[i].name, g_rows[i].tried);
     }
  }

//+------------------------------------------------------------------+
//| The built-in lists, set up as the indicators do (SmaEngulfScanner |
//| 1.36's InitLists without its check against the indicators): CSM's |
//| 28 pairs and ATR handles (CS_Init), and for FMM each row's ATR on |
//| H1 and H2 (IMC_Setup, then IMC_CreateHandles' calls without the   |
//| ADX / EMA its move state uses).                                   |
//+------------------------------------------------------------------+
void InitLists()
  {
   BrsCsm::CS_Init(true, false);
   BrsFmm::IMC_Setup();
   g_fmmInit = TimeLocal();
   ArrayResize(g_fmmM, g_nRows);
   ArrayResize(g_fmmPair, g_nRows);
   ArrayResize(g_csmIdx, g_nRows);
   for(int p = 0; p < g_nRows; p++)
     {
      BrsFmm::IMC_Reset(g_fmmM[p]);
      g_csmIdx[p] = -1;
      for(int i = 0; i < PAIR_COUNT; i++)
         if(BrsCsm::g_pairs[i] == g_rows[p].name)
            g_csmIdx[p] = i;
      g_fmmPair[p] = (g_rows[p].ok && g_csmIdx[p] >= 0);
      if(!g_fmmPair[p])
         continue;
      string sym = g_rows[p].sym;
      double tmp[];
      CopyClose(sym, BrsFmm::g_tfPrim, 0, BrsFmm::g_roc + 2, tmp);
      if(BrsFmm::g_useMTF)
         CopyClose(sym, BrsFmm::g_tfConf, 0, BrsFmm::g_roc + 2, tmp);
      g_fmmM[p].hAtrP = iATR(sym, BrsFmm::g_tfPrim, BrsFmm::g_atrN);
      if(BrsFmm::g_useMTF)
         g_fmmM[p].hAtrC = iATR(sym, BrsFmm::g_tfConf, BrsFmm::g_atrN);
     }
   g_listsInit = true;
  }

//+------------------------------------------------------------------+
//| The lists, rebuilt at the start of every scan (SmaEngulfScanner   |
//| 1.36's UpdateLists):                                              |
//| - CSM: CalculateStrength, then the list once it has stopped       |
//|   loading.                                                        |
//| - FMM: each pair's momentum, and FxMomentumMatrix.mqh's loading   |
//|   rule: every pair found has momentum on H1 and H2, or 60 s have  |
//|   passed.                                                         |
//| A built list gets this scan's time as its heartbeat, so           |
//| ListsUpdatedSince waits for the first build after a candle was    |
//| seen closed.                                                      |
//+------------------------------------------------------------------+
void UpdateLists()
  {
   datetime now = TimeLocal();

   BrsCsm::CalculateStrength();
   g_csmLive = !BrsCsm::g_csLoading;
   if(g_csmLive)
     {
      BrsCsm::BuildList();
      g_csmBeat = now;
     }

   int found = 0, ready = 0;
   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_fmmPair[p])
         continue;
      found++;
      BrsFmm::IMC_CalcMomentum(g_fmmM[p], g_rows[p].sym);
      if(g_fmmM[p].primOk && (!BrsFmm::g_useMTF || g_fmmM[p].confOk))
         ready++;
     }
   bool complete = (ready >= found);
   bool timedOut = (now - g_fmmInit >= FMM_LOAD_TIMEOUT);
   g_fmmLive = !(found > 0 && (ready == 0 || (!complete && !timedOut)));
   if(g_fmmLive)
      g_fmmBeat = now;

   for(int p = 0; p < g_nRows; p++)
     {
      g_rows[p].csm = (g_csmLive && g_csmIdx[p] >= 0) ? BrsCsm::g_list[g_csmIdx[p]] : 0;
      g_rows[p].fmm = g_fmmLive ? BrsFmm::ListOf(g_fmmPair[p], g_fmmM[p]) : 0;
     }

   // when each list was first seen not built; a gap in our own scanning (PC
   // asleep, terminal frozen) starts its grace again
   int  maxGap = MathMax(LIST_GRACE, 3 * MathMax(2, InpRescanSeconds));
   bool gap    = (g_lastRead > 0 && now - g_lastRead > maxGap);
   g_csmLost = g_csmLive ? 0 : ((g_csmLost > 0 && !gap) ? g_csmLost : now);
   g_fmmLost = g_fmmLive ? 0 : ((g_fmmLost > 0 && !gap) ? g_fmmLost : now);
   g_lastRead = now;
  }

//+------------------------------------------------------------------+
// LIST_LIVE / LIST_WAIT / LIST_OFF: a list that isn't built gets
// LIST_GRACE to come back before it counts as off
int ListState(const bool live, const datetime lost)
  {
   if(live)
      return(LIST_LIVE);
   return(TimeLocal() - lost < LIST_GRACE ? LIST_WAIT : LIST_OFF);
  }

//+------------------------------------------------------------------+
int CsmState()
  {
   return(ListState(g_csmLive, g_csmLost));
  }

//+------------------------------------------------------------------+
int FmmState()
  {
   return(ListState(g_fmmLive, g_fmmLost));
  }

//+------------------------------------------------------------------+
// the lists line's word for a built-in list
string StateText(const int st)
  {
   return(st == LIST_LIVE ? "ready" : (st == LIST_WAIT ? "loading" : "off"));
  }

//+------------------------------------------------------------------+
bool UsesLists()
  {
   return(InpListRule != LST_ALL);
  }

//+------------------------------------------------------------------+
// both lists were rebuilt after t: a signal waits for the first build
// after its candle was seen closed, so a list that changes as the
// candle closes (a new H1 bar on the hour) is the new one
bool ListsUpdatedSince(const datetime t)
  {
   if(!UsesLists())
      return(true);
   if(g_csmLive && g_csmBeat <= t)
      return(false);
   if(g_fmmLive && g_fmmBeat <= t)
      return(false);
   return(true);
  }

//+------------------------------------------------------------------+
//| A BUY (dir +1) / SELL (dir -1) on this pair may alert, by         |
//| InpListRule. Every rule but "All pairs" needs both lists built:   |
//| until then nothing is allowed (the alert waits while the candle   |
//| is fresh).                                                        |
//|  - On neither list: CSM and FMM both have the pair at 0.          |
//|  - Not on both lists: at least one has it at 0.                   |
//|  - Not on both lists the other way: not both against dir (a SELL  |
//|    is out when both have the pair as a buy / uptrend).            |
//+------------------------------------------------------------------+
bool Allowed(const int p, const int dir)
  {
   if(!UsesLists())
      return(true);
   if(!g_csmLive || !g_fmmLive)
      return(false);
   int c = g_rows[p].csm, f = g_rows[p].fmm;
   switch(InpListRule)
     {
      case LST_NEITHER:  return(c == 0 && f == 0);
      case LST_NOT_BOTH: return(c == 0 || f == 0);
      default:           return(!(c == -dir && f == -dir));
     }
  }

//+------------------------------------------------------------------+
// no list to go by: one the rule needs has been off for a minute
bool ListsPaused()
  {
   if(!UsesLists())
      return(false);
   return(CsmState() == LIST_OFF || FmmState() == LIST_OFF);
  }

//+------------------------------------------------------------------+
string ModeText()
  {
   switch(InpListRule)
     {
      case LST_NEITHER:  return("pairs on neither list");
      case LST_NOT_BOTH: return("pairs not on both lists");
      case LST_NOT_AGAINST: return("pairs not on both lists the other way");
     }
   return("all pairs");
  }

//+------------------------------------------------------------------+
// the lists not built yet, e.g. "FMM list"
string MissingText()
  {
   bool c = UsesLists() && !g_csmLive;
   bool f = UsesLists() && !g_fmmLive;
   if(c && f)
      return("CSM and FMM lists");
   return(c ? "CSM list" : (f ? "FMM list" : ""));
  }

//+------------------------------------------------------------------+
// what the lists say about the pair: "on neither list", "CSM buy",
// "CSM sell, FMM down"; "lists not ready" while one isn't built
string ListsNote(const int p)
  {
   if(!g_csmLive || !g_fmmLive)
      return("lists not ready");
   string s = "";
   if(g_rows[p].csm != 0)
      s = (g_rows[p].csm > 0) ? "CSM buy" : "CSM sell";
   if(g_rows[p].fmm != 0)
      s += (s == "" ? "" : ", ") + (g_rows[p].fmm > 0 ? "FMM up" : "FMM down");
   return(s == "" ? "on neither list" : s);
  }

//+------------------------------------------------------------------+
// the same for the phone: ", no lists", ", CSM buy"; "" while not ready
string ListsShort(const int p)
  {
   if(!g_csmLive || !g_fmmLive)
      return("");
   if(g_rows[p].csm == 0 && g_rows[p].fmm == 0)
      return(", no lists");
   return(", " + ListsNote(p));
  }

//+------------------------------------------------------------------+
//| Alert windows, worked out in GMT from this PC's clock, so the     |
//| broker's own DST change doesn't move them. IndexSessions'         |
//| ZoneOffsetSec follows each city's daylight saving. The windows of |
//| GMT date `day`, each a day longer if its end comes first:         |
//| w 0, Asian: InpAsiaOpen (09:00) Tokyo time, the Tokyo open, to    |
//|   InpStopBefore (60) minutes before InpFrankfurtOpen (08:00)      |
//|   Frankfurt time: 00:00 to 06:00 GMT in winter, 00:00 to 05:00    |
//|   GMT while Europe is on summer time.                             |
//| w 1, late (1.06, InpLateWindow): InpLondonClose (16:00) London    |
//|   time to InpLateStopBefore (60) minutes before InpRollover       |
//|   (17:00) New York time: 16:00 to 21:00 GMT in winter, 15:00 to   |
//|   20:00 GMT in summer, 16:00 to 20:00 GMT in the weeks of March   |
//|   and October / November when only New York is on summer time.    |
//| Monday to Friday only.                                            |
//+------------------------------------------------------------------+
void WindowOn(const datetime day, const int w, datetime &o, datetime &c)
  {
   if(w == 0)
     {
      o = (datetime)((long)day + g_openMin * 60 - ZoneOffsetSec(Z_TKY, day));
      c = (datetime)((long)day + g_closeMin * 60 - ZoneOffsetSec(Z_EU, day));
     }
   else
     {
      o = (datetime)((long)day + g_lateOpenMin * 60 - ZoneOffsetSec(Z_LON, day));
      c = (datetime)((long)day + g_lateCloseMin * 60 - ZoneOffsetSec(Z_NY, day));
     }
   if(c <= o)
      c += 86400;
  }

//+------------------------------------------------------------------+
// date `day` has a window: Monday to Friday, Tuesday to Friday with InpMondays off
bool WindowDay(const datetime day)
  {
   MqlDateTime dt;
   TimeToStruct(day, dt);
   return(dt.day_of_week >= (InpMondays ? 1 : 2) && dt.day_of_week <= 5);
  }

//+------------------------------------------------------------------+
// Mondays are off and it is Monday in Tokyo now: also with InpAlertWindow off
bool MondayOff()
  {
   if(InpMondays)
      return(false);
   datetime    now = TimeGMT();
   MqlDateTime dt;
   TimeToStruct((datetime)((long)now + ZoneOffsetSec(Z_TKY, DayStart(now))), dt);
   return(dt.day_of_week == 1);
  }

//+------------------------------------------------------------------+
// the window open at `now` (o <= now < c), or else the next one; false
// if none in the next week. Of the windows not yet over at `now`, the
// one opening first: an open one if there is one.
bool NextWindow(const datetime now, datetime &o, datetime &c)
  {
   bool found = false;
   int  nWin  = InpLateWindow ? 2 : 1;
   for(int k = -1; k <= 8; k++)
     {
      datetime day = DayStart(now) + k * 86400;
      if(!WindowDay(day))
         continue;
      for(int w = 0; w < nWin; w++)
        {
         datetime wo, wc;
         WindowOn(day, w, wo, wc);
         if(wc > now && (!found || wo < o))
           {
            o     = wo;
            c     = wc;
            found = true;
           }
        }
     }
   return(found);
  }

//+------------------------------------------------------------------+
// alerts may go out now (with InpAlertWindow off: always, except on a
// Monday that is off)
bool InAlertWindow()
  {
   if(!InpAlertWindow)
      return(!MondayOff());
   datetime now = TimeGMT(), o, c;
   if(!NextWindow(now, o, c))
      return(false);
   return(now >= o);
  }

//+------------------------------------------------------------------+
// a candle closing at `closeGmt` may alert (1.05): its close is in a
// window, both ends included, so the candles closing at 09:00 Tokyo
// and at 07:00 Frankfurt both alert (and at 16:00 London and 16:00
// New York, the late window's ends). Judged by the close, not by the
// clock a few seconds later, when the window may just have shut. With
// InpAlertWindow off: always, except on a Monday that is off.
bool CloseInWindow(const datetime closeGmt)
  {
   if(!InpAlertWindow)
      return(!MondayOff());
   datetime o, c;
   if(!NextWindow(closeGmt - 1, o, c))                 // the first window ending at or after the close
      return(false);
   return(closeGmt >= o);
  }

//+------------------------------------------------------------------+
// a trade-server time in GMT (the server's offset in whole quarter hours)
datetime ServerToGmt(const datetime srv)
  {
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);
   return((datetime)((long)srv - off));
  }

//+------------------------------------------------------------------+
// a GMT time on this PC's clock
datetime PcTime(const datetime gmt)
  {
   long off = (long)TimeLocal() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);          // whole quarter hours
   return((datetime)((long)gmt + off));
  }

//+------------------------------------------------------------------+
// the current or next window on this PC's clock, e.g. "now Tue 04:00-10:00",
// and with the late window the one after it, ", then Tue 20:00-01:00"
string WindowText()
  {
   datetime now = TimeGMT(), o, c, o2, c2;
   if(!NextWindow(now, o, c))
      return("none in the next week");
   string s = (now >= o ? "now " : "next ") + CandleTime(PcTime(o)) + "-" + TimeToString(PcTime(c), TIME_MINUTES);
   if(InpLateWindow && NextWindow(c, o2, c2))
      s += ", then " + CandleTime(PcTime(o2)) + "-" + TimeToString(PcTime(c2), TIME_MINUTES);
   return(s);
  }

//+------------------------------------------------------------------+
// "quiet till 04:00" (PC clock), with the day when it is more than a
// day off: after Friday's window "quiet till Mon 04:00" ("Tue" with
// InpMondays off, and all through a Monday that is off)
string QuietTill(const datetime now, const datetime o)
  {
   return("quiet till " + (o - now > 86400 || MondayOff() ? CandleTime(PcTime(o)) : TimeToString(PcTime(o), TIME_MINUTES)));
  }

//+------------------------------------------------------------------+
// the info line's window state, PC clock: "alerts till 10:00" inside,
// "quiet till 04:00" outside
string WindowState()
  {
   datetime now = TimeGMT(), o, c;
   if(!NextWindow(now, o, c))
      return("quiet");
   if(now < o)
      return(QuietTill(now, o));
   return("alerts till " + TimeToString(PcTime(c), TIME_MINUTES));
  }

//+------------------------------------------------------------------+
// one popup (and push) when the lists the rule needs are off, one when
// they're back; silent on a Monday that is off
void CheckPause()
  {
   if(!UsesLists() || (!InpAlerts && !InpPush) || MondayOff())
      return;
   bool paused = ListsPaused();
   if(paused && !g_pauseShown)
     {
      g_pauseShown = true;
      if(InpAlerts)
         Alert(POP_TAG, "alerts paused, no ", MissingText(),
               " yet (its H1 / H4 / H2 bars haven't loaded after a minute)");
      if(InpPush && InAlertWindow())
         QueuePush("alerts paused, no " + MissingText() + " yet");
     }
   else if(!paused && g_pauseShown)
     {
      g_pauseShown = false;
      if(InpAlerts)
         Alert(POP_TAG, "alerts resumed (", ModeText(), ")");
      if(InpPush && InAlertWindow())
         QueuePush("alerts resumed (" + ModeText() + ")");
     }
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void Scan()
  {
   ArrayResize(g_newMsgs, 0);
   g_pending = 0;
   UpdateLists();

   int      need = BarsNeeded();
   MqlRates r[];
   ArraySetAsSeries(r, false);

   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].ok)
         continue;

      for(int t = 0; t < g_nTf; t++)
        {
         // shift 0 (forming) back to the oldest bar the width average needs; r[need-1] is the forming candle
         if(CopyRates(g_rows[p].sym, g_tfs[t], 0, need, r) != need)
           {
            g_pending++;     // history not ready yet, retried on the next timer
            continue;
           }

         int k = p * g_nTf + t;
         EvalCell(g_rows[p], r, need, g_cells[k]);
         if(g_cells[k].state == CELL_SIGNAL && g_cells[k].sigAge == 0)
           {
            if(g_cells[k].seenTime != g_cells[k].sigTime)
              {
               g_cells[k].seenTime = g_cells[k].sigTime;
               g_cells[k].seenAt   = TimeLocal();
              }
            // once the lists were rebuilt after the close: alert it if they
            // allow it, and log the alert
            if(ListsUpdatedSince(g_cells[k].seenAt) && Notifies(p, g_cells[k])
               && CheckNew(p, t) == "alert" && InpLogSignals)
               LogAlert(p, t);
           }
        }
     }

   g_lastScan = TimeLocal();
   // stay in silent start-up mode until late-loading history has arrived
   if(g_pending == 0 || g_retries >= MAX_RETRIES)
      g_firstScan = false;

   CheckPause();
   SendAlerts();
   SendPushes();
   if(InpPrintToLog)
      PrintSignals();
  }

//+------------------------------------------------------------------+
//| Bars per pair / timeframe. The oldest signal candle checked       |
//| (shift InpShowBars) looks back InpMaxMiddle + 1 candles for the   |
//| close outside the band, whose width average needs InpWideBars     |
//| widths before it, each over InpMAPeriod closes (128 with the      |
//| defaults). The stochastic, the indecision candles and the         |
//| trendline break need less.                                        |
//+------------------------------------------------------------------+
int BarsNeeded()
  {
   int pat  = InpMaxMiddle + 2;
   int band = InpShowBars + InpMaxMiddle + 1 + InpWideBars + InpMAPeriod;
   int sto  = InpShowBars + MathMax(InpStochBars, pat) + InpStochK + InpStochSlowing - 2;
   int atr  = InpShowBars + pat + TL_ATR;
   int ind  = InpShowBars + InpMaxMiddle + MathMax(PB_ClearBars, HM_MinTrendBars) + 2;
   int tl   = InpShowBars + InpMaxMiddle + InpTlMaxBars + 3;   // the line's start and the 2 candles before it
   return(MathMax(MathMax(MathMax(band, sto), MathMax(atr, ind)), tl));
  }

//+------------------------------------------------------------------+
// a cell's setup fields back to "nothing" (seenTime / seenAt stay)
void ClearCell(Cell &c)
  {
   c.state     = CELL_NONE;
   c.sto       = 0.0;
   c.upper     = 0.0;
   c.lower     = 0.0;
   c.wideNow   = 0.0;
   c.bandDir   = 0;
   c.bandAt    = 0;
   c.bandLevel = 0.0;
   c.bandX     = 0.0;
   c.sigDir    = 0;
   c.sigAge    = 0;
   c.sigTime   = 0;
   c.sigKind   = 0;
   c.sigSto    = 0.0;
   c.sigStoBar = 0.0;
   c.sigClose  = 0.0;
   c.sigMid    = 0;
   c.sigPx     = 0.0;
   c.sigHi     = 0.0;
   c.sigLo     = 0.0;
   c.tlState   = TL_NONE;
   c.tlBars    = 0;
   c.tlPast    = 0.0;
   c.tlSize    = 0.0;
   c.tlAnchor  = 0.0;
   c.tlAnchorAt = 0;
   c.tlLine    = 0.0;
  }

//+------------------------------------------------------------------+
//| One pair / timeframe. r[] is non-series: r[n-1] is the forming    |
//| candle (shift 0), r[n-2] the last closed one (shift 1).           |
//+------------------------------------------------------------------+
void EvalCell(const PairRow &pr, const MqlRates &r[], const int n, Cell &c)
  {
   // the Bollinger Bands, as MT5's: middle = the SMA of the last
   // InpMAPeriod closes, upper / lower = middle +/- dev, dev = InpBandDev
   // standard deviations of those closes; width = upper - lower.
   // 0 where there aren't enough bars yet
   double sma[], dev[], width[];
   ArrayResize(sma, n);
   ArrayResize(dev, n);
   ArrayResize(width, n);
   for(int i = 0; i < n; i++)
     {
      sma[i]   = 0.0;
      dev[i]   = 0.0;
      width[i] = 0.0;
      if(i < InpMAPeriod - 1)
         continue;
      double sum = 0.0;
      for(int j = i - InpMAPeriod + 1; j <= i; j++)
         sum += r[j].close;
      sma[i] = sum / InpMAPeriod;
      double sq = 0.0;
      for(int j = i - InpMAPeriod + 1; j <= i; j++)
         sq += (r[j].close - sma[i]) * (r[j].close - sma[i]);
      dev[i]   = InpBandDev * MathSqrt(sq / InpMAPeriod);
      width[i] = 2.0 * dev[i];
     }

   // StochDivergence's Sto Main (its blue line): MT5's Stochastic on
   // Low/High, %K over InpStochK bars smoothed over InpStochSlowing bars;
   // 50 where there aren't enough bars yet (SmaEngulfScanner's code)
   double hh[], ll[], sto[];
   ArrayResize(hh, n);
   ArrayResize(ll, n);
   ArrayResize(sto, n);
   for(int i = 0; i < n; i++)
     {
      hh[i]  = 0.0;
      ll[i]  = 0.0;
      sto[i] = 50.0;
      if(i < InpStochK - 1)
         continue;
      double hi = -DBL_MAX, lo = DBL_MAX;
      for(int k = i - InpStochK + 1; k <= i; k++)
        {
         hi = MathMax(hi, r[k].high);
         lo = MathMin(lo, r[k].low);
        }
      hh[i] = hi;
      ll[i] = lo;
      if(i < InpStochK + InpStochSlowing - 2)
         continue;
      double sumLow = 0.0, sumHigh = 0.0;
      for(int k = i - InpStochSlowing + 1; k <= i; k++)
        {
         sumLow  += r[k].close - ll[k];
         sumHigh += hh[k] - ll[k];
        }
      sto[i] = (sumHigh == 0.0) ? 100.0 : 100.0 * sumLow / sumHigh;
     }

   // ATR(TL_ATR) for the trendline break: the average true range of the
   // last TL_ATR bars, as MT5's ATR; 0 where there aren't enough bars yet
   double atr[];
   ArrayResize(atr, n);
   for(int i = 0; i < n; i++)
     {
      atr[i] = 0.0;
      if(i < TL_ATR)
         continue;
      double sum = 0.0;
      for(int k = i - TL_ATR + 1; k <= i; k++)
         sum += MathMax(r[k].high, r[k - 1].close) - MathMin(r[k].low, r[k - 1].close);
      atr[i] = sum / TL_ATR;
     }

   int last = n - 2;
   ClearCell(c);
   c.sto     = sto[last];
   c.upper   = sma[last] + dev[last];
   c.lower   = sma[last] - dev[last];
   c.wideNow = WideRatio(width, last);

   // newest signal among the last InpShowBars closed candles
   for(int s = 1; s <= InpShowBars; s++)
     {
      int    i = n - 1 - s;
      int    kind = 0, mid = 0, bj = -1;
      double stoX = 0.0, bx = 0.0;
      int    dir = SignalAt(r, sma, dev, width, sto, i, pr.pip, kind, mid, stoX, bj, bx);
      if(dir != 0)
        {
         c.state     = CELL_SIGNAL;
         c.sigDir    = dir;
         c.sigAge    = s - 1;
         c.sigTime   = r[i].time;
         c.sigKind   = kind;
         c.sigSto    = stoX;
         c.sigStoBar = sto[i];
         c.sigClose  = ClosePct(r[i], dir);
         c.sigMid    = mid;
         c.sigPx     = r[i].close;
         c.sigHi     = r[i].high;
         c.sigLo     = r[i].low;
         c.bandAt    = r[bj].time;
         c.bandLevel = BandLevel(sma, dev, bj, dir);
         c.bandX     = bx;
         // the first candle after the engulfed one to close through a line
         for(int b = i - mid; b <= i; b++)
            if(TlBreakAt(r, atr, b, dir, c))
               break;
         return;
        }
     }

   // band: everything but the engulfing is in place, so an engulfing
   // closing on the forming candle would count. The engulfed candle b is
   // the last closed one, or 1-2 (InpMaxMiddle) further back, the opposite
   // colour, with only pin bars / hanging men since; it or a candle after
   // it closed outside a wide band; the stochastic reached its level
   // (with the forming candle's own line past the middle).
   for(int d = 0; d < 2; d++)
     {
      int dir = (d == 0) ? -1 : 1;
      for(int b = last; b >= last - InpMaxMiddle && b >= 1; b--)
        {
         if(b < last)
           {
            if(!(dir < 0 ? r[b].close > r[b].open : r[b].close < r[b].open))
               continue;                     // must be the opposite colour
            bool ok = true;
            for(int j = b + 1; j <= last && ok; j++)
               ok = IndecisionAt(r, j, pr.pip);
            if(!ok)
               continue;
           }
         double stoNow = 0.0;
         if(!StochReached(sto, n - 1, dir, MathMax(InpStochBars, n - b), stoNow))
            continue;
         for(int j = b; j <= last; j++)
           {
            double x = 0.0;
            if(BandCloseAt(r, sma, dev, width, j, dir, x))
              {
               c.state     = CELL_BAND;
               c.bandDir   = dir;
               c.bandAt    = r[j].time;
               c.bandLevel = BandLevel(sma, dev, j, dir);
               c.bandX     = x;
               return;
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
// the bands' width at bar j over its average across the InpWideBars bars
// before it; 0 when there aren't enough bars
double WideRatio(const double &width[], const int j)
  {
   int from = j - InpWideBars;
   if(from < InpMAPeriod - 1 || width[j] <= 0.0)
      return(0.0);
   double sum = 0.0;
   for(int k = from; k < j; k++)
      sum += width[k];
   return(sum > 0.0 ? width[j] / (sum / InpWideBars) : 0.0);
  }

//+------------------------------------------------------------------+
// bar j closed outside the band a reversal in dir turns from: above the
// upper band for a SELL (dir -1), below the lower band for a BUY, with
// the bands wide there (width at least InpWideX times its average; 0 =
// any width). ratio = that width over its average.
bool BandCloseAt(const MqlRates &r[], const double &sma[], const double &dev[], const double &width[],
                 const int j, const int dir, double &ratio)
  {
   ratio = 0.0;
   if(j < InpMAPeriod - 1 || dev[j] <= 0.0)
      return(false);
   if(dir < 0 ? r[j].close <= sma[j] + dev[j] : r[j].close >= sma[j] - dev[j])
      return(false);
   ratio = WideRatio(width, j);
   return(InpWideX <= 0.0 || ratio >= InpWideX - 1e-9);
  }

//+------------------------------------------------------------------+
// the band a reversal in dir turns from, at bar j: upper for a SELL, lower for a BUY
double BandLevel(const double &sma[], const double &dev[], const int j, const int dir)
  {
   return(dir < 0 ? sma[j] + dev[j] : sma[j] - dev[j]);
  }

//+------------------------------------------------------------------+
//| Bollinger rule (SmaEngulfScanner 1.07's BandInvalid, copied): the |
//| trigger candle touches the middle band and the upper or lower     |
//| band (bands: SMA +/- InpBandDev standard deviations of the last   |
//| InpMAPeriod closes, as MT5's Bollinger). Galib's choice here too  |
//| (11 Nov): the trade aims at the middle band, so an engulfing that |
//| has already reached it has no move left.                          |
//+------------------------------------------------------------------+
bool BandInvalid(const MqlRates &r[], const double &sma[], const int i)
  {
   if(!InpBandRule)
      return(false);
   double sum = 0.0;
   for(int k = i - InpMAPeriod + 1; k <= i; k++)
      sum += (r[k].close - sma[i]) * (r[k].close - sma[i]);
   double dev = InpBandDev * MathSqrt(sum / InpMAPeriod);
   bool   mid = r[i].low <= sma[i] && r[i].high >= sma[i];
   return(mid && (r[i].high >= sma[i] + dev || r[i].low <= sma[i] - dev));
  }

//+------------------------------------------------------------------+
//| SELL (-1) / BUY (+1) at bar i: a trigger in that direction        |
//| (TriggerAt), the engulfed candle or a candle after it closed      |
//| outside a wide band (BandCloseAt: above the upper band for a      |
//| SELL), a close at or beyond InpCloseFib % of its range, not       |
//| touching the middle and an outer band (BandInvalid), and the      |
//| stochastic at or beyond its level on bar i or the candles before  |
//| it, its window stretched to cover the whole pattern (and bar i's  |
//| own line past the middle). kind = the trigger's PAT_* bits, mid = |
//| indecision candles in it, bandJ / bandX = the candle that closed  |
//| outside and the width ratio there.                                |
//+------------------------------------------------------------------+
int SignalAt(const MqlRates &r[], const double &sma[], const double &dev[], const double &width[], const double &sto[],
             const int i, const double pip, int &kind, int &mid, double &stoX, int &bandJ, double &bandX)
  {
   for(int d = 0; d < 2; d++)
     {
      int dir = (d == 0) ? -1 : 1;
      mid   = 0;
      stoX  = 0.0;
      bandJ = -1;
      bandX = 0.0;
      kind  = TriggerAt(r, i, dir, pip, mid);
      if(kind == 0)
         continue;
      for(int j = i - mid - 1; j < i && bandJ < 0; j++)
        {
         double x = 0.0;
         if(j >= 0 && BandCloseAt(r, sma, dev, width, j, dir, x))
           {
            bandJ = j;
            bandX = x;
           }
        }
      if(bandJ < 0)
         continue;
      if(InpCloseFib > 0.0 && ClosePct(r[i], dir) < InpCloseFib - 1e-9)
         continue;
      if(BandInvalid(r, sma, i))
         continue;
      if(!StochReached(sto, i, dir, MathMax(InpStochBars, mid + 2), stoX))
         continue;
      return(dir);
     }
   kind  = 0;
   mid   = 0;
   stoX  = 0.0;
   bandJ = -1;
   bandX = 0.0;
   return(0);
  }

//+------------------------------------------------------------------+
//| Trendline break at bar b (SmaEngulfScanner 1.24, copied), the line|
//| as Galib draws it: it runs against the trade, from the wick tip of|
//| the swing the counter move started at, as steep as it can with    |
//| every close on the far side and InpTlMaxPierce wicks through. For |
//| a SELL: a rising line under the lows, broken by a bearish close   |
//| below it. A BUY is the same sum on negated prices. Fills c's tl*  |
//| fields; false = none.                                             |
//+------------------------------------------------------------------+
bool TlBreakAt(const MqlRates &r[], const double &atr[], const int b, const int dir, Cell &c)
  {
   if(b < 5 || b - InpTlMaxBars - 2 < 0 || atr[b] <= 0.0)
      return(false);
   double cl = -dir * r[b].close;
   double op = -dir * r[b].open;
   if(cl >= op)
      return(false);                         // must close the way the trade goes

   // the oldest swing whose line this candle breaks
   for(int j = b - InpTlMaxBars; j <= b - MathMax(InpTlMinBars, 2); j++)
     {
      double start = TlWick(r[j], dir);
      if(start > TlWick(r[j - 1], dir) || start > TlWick(r[j - 2], dir))
         continue;                           // not beyond the 2 candles before: no swing
      int    cnt = b - j - 1;
      double sl[];
      ArrayResize(sl, cnt);
      double mClose = DBL_MAX, top = -DBL_MAX;
      bool   beaten = false;
      for(int k = j + 1; k < b && !beaten; k++)
        {
         double w = TlWick(r[k], dir);
         if(w <= start)
            beaten = true;                   // a later candle went beyond it
         top       = MathMax(top, dir < 0 ? r[k].high : -r[k].low);
         sl[k - j - 1] = (w - start) / (k - j);
         mClose    = MathMin(mClose, (-dir * r[k].close - start) / (k - j));
        }
      if(beaten || top - start < InpTlMinMoveAtr * atr[b])
         continue;                           // too small a move

      ArraySort(sl);
      double m = MathMin(sl[MathMin(MathMax(InpTlMaxPierce, 0), cnt - 1)], mClose);
      if(m <= 0.0)
         continue;
      double line = start + m * (b - j);
      if(cl >= line)
         continue;                           // this close didn't get through it
      double past = MathMin(100.0, (line - cl) / (op - cl) * 100.0);
      if(past < InpTlMinPastPct)
         continue;                           // only just over the line

      double sum = 0.0;
      for(int k = b - 5; k < b; k++)
         sum += MathAbs(r[k].open - r[k].close);
      c.tlSize     = (sum > 0.0) ? (op - cl) / (sum / 5.0) : 99.0;
      c.tlPast     = past;
      c.tlBars     = b - j;
      c.tlAnchor   = (dir < 0) ? r[j].low : r[j].high;
      c.tlAnchorAt = r[j].time;
      c.tlLine     = -dir * line;
      c.tlState    = (past >= InpTlStrongPct && c.tlSize >= InpTlLargeBody) ? TL_STRONG : TL_WEAK;
      return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
// the wick a line against the trade rests on: a SELL's low, a BUY's high negated
double TlWick(const MqlRates &b, const int dir)
  {
   return(dir < 0 ? b.low : -b.high);
  }

//+------------------------------------------------------------------+
// the mark after BUY / SELL in a cell: + strong break, ~ weak, nothing = no break
string TlMark(const Cell &c)
  {
   return(c.tlState == TL_STRONG ? "+" : (c.tlState == TL_WEAK ? "~" : ""));
  }

//+------------------------------------------------------------------+
// the popup's wording
string TlText(const Cell &c)
  {
   return(c.tlState == TL_STRONG ? "trendline STRONG" : (c.tlState == TL_WEAK ? "trendline weak" : "no trendline break"));
  }

//+------------------------------------------------------------------+
// the phone's wording
string TlShort(const Cell &c)
  {
   return(c.tlState == TL_STRONG ? "TL strong" : (c.tlState == TL_WEAK ? "TL weak" : "no TL"));
  }

//+------------------------------------------------------------------+
// the cell tooltip's sentence: where the line starts, so it can be found on the chart
string TlTip(const Cell &c, const int digits)
  {
   if(c.tlState == TL_NONE)
      return("No trendline break in the pattern.");
   return(StringFormat("Trendline: %s break of the %s line from the %s of %s (%s), %d candles, close %.0f%% past, body %.1fx.",
                       c.tlState == TL_STRONG ? "STRONG" : "weak", c.sigDir < 0 ? "rising" : "falling",
                       c.sigDir < 0 ? "low" : "high", CandleTime(c.tlAnchorAt), DoubleToString(c.tlAnchor, digits),
                       c.tlBars, c.tlPast, c.tlSize));
  }

//+------------------------------------------------------------------+
// a signal goes out only if the lists allow it and, with InpTlOnly, it broke a trendline
bool Notifies(const int p, const Cell &c)
  {
   return(Allowed(p, c.sigDir) && (!InpTlOnly || c.tlState != TL_NONE));
  }

//+------------------------------------------------------------------+
//| The trigger at bar i in direction dir, as PAT_* bits (0 = none),  |
//| SmaEngulfScanner's TriggerAt, copied:                             |
//|  - CandleSetups' engulfing of bar i-1 (or its outside bar, with   |
//|    InpOutsideTrigger), mid = 0;                                   |
//|  - else an engulfing of the opposite-colour candle 1 or 2         |
//|    (InpMaxMiddle) candles further back, when every candle in      |
//|    between is a pin bar or hanging man (IndecisionAt), mid = their|
//|    count (Galib's 3- and 4-candle engulfing).                     |
//+------------------------------------------------------------------+
int TriggerAt(const MqlRates &r[], const int i, const int dir, const double pip, int &mid)
  {
   mid = 0;
   int bull = 0, bear = 0;
   PatternsAt(r, i, pip, bull, bear);
   int kind = (dir > 0) ? bull : bear;
   if(!InpOutsideTrigger)
      kind &= PAT_ENGULF;
   if(kind != 0)
      return(kind);

   for(int m = 1; m <= InpMaxMiddle; m++)
     {
      int b = i - m - 1;                     // the engulfed candle
      if(b < 1)
         break;
      if(!(dir > 0 ? r[b].close < r[b].open : r[b].close > r[b].open))
         continue;                           // must be the opposite colour
      bool ok = true;
      for(int j = i - m; j < i && ok; j++)
         ok = IndecisionAt(r, j, pip);
      if(!ok)
         continue;
      bool eBull = false, eBear = false;
      EngulfOf(r[i], r[b], pip, eBull, eBear);
      if(dir > 0 ? eBull : eBear)
        {
         mid = m;
         return(PAT_ENGULF);
        }
     }
   return(0);
  }

//+------------------------------------------------------------------+
// the stochastic reached InpStochLow or below (BUY, dir +1) / InpStochHigh
// or above (SELL) on bar i or the bars-1 before it, and (InpStochSigSide)
// bar i's own value is below / above InpStochMid; extreme = its lowest /
// highest value there. Always true with the filter off. (SmaEngulfScanner
// 1.33's StochReached, copied.)
bool StochReached(const double &sto[], const int i, const int dir, const int bars, double &extreme)
  {
   extreme = sto[i];
   for(int j = i; j > i - bars; j--)
      extreme = (dir > 0) ? MathMin(extreme, sto[j]) : MathMax(extreme, sto[j]);
   if(!InpStochFilter)
      return(true);
   if(InpStochSigSide && (dir > 0 ? sto[i] >= InpStochMid : sto[i] <= InpStochMid))
      return(false);
   return(dir > 0 ? extreme <= InpStochLow + 1e-9 : extreme >= InpStochHigh - 1e-9);
  }

//+------------------------------------------------------------------+
// where a candle closed in its own range, in %: a fib drawn from its low
// to its high for a BUY (dir +1), from its high to its low for a SELL.
// 100 = closed at the high (BUY) / low (SELL); 0 for a candle with no range
double ClosePct(const MqlRates &b, const int dir)
  {
   double rng = b.high - b.low;
   if(rng <= 0.0)
      return(0.0);
   return(dir > 0 ? (b.close - b.low) / rng * 100.0 : (b.high - b.close) / rng * 100.0);
  }

//+------------------------------------------------------------------+
//| Engulfing and outside bars (ported from CandleSetups 3.10's       |
//| Detect, copied from SmaEngulfScanner)                             |
//+------------------------------------------------------------------+
double BodyPct(const MqlRates &b)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 ? MathAbs(b.close - b.open) / rng * 100.0 : 0.0);
  }

//+------------------------------------------------------------------+
bool InBody(const double bp, const double mn, const double mx)
  {
   return(bp >= mn && bp <= mx);
  }

//+------------------------------------------------------------------+
bool CloseTop(const MqlRates &b, const double pct)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 && (b.high - b.close) <= pct / 100.0 * rng);
  }

//+------------------------------------------------------------------+
bool CloseBot(const MqlRates &b, const double pct)
  {
   double rng = b.high - b.low;
   return(rng > 0.0 && (b.close - b.low) <= pct / 100.0 * rng);
  }

//+------------------------------------------------------------------+
//| Bar i against bar i-1: the bullish / bearish patterns it is, as   |
//| PAT_ENGULF | PAT_OUTSIDE bits (CandleSetups' EB and OB arrows).   |
//+------------------------------------------------------------------+
void PatternsAt(const MqlRates &r[], const int i, const double pip, int &bull, int &bear)
  {
   bull = 0;
   bear = 0;
   if(i < 1)
      return;
   double rng = r[i].high - r[i].low;
   if(rng <= 0.0)
      return;
   double bp   = BodyPct(r[i]);
   bool   up   = r[i].close > r[i].open,                 dn   = r[i].close < r[i].open;

   //--- outside bar
   // equal highs/lows count (the original marks these), but not an identical range
   bool oBull = false, oBear = false;
   if(r[i].high >= r[i - 1].high && r[i].low <= r[i - 1].low
      && (r[i].high > r[i - 1].high || r[i].low < r[i - 1].low))
     {
      bool tuned = InBody(bp, OB_MinBodyPct, OB_MaxBodyPct);
      bool tBull = tuned && CloseTop(r[i], OB_CloseWithinXpct);
      bool tBear = tuned && CloseBot(r[i], OB_CloseWithinXpct);
      oBull = (OutsideRule == OB_RULE_SCANNER) ? up : ((OutsideRule == OB_RULE_TUNED) ? tBull : (up || tBull));
      oBear = (OutsideRule == OB_RULE_SCANNER) ? dn : ((OutsideRule == OB_RULE_TUNED) ? tBear : (dn || tBear));
     }

   //--- engulfing bodies
   bool eBull = false, eBear = false;
   EngulfOf(r[i], r[i - 1], pip, eBull, eBear);
   // CandleSetups never doubles an outside bar up with an engulf arrow
   if(EB_SkipIfOutside)
     {
      eBull = eBull && !oBull;
      eBear = eBear && !oBear;
     }
   if(eBull)
      bull |= PAT_ENGULF;
   if(eBear)
      bear |= PAT_ENGULF;
   if(oBull)
      bull |= PAT_OUTSIDE;
   if(oBear)
      bear |= PAT_OUTSIDE;
  }

//+------------------------------------------------------------------+
//| Candle b engulfs candle q by EngulfRule (CandleSetups' engulfing  |
//| rules, with q in the place of its previous bar): eBull / eBear.   |
//+------------------------------------------------------------------+
void EngulfOf(const MqlRates &b, const MqlRates &q, const double pip, bool &eBull, bool &eBear)
  {
   eBull = false;
   eBear = false;
   if(b.high - b.low <= 0.0)
      return;
   double bp   = BodyPct(b);
   double bTop = MathMax(b.open, b.close), bBot = MathMin(b.open, b.close);
   double pTop = MathMax(q.open, q.close), pBot = MathMin(q.open, q.close);
   bool   up   = b.close > b.open,         dn   = b.close < b.open;
   bool   pUp  = q.close > q.open,         pDn  = q.close < q.open;

   // scanner "Close" rule: opposite-colour previous candle, close beyond its open
   // (the open may gap inside its body)
   bool closeBull = up && pDn && b.close > q.open;
   bool closeBear = dn && pUp && b.close < q.open;

   // scanner "Strict" rule: body engulfs previous body
   bool bodyBull = up && pDn && b.open <= q.close && b.close >= q.open
                   && (b.open < q.close || b.close > q.open);
   bool bodyBear = dn && pUp && b.open >= q.close && b.close <= q.open
                   && (b.open > q.close || b.close < q.open);

   // tuned rule (CandleSetups' "Original"): driven by the EB_ settings
   bool   tunedBull = false, tunedBear = false;
   double tol = EB_TolerancePips * pip;
   double bs  = bTop - bBot, ps = pTop - pBot;
   if(InBody(bp, EB_MinBodyPct, EB_MaxBodyPct) && bs > 0.0 && bTop >= pTop - tol && bBot <= pBot + tol
      && bs >= ps * EB_SizeRatioPct / 100.0)
     {
      tunedBull = up && CloseTop(b, EB_CloseWithinXpct) && (!EB_MustBreak || b.close > q.high)
                  && (!EB_PrevOppColor || pDn);
      tunedBear = dn && CloseBot(b, EB_CloseWithinXpct) && (!EB_MustBreak || b.close < q.low)
                  && (!EB_PrevOppColor || pUp);
     }

   switch(EngulfRule)
     {
      case EB_RULE_CLOSE: eBull = closeBull; eBear = closeBear; break;
      case EB_RULE_BODY:  eBull = bodyBull;  eBear = bodyBear;  break;
      case EB_RULE_TUNED: eBull = tunedBull; eBear = tunedBear; break;
      default:            eBull = closeBull || tunedBull; eBear = closeBear || tunedBear; break;
     }
  }

//+------------------------------------------------------------------+
//| Bar j is a pin bar or a hanging man, either way: CandleSetups'    |
//| PB and HM rules (Detect), with its input names. Galib's           |
//| "indecision / rejection" candles between the engulfed candle and  |
//| the engulfing.                                                    |
//+------------------------------------------------------------------+
bool IndecisionAt(const MqlRates &r[], const int j, const double pip)
  {
   double rng = r[j].high - r[j].low;
   if(rng <= 0.0 || j <= MathMax(PB_ClearBars, HM_MinTrendBars))
      return(false);
   double bTop = MathMax(r[j].open, r[j].close), bBot = MathMin(r[j].open, r[j].close);
   bool   up   = r[j].close > r[j].open,         dn   = r[j].close < r[j].open;

   //--- pin bars: a long OUTER wick that clears the PB_ClearBars before it
   double lo = DBL_MAX, hi = -DBL_MAX;
   for(int k = 1; k <= PB_ClearBars; k++)
     {
      lo = MathMin(lo, r[j - k].low);
      hi = MathMax(hi, r[j - k].high);
     }
   double clear = PB_ClearPips * pip;
   if((bBot - r[j].low) >= PB_MinOuterWickPct / 100.0 * rng && CloseTop(r[j], PB_CloseWithinXpct)
      && r[j].low <= lo - clear && (!PB_CheckColor || !dn))
      return(true);
   if((r[j].high - bTop) >= PB_MinOuterWickPct / 100.0 * rng && CloseBot(r[j], PB_CloseWithinXpct)
      && r[j].high >= hi + clear && (!PB_CheckColor || !up))
      return(true);

   //--- hanging men: a long INNER wick at the end of a run
   int    n   = HM_MinTrendBars;
   double tol = HM_TolerancePips * pip;
   lo = DBL_MAX;
   hi = -DBL_MAX;
   for(int k = 1; k <= n; k++)
     {
      lo = MathMin(lo, r[j - k].low);
      hi = MathMax(hi, r[j - k].high);
     }
   // bottom of a down-run, long upper wick, close near the low
   if((r[j].high - bTop) >= HM_MinInnerWickPct / 100.0 * rng && CloseBot(r[j], HM_CloseWithinXpct)
      && r[j].low <= lo + tol && r[j - 1].close < r[j - n].close)
      return(true);
   // top of an up-run, long lower wick, close near the high
   if((bBot - r[j].low) >= HM_MinInnerWickPct / 100.0 * rng && CloseTop(r[j], HM_CloseWithinXpct)
      && r[j].high >= hi - tol && r[j - 1].close > r[j - n].close)
      return(true);
   return(false);
  }

//+------------------------------------------------------------------+
// "engulfing", "outside bar" or "engulfing + outside bar"
string PatternText(const int kind)
  {
   if(kind == (PAT_ENGULF | PAT_OUTSIDE))
      return("engulfing + outside bar");
   return(kind == PAT_OUTSIDE ? "outside bar" : "engulfing");
  }

//+------------------------------------------------------------------+
// PatternText, plus the indecision candles of a 3- / 4-candle engulfing:
// "engulfing after 2 indecision candles"
string TriggerText(const int kind, const int mid)
  {
   if(mid <= 0)
      return(PatternText(kind));
   return(StringFormat("engulfing after %d indecision candle%s", mid, mid == 1 ? "" : "s"));
  }

//+------------------------------------------------------------------+
// "a close above the upper band (1.8x wide)": the close outside before a
// reversal in dir, and the bands' width there over its average
string BandText(const int dir, const double x)
  {
   string s = (dir < 0) ? "a close above the upper band" : "a close below the lower band";
   return(x > 0.0 ? s + StringFormat(" (%.1fx wide)", x) : s);
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last candle alerted, so reloading or switching charts never       |
//| repeats an alert. Returns what became of a new signal: "alert"    |
//| (then logged, LogAlert), "quiet hours", "late", "start-up" or     |
//| "alerts off"; "" when there is nothing new (old candle, handled   |
//| before).                                                          |
//+------------------------------------------------------------------+
string CheckNew(const int p, const int t)
  {
   int             k  = p * g_nTf + t;
   ENUM_TIMEFRAMES tf = g_tfs[t];
   datetime        bt = g_cells[k].sigTime;
   if(!IsFresh(bt, tf))
      return("");
   if(!InpAlerts && !InpPush)
      return("alerts off");

   string gv     = GV_PREFIX + g_rows[p].sym + "_" + IntegerToString((int)tf);
   bool   exists = GlobalVariableCheck(gv);
   if(exists && (datetime)GlobalVariableGet(gv) >= bt)
      return("");

   GlobalVariableSet(gv, (double)bt);

   // very first run on this terminal: remember silently, don't flood alerts
   if(g_firstScan && !exists)
      return("start-up");

   // closed outside the alert window (both ends count, 1.05): recorded
   // above, so it doesn't fire when the window opens
   if(!CloseInWindow(ServerToGmt(bt + PeriodSeconds(tf))))
      return("quiet hours");

   // too long after the close to be taken at the next candle's open: a pair
   // the lists let through minutes later, or a scanner that just started
   if(InpAlertWithin > 0 && TimeTradeServer() - (bt + PeriodSeconds(tf)) > InpAlertWithin)
      return("late");

   int dir = g_cells[k].sigDir;
   int n   = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   g_newMsgs[n] = StringFormat("%s %s %s | %s after %s%s | %s | %s",
                               TfName(tf), g_rows[p].name, dir > 0 ? "BUY" : "SELL",
                               TriggerText(g_cells[k].sigKind, g_cells[k].sigMid), BandText(dir, g_cells[k].bandX),
                               StochText(g_cells[k]), TlText(g_cells[k]), ListsNote(p));

   // the phone gets a shorter line, so several fit in one push
   if(InpPush)
      QueuePush(StringFormat("%s %s %s (band %.1fx%s, %s%s)", g_rows[p].name, TfName(tf), dir > 0 ? "BUY" : "SELL",
                             g_cells[k].bandX, InpStochFilter ? StringFormat(", sto %.0f", g_cells[k].sigSto) : "",
                             TlShort(g_cells[k]), ListsShort(p)));
   return("alert");
  }

//+------------------------------------------------------------------+
//| Alert log: one CSV line per alert (popup / push sent) in          |
//| Common\Files\LOG_DIR\<trade server>_alerts.csv, the layout of     |
//| SmaEngulfScanner's with band / width_x in place of its sma / ema /|
//| pp. alert_id = PAIR-TF-<candle open, UTC, yyyymmddhhmm> is unique:|
//| an alert goes out once per pair, timeframe and candle (CheckNew). |
//| Times are UTC plus the PC's clock.                                |
//+------------------------------------------------------------------+
void LogAlert(const int p, const int t)
  {
   int      k    = p * g_nTf + t;
   datetime bt   = g_cells[k].sigTime;
   long     off  = (long)TimeTradeServer() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);          // the server's offset from UTC, whole quarter hours
   datetime btUtc = (datetime)((long)bt - off);
   MqlDateTime o;
   TimeToStruct(btUtc, o);
   string id = StringFormat("%s-%s-%04d%02d%02d%02d%02d", g_rows[p].name, TfName(g_tfs[t]), o.year, o.mon, o.day, o.hour, o.min);

   string name = LOG_DIR + "\\" + LogServer() + "_alerts.csv";
   ResetLastError();
   int h = FileOpen(name, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ);
   if(h == INVALID_HANDLE)
     {
      PrintFormat("BandReversalScanner: can't write the alert log %s (error %d)", name, GetLastError());
      return;
     }
   FileSeek(h, 0, SEEK_END);
   if(FileSize(h) == 0)
      FileWriteString(h, "alert_id,alert_utc,alert_pc,candle_open_utc,pair,symbol,tf,side,trigger,close,high,low,"
                         "close_pct,band,width_x,stoch,csm,fmm,list_mode\r\n");
   int      dg   = g_rows[p].digits;
   int      dir  = g_cells[k].sigDir;
   datetime sent = TimeGMT();
   FileWriteString(h, StringFormat("%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%.0f,%s,%.2f,%.1f,%s,%s,%s\r\n",
                                   id, IsoTime(sent), IsoTime(TimeLocal()), IsoTime(btUtc),
                                   g_rows[p].name, g_rows[p].sym, TfName(g_tfs[t]), dir > 0 ? "BUY" : "SELL",
                                   TriggerText(g_cells[k].sigKind, g_cells[k].sigMid),
                                   DoubleToString(g_cells[k].sigPx, dg), DoubleToString(g_cells[k].sigHi, dg),
                                   DoubleToString(g_cells[k].sigLo, dg), g_cells[k].sigClose,
                                   DoubleToString(g_cells[k].bandLevel, dg), g_cells[k].bandX, g_cells[k].sigSto,
                                   LogList(g_csmLive, g_rows[p].csm), LogList(g_fmmLive, g_rows[p].fmm), ModeText()));
   FileClose(h);

   // tell Ledger at once (1.02), so the panel can show whether it got this one
   g_lastAlertId  = id;
   g_lastAlertUtc = sent;
   CountToday();
   g_alertsToday++;
   if(InpLedgerLink)
      WriteStatus();
  }

//+------------------------------------------------------------------+
//| Ledger link (1.02, SmaEngulfScanner 1.21's). The channel is files |
//| in Common\Files\LOG_DIR, as an indicator can't use sockets or     |
//| WebRequest:                                                       |
//|   <server>_scanner.json  here -> Ledger: a heartbeat every        |
//|                          BEAT_SECONDS and after each alert        |
//|   ledger.txt             Ledger -> here: what it has received     |
//| Ledger (1.17+) watches the folder, so an alert reaches it in about|
//| a second.                                                         |
//+------------------------------------------------------------------+
void LinkTick()
  {
   if(!InpLedgerLink || TimeLocal() - g_lastBeat < BEAT_SECONDS)
      return;
   g_lastBeat = TimeLocal();
   WriteStatus();
   int before = g_ledgerState;
   ReadLedger();
   if(g_ledgerState != before)
      DrawPanel();
  }

//+------------------------------------------------------------------+
// g_alertsToday counts from this PC's midnight, as Ledger's count does
void CountToday()
  {
   MqlDateTime d;
   TimeToStruct(TimeLocal(), d);
   int day = d.year * 10000 + d.mon * 100 + d.day;
   if(day != g_alertsDay)
     {
      g_alertsDay   = day;
      g_alertsToday = 0;
     }
  }

//+------------------------------------------------------------------+
// The heartbeat: written to a .tmp file, then moved over the old one,
// so Ledger never reads half of it. Times are UTC in ms (as Ledger's).
// If Ledger has the file open just then, the next beat replaces it.
void WriteStatus()
  {
   CountToday();
   string base = LOG_DIR + "\\" + LogServer() + "_scanner";
   int h = FileOpen(base + ".tmp", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE)
      return;
   long gmtOff = (long)TimeLocal() - (long)TimeGMT();
   FileWriteString(h, StringFormat("{\"v\":1,\"scanner\":\"%s\",\"server\":\"%s\",\"terminal\":\"%s\",\"started\":%I64d,"
                                   "\"sent\":%I64d,\"last_scan\":%I64d,\"alerts_today\":%d,\"last_alert_id\":\"%s\","
                                   "\"last_alert_utc\":%I64d,\"alert_log\":%s}",
                                   BRS_VERSION, LogServer(), TerminalId(), (long)g_started * 1000,
                                   (long)TimeGMT() * 1000, g_lastScan == 0 ? 0 : ((long)g_lastScan - gmtOff) * 1000,
                                   g_alertsToday, g_lastAlertId, (long)g_lastAlertUtc * 1000,
                                   InpLogSignals ? "true" : "false"));
   FileClose(h);
   FileMove(base + ".tmp", FILE_COMMON, base + ".json", FILE_COMMON | FILE_REWRITE);
  }

//+------------------------------------------------------------------+
// this terminal's data folder name (32 hex characters), which Ledger
// matches to the MT5 windows it sees open
string TerminalId()
  {
   string path = TerminalInfoString(TERMINAL_DATA_PATH);
   int    cut  = -1;
   for(int i = StringLen(path) - 1; i >= 0; i--)
      if(StringGetCharacter(path, i) == '\\')
        {
         cut = i;
         break;
        }
   return(StringSubstr(path, cut + 1));
  }

//+------------------------------------------------------------------+
// Ledger's heartbeat: key=value lines (v, ledger, sent, scanner_installed,
// then <server>.last_alert, .last_alert_utc, .received, .alerts_today).
// While Ledger is rewriting it the file can't be opened; the values
// read last time stay until the next beat.
void ReadLedger()
  {
   int h = FileOpen(LOG_DIR + "\\" + LEDGER_FILE, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(h != INVALID_HANDLE)
     {
      string me = LogServer() + ".";
      long   sent = 0, hasUtc = 0;
      string ver = "", has = "", inst = "";
      while(!FileIsEnding(h))
        {
         string line = FileReadString(h);
         StringReplace(line, "\r", "");
         int eq = StringFind(line, "=");
         if(eq <= 0)
            continue;
         string key = StringSubstr(line, 0, eq), val = StringSubstr(line, eq + 1);
         if(key == "sent")
            sent = StringToInteger(val);
         else if(key == "ledger")
            ver = val;
         else if(key == "scanner_installed")
            inst = val;
         else if(key == me + "last_alert")
            has = val;
         else if(key == me + "last_alert_utc")
            hasUtc = StringToInteger(val);
        }
      FileClose(h);
      if(sent > 0)
        {
         g_ledgerSent   = sent;
         g_ledgerVer    = ver;
         g_ledgerHas    = has;
         g_ledgerHasUtc = hasUtc;
         g_installed    = inst;
        }
     }
   g_ledgerState = LedgerState();
  }

//+------------------------------------------------------------------+
int LedgerState()
  {
   long now = (long)TimeGMT() * 1000;
   if(g_ledgerSent == 0 || now - g_ledgerSent > LEDGER_FRESH * 1000)
      return(LEDGER_OFF);
   if(g_installed != "" && VersionNewer(g_installed, BRS_VERSION))
      return(LEDGER_NEWER);
   if(g_lastAlertId != "" && g_ledgerHasUtc < (long)g_lastAlertUtc * 1000 && TimeGMT() - g_lastAlertUtc > LEDGER_LAG)
      return(LEDGER_BEHIND);
   return(LEDGER_OK);
  }

//+------------------------------------------------------------------+
// "1.03" newer than "1.02"? Dotted numbers compared part by part.
bool VersionNewer(const string a, const string b)
  {
   string pa[], pb[];
   int na = StringSplit(a, '.', pa), nb = StringSplit(b, '.', pb);
   for(int i = 0; i < MathMax(na, nb); i++)
     {
      long x = i < na ? StringToInteger(pa[i]) : 0;
      long y = i < nb ? StringToInteger(pb[i]) : 0;
      if(x != y)
         return(x > y);
     }
   return(false);
  }

//+------------------------------------------------------------------+
// the info line's last part, and its tooltip
string LedgerText()
  {
   switch(g_ledgerState)
     {
      case LEDGER_OK:     return("Ledger OK");
      case LEDGER_BEHIND: return("LEDGER BEHIND");
      case LEDGER_NEWER:  return("RESTART MT5");
     }
   return("LEDGER OFF");
  }

string LedgerTip()
  {
   switch(g_ledgerState)
     {
      case LEDGER_OK:
         return(" Ledger " + g_ledgerVer + " is receiving the alerts"
                + (g_ledgerHas != "" ? " (newest it has: " + g_ledgerHas + ")." : "."));
      case LEDGER_BEHIND:
         return(" Ledger hasn't received the last alert (" + g_lastAlertId + ") after " + IntegerToString(LEDGER_LAG)
                + " s. Check Ledger's sidebar; the alert is in the log, so Ledger reads it later.");
      case LEDGER_NEWER:
         return(" BandReversalScanner " + g_installed + " is installed, but this chart still runs " + BRS_VERSION
                + ". Close and reopen MT5 to load it.");
     }
   return(" Ledger isn't running (no word from it for over a minute), it is older than 1.17, or BandReversalScanner is"
          " turned off in Ledger's Settings > Scanner alerts. Alerts still go to the log, and Ledger reads them when it"
          " starts or the scanner is turned on again (alerts from while it was off stay out of Ledger's figures).");
  }

//+------------------------------------------------------------------+
// "2026-10-26 04:00:00"
string IsoTime(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(StringFormat("%04d-%02d-%02d %02d:%02d:%02d", d.year, d.mon, d.day, d.hour, d.min, d.sec));
  }

//+------------------------------------------------------------------+
// the trade server's name as a file name, e.g. "FusionMarkets-Demo"
string LogServer()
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
// a list's value for the log: +1 / -1 / 0, ? when it isn't built
string LogList(const bool live, const int v)
  {
   if(!live)
      return("?");
   return(v > 0 ? "+1" : (v < 0 ? "-1" : "0"));
  }

//+------------------------------------------------------------------+
// the signal candle is still the latest closed candle in real time; older
// signals (market closed, history that loaded late) are shown but never alerted
bool IsFresh(const datetime barTime, const ENUM_TIMEFRAMES tf)
  {
   long age = (long)(TimeTradeServer() - (barTime + PeriodSeconds(tf)));
   return(age < PeriodSeconds(tf));
  }

//+------------------------------------------------------------------+
// ", stoch 86": the stochastic's extreme in the signal's window (filter on)
string StochText(const Cell &c)
  {
   if(!InpStochFilter)
      return("");
   return(StringFormat(", stoch %.0f", c.sigSto));
  }

//+------------------------------------------------------------------+
void SendAlerts()
  {
   int n = ArraySize(g_newMsgs);
   if(n == 0)
      return;

   if(InpAlerts)
      for(int i = 0; i < n; i++)
         Alert(POP_TAG, g_newMsgs[i]);
  }

//+------------------------------------------------------------------+
//| Phone notifications (MT5's SendNotification to the MetaQuotes ID  |
//| set in Tools > Options > Notifications). Messages queue up and go |
//| out as fast as MT5 allows (10 a minute, PUSH_GAP apart), as many  |
//| per push as fit in PUSH_MAX characters.                           |
//+------------------------------------------------------------------+
void QueuePush(const string msg)
  {
   int n = ArraySize(g_pushQueue);
   ArrayResize(g_pushQueue, n + 1);
   g_pushQueue[n] = msg;
  }

//+------------------------------------------------------------------+
int PushState()
  {
   if(!(bool)TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED))
      return(PUSH_OFF);
   if(!(bool)TerminalInfoInteger(TERMINAL_MQID))
      return(PUSH_NO_ID);
   return(PUSH_OK);
  }

//+------------------------------------------------------------------+
string PushProblem()
  {
   return(g_pushState == PUSH_OFF ? "push notifications are turned off in MT5" : "no MetaQuotes ID is entered in MT5");
  }

//+------------------------------------------------------------------+
string PushHowTo()
  {
   return("In MT5: Tools > Options > Notifications: tick \"Enable Push notifications\", "
          "enter the MetaQuotes ID shown in the MT5 app on your phone, press Test, then OK.");
  }

//+------------------------------------------------------------------+
// once per scan: check MT5 can push (one popup if not), then send the queue
void SendPushes()
  {
   if(!InpPush)
      return;

   g_pushState = PushState();
   if(g_pushState != PUSH_OK)
     {
      if(!g_pushWarned)
        {
         g_pushWarned = true;
         Alert(POP_TAG, "phone notifications are on, but ", PushProblem(), ". ", PushHowTo());
        }
      ArrayResize(g_pushQueue, 0);         // nothing can go out: don't send a backlog later
      return;
     }
   g_pushWarned = false;

   int n = ArraySize(g_pushQueue);
   if(n == 0 || TimeLocal() - g_lastPush < PUSH_GAP)
      return;

   // as many queued lines as fit in one push
   string msg  = PUSH_TAG + g_pushQueue[0];
   int    used = 1;
   while(used < n && StringLen(msg) + 2 + StringLen(g_pushQueue[used]) <= PUSH_MAX)
     {
      msg += "; " + g_pushQueue[used];
      used++;
     }
   if(StringLen(msg) > PUSH_MAX)
      msg = StringSubstr(msg, 0, PUSH_MAX - 3) + "...";

   g_lastPush = TimeLocal();
   ResetLastError();
   if(SendNotification(msg))
     {
      ArrayRemove(g_pushQueue, 0, used);
      return;
     }
   int err = GetLastError();
   if(err == ERR_NOTIFICATION_TOO_FREQUENT)
      return;                              // MT5's rate limit: the same lines go out next time
   PrintFormat("BandReversalScanner: push not sent (error %d): %s", err, msg);
   ArrayRemove(g_pushQueue, 0, used);
  }

//+------------------------------------------------------------------+
// every BUY / SELL in the grid, printed only when the list changes
void PrintSignals()
  {
   string lines[];
   string text = "";
   for(int p = 0; p < g_nRows; p++)
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         if(g_cells[k].state != CELL_SIGNAL)
            continue;
         int    dir  = g_cells[k].sigDir;
         string line = StringFormat("%-4s %-8s %-4s %s  %s after %s, close %.0f%%%s, %s, %s%s", TfName(g_tfs[t]), g_rows[p].name,
                                    dir > 0 ? "BUY" : "SELL", CandleTime(g_cells[k].sigTime),
                                    TriggerText(g_cells[k].sigKind, g_cells[k].sigMid), BandText(dir, g_cells[k].bandX),
                                    g_cells[k].sigClose, StochText(g_cells[k]), TlShort(g_cells[k]), ListsNote(p),
                                    !Allowed(p, dir) ? "  (lists: no alert)" : (Notifies(p, g_cells[k]) ? "" : "  (no alert: trendlines only)"));
         int n = ArraySize(lines);
         ArrayResize(lines, n + 1);
         lines[n] = line;
         text += line + "\n";
        }

   if(text == g_lastLog)
      return;
   g_lastLog = text;

   PrintFormat("BandReversalScanner: %d BUY / SELL in the last %d closed candles (alerts: %s)",
               ArraySize(lines), InpShowBars, ModeText());
   for(int i = 0; i < ArraySize(lines); i++)
      Print("  ", lines[i]);
  }

//+------------------------------------------------------------------+
//| Panel                                                            |
//+------------------------------------------------------------------+
// objects are updated in place (never deleted and recreated) so scrolling doesn't flicker
void DrawPanel()
  {
   ArrayResize(g_used, 0);
   MeasureFont();

   int pad   = 8;
   int total = g_nRows;
   int fixed = 5;                    // 3 header lines, column headers, legend

   // fit the chart's height (FxMomentumMatrix's rule); the rest scrolls
   int chartH  = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int visible = total;
   if(chartH > 0)
     {
      int fit = (chartH - 2 * InpY - 2 * pad) / g_lineH - fixed;
      if(fit < total)
         visible = MathMin(total, MathMax(5, fit - 1));   // the scroll footer takes a line
     }
   bool scroll = visible < total;
   int  first  = scroll ? MathMax(0, MathMin(g_scroll, total - visible)) : 0;
   if(g_lastScan != 0)        // keep a restored position until the first scan has run
      g_scroll = first;
   g_visible = visible;

   int buys = 0, sells = 0;
   for(int p = 0; p < g_nRows; p++)
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         if(g_cells[k].state == CELL_SIGNAL && Notifies(p, g_cells[k]))
           {
            if(g_cells[k].sigDir > 0)
               buys++;
            else
               sells++;
           }
        }

   string sto   = InpStochFilter ? StringFormat(" + STO %.0f/%.0f", InpStochLow, InpStochHigh) : "";
   string title = StringFormat("BB REVERSAL%s  |  %d pairs x %d TF  |  %d buy  %d sell", sto, g_nRows, g_nTf, buys, sells);
   string lists = ListsLine();
   string info;
   if(g_lastScan == 0)
      info = "Scanning...";
   else
      info = "Scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
             + (g_pending > 0 ? StringFormat("  |  loading: %d", g_pending) : "")
             + (!InpPush ? "" : (g_pushState == PUSH_OK ? "  |  push on" : "  |  PUSH NOT SET UP"))
             + (InpAlertWindow ? "  |  " + WindowState() : (MondayOff() ? "  |  no alerts on Mondays" : "  |  alerts any hour"))
             + (InpLedgerLink ? "  |  " + LedgerText() : "");
   bool pushWarn   = InpPush && g_pushState != PUSH_OK;
   bool ledgerWarn = InpLedgerLink && g_ledgerState != LEDGER_OK;
   string infoTip = !InpPush ? "Phone notifications are off (input \"Push to your phone\")."
                    : (pushWarn ? "Phone notifications can't be sent: " + PushProblem() + ". " + PushHowTo()
                       : "BUY / SELL alerts also go to the MT5 app on your phone (MetaQuotes ID in Tools > Options > Notifications). "
                         "At most 10 pushes a minute; several signals share one push.");
   if(InpAlertWindow)
      infoTip += " Alerts run " + (InpMondays ? "Monday" : "Tuesday") + " to Friday from the Asia open (" + InpAsiaOpen
                 + " Tokyo) to " + (InpStopBefore > 0 ? StringFormat("%d min before ", InpStopBefore) : "")
                 + "the Frankfurt open (" + InpFrankfurtOpen + " Frankfurt)"
                 + (InpLateWindow ? " and from the London close (" + InpLondonClose + " London) to "
                    + (InpLateStopBefore > 0 ? StringFormat("%d min before ", InpLateStopBefore) : "")
                    + "the New York rollover (" + InpRollover + " New York)" : "")
                 + ", " + WindowText() + " on this PC's clock; daylight saving is followed. "
                 "Outside these hours the grid still shows every signal, but there's no popup or push.";
   else
      infoTip += " Alerts come at any hour, whenever a BUY / SELL closes (input \"Alerts only in the Asian session...\" is off).";
   if(!InpMondays)
      infoTip += " On Mondays (Tokyo time) the grid still shows every signal, but nothing alerts or goes to the alert log, so Ledger doesn't record them.";
   if(InpLedgerLink)
      infoTip += LedgerTip();
   string legend = "+ strong ~ weak TL break | n candles ago | band: closed outside | C F";
   string foot   = scroll ? StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + visible, total) : "";
   int    csmSt     = CsmState();
   int    fmmSt     = FmmState();
   bool   listsWarn = UsesLists() && (csmSt == LIST_OFF || fmmSt == LIST_OFF);

   // width: the grid, or a wider text line
   int  rowChars = COL_TF0 + g_nTf * TF_PITCH - 1;
   int  textW    = CX(rowChars);
   uint w = 0, h = 0;
   string texts[5];
   texts[0] = title; texts[1] = lists; texts[2] = info; texts[3] = legend; texts[4] = foot;
   for(int i = 0; i < 5; i++)
      if(texts[i] != "" && TextGetSize(texts[i], w, h))
         textW = MathMax(textW, (int)w);

   int sbW    = scroll ? g_lineH : 0;
   int width  = textW + pad * 2 + (scroll ? sbW + 6 : 0);
   int lines  = fixed + visible + (scroll ? 1 : 0);
   int height = lines * g_lineH + pad * 2;

   g_px1 = InpX;
   g_py1 = InpY;
   g_px2 = InpX + width;
   g_py2 = InpY + height;
   CreateRect(PREFIX + "bg", InpX, InpY, width, height, InpBgColor, InpBorderColor, 0);

   int x = InpX + pad;
   int y = InpY + pad;
   string hdrTip = StringFormat("SELL: a candle closed above the upper Bollinger band (%d, %.1f)", InpMAPeriod, InpBandDev)
                   + (InpWideX > 0.0 ? StringFormat(" while the bands were at least %.2fx their average width over the %d candles before",
                                                    InpWideX, InpWideBars) : "")
                   + ", then CandleSetups' bearish engulfing" + (InpOutsideTrigger ? " or outside bar" : "")
                   + " of that candle"
                   + (InpMaxMiddle > 0 ? StringFormat(" (or of a candle up to %d pin bars / hanging men back, any of them closing outside)", InpMaxMiddle) : "")
                   + (InpCloseFib > 0.0 ? StringFormat(", closing at or beyond the %.1f%% fib level of its own range.", InpCloseFib) : ".")
                   + (InpBandRule ? " Not if the engulfing touches the middle band and an outer band: the move to the middle is done." : "")
                   + " A BUY is the mirror below the lower band.";
   if(InpStochFilter)
     {
      hdrTip += StringFormat(" STO: StochDivergence's blue Sto Main line (%d,%d) at or above %.0f for a SELL / at or below %.0f"
                             " for a BUY on the engulfing candle or the %d before it", InpStochK, InpStochSlowing,
                             InpStochHigh, InpStochLow, InpStochBars - 1);
      hdrTip += InpStochSigSide ? StringFormat(", and above / below %.0f on the engulfing candle itself.", InpStochMid) : ".";
     }
   CreateLabel(PREFIX + "hdr", x, y, title, InpHeaderColor, hdrTip);
   y += g_lineH;
   CreateLabel(PREFIX + "lists", x, y, lists, listsWarn ? InpBandColor : InpInfoColor, ListsTip());
   y += g_lineH;
   CreateLabel(PREFIX + "info", x, y, info, (pushWarn || ledgerWarn) ? InpBandColor : InpInfoColor, infoTip);
   y += g_lineH;

   // column headers
   CreateLabel(PREFIX + "h_pair", x, y, "PAIR", InpInfoColor, "Click a timeframe cell to open that chart");
   CreateLabel(PREFIX + "h_c", x + CX(COL_CSM), y, "C", InpInfoColor, "CurrencyStrengthMatrix's POTENTIAL TRADES, built in");
   CreateLabel(PREFIX + "h_f", x + CX(COL_FMM), y, "F", InpInfoColor, "FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS, built in");
   for(int t = 0; t < g_nTf; t++)
      CreateLabel(PREFIX + "h_t" + IntegerToString(t), x + CX(COL_TF0 + t * TF_PITCH), y, TfName(g_tfs[t]), InpInfoColor,
                  "Click a cell to open that pair on " + TfName(g_tfs[t]));
   y += g_lineH;

   // rows are named by screen slot, so scrolling only changes their text and colour
   int listY = y;
   ArrayResize(g_slotRow, visible);
   for(int s = 0; s < visible; s++)
     {
      int    p    = first + s;
      string slot = PREFIX + "r" + IntegerToString(s) + "_";
      g_slotRow[s] = p;

      bool anyAllowed = Allowed(p, 1) || Allowed(p, -1);
      color nameClr = (g_rows[p].ok && anyAllowed) ? InpPairColor : InpDimColor;
      CreateLabel(slot + "n", x, y, StringFormat("%-7s", g_rows[p].name), nameClr, PairTip(p));
      CreateLabel(slot + "c", x + CX(COL_CSM), y, ListMark(csmSt, g_rows[p].csm),
                  ListColor(csmSt, g_rows[p].csm), ListTip("CurrencyStrengthMatrix's POTENTIAL TRADES", csmSt, g_rows[p].csm, "buy", "sell"));
      CreateLabel(slot + "f", x + CX(COL_FMM), y, ListMark(fmmSt, g_rows[p].fmm),
                  ListColor(fmmSt, g_rows[p].fmm), ListTip("FxMomentumMatrix_H1", fmmSt, g_rows[p].fmm, "UPTRENDS", "DOWNTRENDS"));
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         CreateLabel(slot + "t" + IntegerToString(t), x + CX(COL_TF0 + t * TF_PITCH), y,
                     StringFormat("%-7s", CellText(g_cells[k])), CellColor(p, g_cells[k]), CellTip(p, t));
        }
      y += g_lineH;
     }

   string legendTip = "BUY / SELL: " + string(InpOutsideTrigger ? "engulfing or outside bar" : "engulfing")
                      + " back the other way after a close outside a wide Bollinger band";
   if(InpStochFilter)
      legendTip += " and the stochastic's blue line reached its level"
                   + (InpStochSigSide ? StringFormat(" (and is above / below %.0f on the signal candle)", InpStochMid) : "");
   legendTip += " (n = candles closed since; + / ~ = a strong / weak trendline break in the pattern). "
                "\x25BC band / \x25B2 band: a candle closed above / below a wide band and the stochastic is at its level, "
                "so a bearish / bullish engulfing on this candle would count. \x00B7: no setup. "
                "C / F: CurrencyStrengthMatrix's / FxMomentumMatrix_H1's list, built in. Grey: the lists rule says no alert.";
   CreateLabel(PREFIX + "legend", x, y, legend, InpInfoColor, legendTip);
   y += g_lineH;
   if(scroll)
      CreateLabel(PREFIX + "foot", x, y, foot, InpInfoColor, "");

   // scrollbar: up button, track with thumb, down button
   if(scroll)
     {
      int sbX    = InpX + width - pad - sbW;
      int listH  = visible * g_lineH;
      int trackY = listY + sbW;
      int trackH = MathMax(1, listH - 2 * sbW);
      int thumbH = MathMax(10, trackH * visible / total);
      g_thumbY   = trackY + (trackH - thumbH) * first / MathMax(1, total - visible);

      CreateRect(PREFIX + "track", sbX, trackY, sbW, trackH, InpTrackColor, InpTrackColor, 1);
      CreateRect(PREFIX + "thumb", sbX + 2, g_thumbY, sbW - 4, thumbH, InpThumbColor, InpThumbColor, 2);
      CreateButton(PREFIX + "up",   sbX, listY, sbW, sbW, ShortToString(0x25B2));
      CreateButton(PREFIX + "down", sbX, listY + listH - sbW, sbW, sbW, ShortToString(0x25BC));
     }

   // remove objects not used in this layout (e.g. scrollbar when the chart got taller)
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, PREFIX) == 0 && !IsUsed(name))
         ObjectDelete(0, name);
     }

   ChartRedraw();
  }

//+------------------------------------------------------------------+
// character width and line height of the panel font, measured each draw
// so the grid lines up at any font size and display scaling
void MeasureFont()
  {
   TextSetFont(FONT_NAME, -InpFontSize * 10);
   uint w = 0, h = 0;
   if(TextGetSize("0000000000", w, h) && w > 0)
     {
      g_cw    = w / 10.0;
      g_lineH = (int)h + 4;
     }
   else
     {
      g_cw    = InpFontSize * 0.8;
      g_lineH = InpFontSize * 2 + 4;
     }
  }

//+------------------------------------------------------------------+
int CX(const double chars)
  {
   return((int)MathRound(chars * g_cw));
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
void ScrollBy(const int delta)
  {
   int maxScroll = MathMax(0, g_nRows - g_visible);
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
// "Eligible: 15/28 pairs, on neither list  |  CSM ready  |  FMM ready"
// (1.01; "Alerts: pairs on neither list (built in)  |  ..." in 1.00)
string ListsLine()
  {
   if(!UsesLists())
      return("Alerts: all pairs" + string(InpTlOnly ? " + TL" : "") + " (CSM / FMM lists ignored)");
   int    e = EligibleCount();
   string s = "Eligible: " + (e < 0 ? "?" : IntegerToString(e)) + "/" + IntegerToString(g_nRows) + " pairs, "
              + RuleShort() + (InpTlOnly ? " + TL" : "")
              + "  |  CSM " + StateText(CsmState())
              + "  |  FMM " + StateText(FmmState());
   if(ListsPaused())
      s += "  |  PAUSED";
   return(s);
  }

//+------------------------------------------------------------------+
// the list rule in a few words, for the lists line
string RuleShort()
  {
   switch(InpListRule)
     {
      case LST_NEITHER:  return("on neither list");
      case LST_NOT_BOTH: return("not on both lists");
     }
   return("not both the other way");
  }

//+------------------------------------------------------------------+
// pairs found at this broker that the list rule lets alert now, at least
// one way (1.01); -1 while a list isn't built. All found pairs with
// "All pairs".
int EligibleCount()
  {
   if(UsesLists() && (!g_csmLive || !g_fmmLive))
      return(-1);
   int n = 0;
   for(int p = 0; p < g_nRows; p++)
      if(g_rows[p].ok && (Allowed(p, 1) || Allowed(p, -1)))
         n++;
   return(n);
  }

//+------------------------------------------------------------------+
// "Eligible now (15 of 28): AUDCAD, AUDCHF, EURUSD (BUY only), ..." for
// the lists tooltip (1.01)
string EligibleText()
  {
   int e = EligibleCount();
   if(e < 0)
      return("Eligible: not known until both lists are ready. ");
   string names = "";
   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].ok)
         continue;
      bool buy = Allowed(p, 1), sell = Allowed(p, -1);
      if(!buy && !sell)
         continue;
      names += (names == "" ? "" : ", ") + g_rows[p].name
               + (buy && sell ? "" : (buy ? " (BUY only)" : " (SELL only)"));
     }
   return(StringFormat("Eligible now (%d of %d): %s. ", e, g_nRows, e == 0 ? "none" : names));
  }

//+------------------------------------------------------------------+
string ListsTip()
  {
   string tl = InpTlOnly ? " + TL: only signals whose pattern broke a trendline alert (\"Alert only when the pattern broke a trendline\")." : "";
   if(!UsesLists())
      return("Every pair alerts. Set \"Alert only for pairs\" to use CurrencyStrengthMatrix's and FxMomentumMatrix_H1's lists." + tl);
   string rule;
   switch(InpListRule)
     {
      case LST_NEITHER:
         rule = "A BUY / SELL alerts only when neither CurrencyStrengthMatrix's POTENTIAL TRADES nor FxMomentumMatrix_H1's "
                "UPTRENDS / DOWNTRENDS lists the pair, either way: a pair neither calls trending.";
         break;
      case LST_NOT_BOTH:
         rule = "A BUY / SELL alerts unless both CurrencyStrengthMatrix's POTENTIAL TRADES and FxMomentumMatrix_H1's "
                "UPTRENDS / DOWNTRENDS list the pair (either way).";
         break;
      default:
         rule = "A SELL alerts unless both CurrencyStrengthMatrix's POTENTIAL TRADES and FxMomentumMatrix_H1's lists have "
                "the pair as a buy / uptrend (a BUY: as a sell / downtrend): no fading a trend both agree on.";
         break;
     }
   return(EligibleText() + rule + tl + " Pairs it rules out have grey names. The scanner builds both lists itself with CurrencyStrengthMatrix's and FxMomentumMatrix_H1's own code "
          "and default settings (as SmaEngulfScanner does), so neither has to run. "
          "ready = its H1 / H4 (CSM) or H1 / H2 (FMM) bars have loaded and the list is rebuilt every scan. "
          "loading = those bars are still loading: alerts wait. "
          "off = still loading after a minute. "
          "PAUSED = no list to go by, so no alerts.");
  }

//+------------------------------------------------------------------+
string ListMark(const int st, const int v)
  {
   if(st != LIST_LIVE)
      return("?");
   if(v > 0)
      return("\x25B2");
   if(v < 0)
      return("\x25BC");
   return("\x00B7");
  }

//+------------------------------------------------------------------+
color ListColor(const int st, const int v)
  {
   if(st != LIST_LIVE)
      return(st == LIST_WAIT ? InpDimColor : InpBandColor);
   if(v > 0)
      return(InpBuyOldColor);
   if(v < 0)
      return(InpSellOldColor);
   return(InpDimColor);
  }

//+------------------------------------------------------------------+
string ListTip(const string source, const int st, const int v, const string up, const string down)
  {
   if(st == LIST_WAIT)
      return(source + ": its data is loading (off after a minute)");
   if(st == LIST_OFF)
      return(source + ": not available, its data hasn't loaded");
   if(v > 0)
      return(source + ": " + up);
   if(v < 0)
      return(source + ": " + down);
   return(source + ": not listed");
  }

//+------------------------------------------------------------------+
string PairTip(const int p)
  {
   if(!g_rows[p].ok)
      return(g_rows[p].name + ": not found at this broker. Tried " + g_rows[p].tried
             + ". Add NAME=BROKERSYMBOL to the pair list.");
   return(g_rows[p].name + (g_rows[p].sym != g_rows[p].name ? " (" + g_rows[p].sym + ")" : "")
          + ": " + ListsNote(p) + ". Click a timeframe cell to open that chart.");
  }

//+------------------------------------------------------------------+
string CellText(const Cell &c)
  {
   switch(c.state)
     {
      case CELL_LOADING: return("\x00B7\x00B7");
      case CELL_NA:      return("n/a");
      case CELL_SIGNAL:  return((c.sigDir > 0 ? "BUY" : "SELL") + TlMark(c) + (c.sigAge > 0 ? " " + IntegerToString(c.sigAge) : ""));
      case CELL_BAND:    return(c.bandDir < 0 ? "\x25BC band" : "\x25B2 band");
     }
   return("\x00B7");
  }

//+------------------------------------------------------------------+
// grey when the lists rule wouldn't alert in that direction
color CellColor(const int p, const Cell &c)
  {
   switch(c.state)
     {
      case CELL_SIGNAL:
         if(!Notifies(p, c))
            return(InpDimColor);
         if(c.sigDir > 0)
            return(c.sigAge == 0 ? InpBuyColor : InpBuyOldColor);
         return(c.sigAge == 0 ? InpSellColor : InpSellOldColor);
      case CELL_BAND:
         return(Allowed(p, c.bandDir) ? InpBandColor : InpDimColor);
     }
   return(InpDimColor);
  }

//+------------------------------------------------------------------+
// " Lists: on neither list, so it alerts." / " Lists: CSM buy: no alert (...)."
string ListsVerdict(const int p, const int dir)
  {
   if(!UsesLists())
      return("");
   return(" Lists: " + ListsNote(p) + (Allowed(p, dir) ? ", so it alerts." : ": no alert (" + ModeText() + " only)."));
  }

//+------------------------------------------------------------------+
string CellTip(const int p, const int t)
  {
   int    k   = p * g_nTf + t;
   int    dg  = g_rows[p].digits;
   string pre = g_rows[p].name + " " + TfName(g_tfs[t]) + ": ";
   if(g_cells[k].state == CELL_NA)
      return(pre + "not found at this broker");
   if(g_cells[k].state == CELL_LOADING)
      return(pre + "history loading");

   string now = "bands " + DoubleToString(g_cells[k].upper, dg) + " / " + DoubleToString(g_cells[k].lower, dg)
                + (g_cells[k].wideNow > 0.0 ? StringFormat(" (%.1fx their average width)", g_cells[k].wideNow) : "")
                + StringFormat(", stoch %.0f", g_cells[k].sto);
   string click = " " + ClickText();
   if(g_cells[k].state == CELL_SIGNAL)
     {
      int    dir = g_cells[k].sigDir;
      int    age = g_cells[k].sigAge;
      string s   = pre + (dir > 0 ? "bullish " : "bearish ") + TriggerText(g_cells[k].sigKind, g_cells[k].sigMid)
                   + " on " + CandleTime(g_cells[k].sigTime) + " after the " + CandleTime(g_cells[k].bandAt)
                   + " candle closed " + (dir < 0 ? "above the upper" : "below the lower") + " band ("
                   + DoubleToString(g_cells[k].bandLevel, dg) + ")"
                   + (g_cells[k].bandX > 0.0 ? StringFormat(", the bands %.1fx their %d-candle average width", g_cells[k].bandX, InpWideBars) : "");
      if(InpStochFilter)
        {
         s += StringFormat(", stoch %s %.0f (%.0f)", dir > 0 ? "down to" : "up to", g_cells[k].sigSto,
                           dir > 0 ? InpStochLow : InpStochHigh);
         if(InpStochSigSide)
            s += StringFormat(" and %.0f on the signal candle (%s %.0f)", g_cells[k].sigStoBar,
                              dir > 0 ? "below" : "above", InpStochMid);
        }
      s += StringFormat(", closed at %.0f%% of its range", g_cells[k].sigClose);
      s += ", " + (age == 0 ? "the last closed candle" : IntegerToString(age) + " candle" + (age == 1 ? "" : "s") + " ago")
           + ". " + TlTip(g_cells[k], dg) + " Now " + now + "." + ListsVerdict(p, dir);
      if(InpTlOnly && g_cells[k].tlState == TL_NONE)
         s += " Alerts are set to trendline breaks only: no alert.";
      return(s + click);
     }
   if(g_cells[k].state == CELL_BAND)
     {
      int dir = g_cells[k].bandDir;
      return(pre + "the " + CandleTime(g_cells[k].bandAt) + " candle closed " + (dir < 0 ? "above the upper" : "below the lower")
             + " band (" + DoubleToString(g_cells[k].bandLevel, dg) + ")"
             + (g_cells[k].bandX > 0.0 ? StringFormat(" with the bands %.1fx their average width", g_cells[k].bandX) : "")
             + (InpStochFilter ? StringFormat(" and the stoch reached %.0f", dir > 0 ? InpStochLow : InpStochHigh)
                                 + (InpStochSigSide ? StringFormat(" and is %s %.0f now", dir > 0 ? "below" : "above", InpStochMid) : "") : "")
             + ": a " + (dir > 0 ? "bullish" : "bearish") + (InpOutsideTrigger ? " engulfing or outside bar" : " engulfing")
             + " closing on this candle would signal. Now " + now + "." + ListsVerdict(p, dir) + click);
     }
   return(pre + "no setup. Now " + now + "." + click);
  }

//+------------------------------------------------------------------+
// candle open time in server time, e.g. "Fri 23:40" (also the alert window's day and time)
string CandleTime(const datetime t)
  {
   static const string days[] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   MqlDateTime dt;
   TimeToStruct(t, dt);
   return(StringFormat("%s %02d:%02d", days[dt.day_of_week], dt.hour, dt.min));
  }

//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));   // "PERIOD_M15" -> "M15"
  }
//+------------------------------------------------------------------+
