//+------------------------------------------------------------------+
//|                                             SmaEngulfScanner.mq5 |
//|  One panel for the 28 FX pairs: per pair and timeframe, whether  |
//|  price has pulled back to the SMA and whether an engulfing or    |
//|  outside bar followed in the trade direction. Alerts when such a |
//|  candle closes.                                                  |
//|                                                                  |
//|  Direction (1.02): the daily bias by default, DailyPivots' rule  |
//|  (close above today's PP = BUY side, below = SELL side); the SMA |
//|  slope (1.00-1.01's rule) or both are options.                   |
//|  Stochastic filter (1.01): StochDivergence's blue Sto Main line  |
//|  (5,3,3) below 20 for a BUY / above 80 for a SELL on the         |
//|  engulfing candle or the 2 before it, recomputed here. 1.33: at  |
//|  or below 20 / at or above 80, and the signal candle's own line  |
//|  below 50 for a BUY / above 50 for a SELL.                       |
//|  1.07: an engulfing may come 1-2 pin bars / hanging men after    |
//|  the candle it engulfs (CandleSetups' PB / HM rules), and a      |
//|  trigger touching the middle and an outer Bollinger band is out. |
//|  Close rule (1.06): the trigger closes at or beyond the 78.6%    |
//|  fib level of its own range (low -> high for a BUY).             |
//|  Engulfing and outside-bar rules: a port of CandleSetups 3.10    |
//|  (separate repo, galibuddinahmed-create/CandleSetups), same input|
//|  names and defaults except EB_SkipIfOutside (off here).           |
//|  EB_PrevOppColor (the engulfed candle the opposite colour) was on |
//|  by default in 1.18 only; off again since 1.19.                   |
//|  List mode: alerts only for pairs that CurrencyStrengthMatrix's  |
//|  POTENTIAL TRADES and / or FxMomentumMatrix_H1's UPTRENDS /      |
//|  DOWNTRENDS list in that direction. Since 1.36 the scanner builds|
//|  both lists itself with the indicators' own math files           |
//|  (CurrencyStrengthCore.mqh, IndexMomentumCore.mqh, included      |
//|  unchanged) and their default settings, so neither has to run;   |
//|  until 1.35 it read the global variables they publish            |
//|  (CSM_L_*, FMMH1_L_*). While they run, it checks its lists       |
//|  against theirs (InpListCheck, Experts log). 1.37: the lists line|
//|  says "(built in)" and ready / loading / off, not live / wait.   |
//|  1.38: a count of the eligible pairs, those the lists let alert  |
//|  now (the bright names); in the header in 1.38, at the start of  |
//|  the lists line since 1.39 ("Eligible: 6/28 pairs, on both       |
//|  lists"), as in BandReversalScanner 1.01. Its tooltip names them.|
//|  1.40: the SGD pairs and gold (InpExtraPairs, those the broker   |
//|  has), as in CurrencyStrengthMatrix 3.00 / FxMomentumMatrix 1.12,|
//|  with their lists: CurrencyStrengthExtra.mqh included unchanged. |
//|  1.41: also USDZAR, EURZAR, USDMXN and EURMXN, as CSM 3.10 / FMM  |
//|  1.13; ZAR and MXN never change the other currencies' values.    |
//|  1.42: IndexMomentumMatrix's indices (InpIndices, those the      |
//|  broker has) after the pairs. IMM's momentum (M15 + H1, built in)|
//|  is their list, and each alerts in its own cash session.         |
//|  1.43: an index needs IMM's TODAY to agree too: UP for a BUY,    |
//|  DOWN for a SELL (IndexCashTrend.mqh, cash hours only).          |
//|  1.44: M3 for the indices only (InpIndexM3, on): the pairs' M3   |
//|  cells stay empty and are never scanned.                         |
//|  1.45: EU50, FRA40, E35 and HK50 dropped from the indices        |
//|  (IMM 2.10's default list, 8 left).                              |
//|  1.46: ZAR and MXN removed again (CSM 3.11 / FMM 1.14).          |
//|  1.47: XAGUSD (silver) too, as CSM 3.20 / FMM 1.15.              |
//|  1.48: on the index rows a pip is 0.01% of the candle's close    |
//|  (InpIndexPipPct), so the 2-pip engulfing tolerance is about     |
//|  what it is on the pairs; it was 0.02 points on JPN225.          |
//|  1.49: M3 on the indices off by default (InpM3Indices, which     |
//|  replaces InpIndexM3 so a saved "on" doesn't keep it).           |
//|  1.50: oil (InpOil: XTIUSD, XBRUSD, those the broker has) as     |
//|  index rows: IMM's momentum and TODAY as their list, alerts in   |
//|  their session, 08:00 London (03:00 New York) to 14:30 New York  |
//|  (IndexSessions.mqh's oil entries).                              |
//|  1.51 dropped the VWAP from the index rows' TODAY; 1.52 puts it  |
//|  back (Galib's choice), so the rules are 1.50's again.           |
//|  1.53: USDMXN and EURMXN again (as 1.41-1.45, without the ZAR    |
//|  pairs), with CSM 3.30 / FMM 1.16; the pairs' alert window.      |
//|  1.54: USDMXN / EURMXN alerts start at the London open, an hour  |
//|  after the other pairs' (InpMxnStartMinutes, 0; Galib's request).|
//|  1.55: a pair's candle that closes at the window's end (15:00    |
//|  London) alerts too, within InpAlertWithin (15 s) of its close   |
//|  (ClosedAtWindowEnd; Galib's request).                           |
//|  1.56: JP225 and AUS200 dropped from the indices (IMM 2.12's     |
//|  default list, 6 left; Galib's request).                         |
//|  1.57: a chart opened from the grid is checked 3 s later; when   |
//|  MT5 has crossed its candle colours, the template is applied     |
//|  once more (Include/ChartTemplateCheck.mqh).                     |
//|  1.58: trend straightness filter (InpTrendR2Filter, 30-bar       |
//|  linear regression R^2 in the trade direction >= 0.30) to skip   |
//|  choppy/sideways price action.                                   |
//|  1.59: pullback & trend quality filters: A) swing room >= 0.80R, |
//|  B) trigger size <= 1.50 ATR, C) prior outer-BB push >= 2.0 SD,  |
//|  D) M30 EMA clearance >= 3.0 ATR.                                |
//|  1.60: built-in CSM synced to 3.40 (InpMinRawSd 0.50 floor on    |
//|  quiet days) and built-in FMM synced to 1.17 (M15 + H1).         |
//|  1.61: default list mode switched to CSM only (SRC_CSM via       |
//|  InpListSource, renamed from InpPairSource so charts switch).    |
//|  1.62: redesigned dashboard: active-first smart sorting,         |
//|  [Eligible] / [All] toggle, Recent Alerts click-to-open strip,   |
//|  GAP column (CSM spread / IMM VALUE), and CSM-style pills/zebra. |
//|  1.63: Eligible excludes symbols that already hit R3/S3 today    |
//|  (InpPivotStop) or are on the wrong side of M30 EMA (InpEmaFilter).|
//|  1.64: M30 scanning off by default (InpScanM30, renamed from     |
//|  InpM30 so saved charts auto-switch; M30 EMA filter unchanged).  |
//|  1.65: M15 and M20 scanning off by default (InpScanM15 and       |
//|  InpScanM20, renamed from InpM15 / InpM20 so saved charts        |
//|  auto-switch; default scanned timeframes: M5, M6, M10, M12).     |
//|  1.71: turn off filters A (swing room), C (outer band) and D    |
//|  (EMA clearance) by default (renamed to InpFilterSwingRoom,     |
//|  InpFilterOuterBand, InpFilterEmaClear so saved charts switch;  |
//|  R^2 >= 0.30 and B max trigger <= 1.5 ATR stay on).             |
//|  1.70: persist pending Ledger rows and replay by alert ID.        |
//|  1.69: use the closing candle's own London window for MXN.       |
//|  1.68: retry alert writes by byte offset; report the failed step. |
//|  1.67: session, history, logging and alert expiry fixes.          |
//|  1.66: M20 scanning back on by default (InpM20 = true, renamed   |
//|  from InpScanM20 so 1.65 charts switch; M5, M6, M10, M12, M20).  |
//|  Pivot stop (1.09): no signal once the day's high reached its    |
//|  Fibonacci R3 or its low its S3 (DailyPivots' levels).           |
//|  EMA filter (1.11): a BUY's trigger closes above the M30 EMA 200 |
//|  (the templates' white line, on Galib's M30 chart), a SELL's     |
//|  below it.                                                       |
//|  Trendline break (1.24): whether the pattern closed through the  |
//|  line against the trade, as Galib draws it, and how strongly, in |
//|  the panel and the alerts; an option alerts only on a break.     |
//|  Alert window (1.08): popups and pushes only from an hour before |
//|  the London open (07:00 London in 1.22 and since 1.27; 06:00 in  |
//|  1.23-1.26; the Tokyo open before) to an hour before the         |
//|  London close (15:00 London since 1.17), DST followed, Monday to |
//|  Friday (1.10). Mondays were off by default in 1.25-1.33 (no     |
//|  popup, push or alert-log line, so nothing reached Ledger); on   |
//|  by default again since 1.34 (InpMondays).                       |
//|  Busy days (1.28): after 15:00 London, alerts carry on until 2   |
//|  hours before the New York close (15:00 New York) while          |
//|  FXVolIndex's Today is above 1.0 (FXV_TODAY / FXV_TIME). Without |
//|  a live FXVolIndex in this terminal they stop at 15:00. 1.29:    |
//|  they stop for the day after the first finished hour from 15:00  |
//|  London whose own reading (FXVolIndex's Last 12h bar) is 1.0 or  |
//|  below. Off by default since 1.35 (InpBusyDays): on the replay,  |
//|  alerts after 15:00 London did worse than the window's, and the  |
//|  busy days didn't pick better ones.                              |
//|  1.32: back to these rules. 1.31 (6 Nov) replaced them with a    |
//|  per-currency FXVolIndex filter and quiet hours 22:00-02:00 MT5; |
//|  on Galib's trades it kept the weaker ones, so it was undone.    |
//|  1.10: a list that stops updating gets a minute to come back     |
//|  (the PC waking up, the indicator reloading) before it is off.   |
//|  Alert log (1.13; alerts only since 1.20): every alert, with an   |
//|  ID and UTC times, to Common\Files\SmaEngulfScanner\<server>     |
//|  _alerts.csv, for Ledger's accepted / rejected trades.           |
//|  Ledger link (1.21): a heartbeat for Ledger every 10 s (<server> |
//|  _scanner.json) and Ledger's own (ledger.txt) read back, shown on |
//|  the info line: Ledger OK / LEDGER OFF / BEHIND / RESTART MT5.    |
//|  1.14: scans every second as candles close and decides once CSM  |
//|  / FMM (2.93 / 1.11: they recalc then too) have updated.          |
//|  1.15: no popup / push more than 60 s (15 s since 1.16) after the |
//|  candle close (expired setups are silently dropped).            |
//|  Phone (1.04): pushes to the MT5 app through the MetaQuotes ID   |
//|  set in Tools > Options > Notifications, queued to MT5's limit.  |
//|  Design notes: docs/SmaEngulfScanner.md.                         |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.77"
#define   SES_VERSION   "1.77"   // keep equal to #property version: the heartbeat tells Ledger which copy runs
#property description "The 28 FX pairs, the SGD pairs, gold, silver, the MXN pairs and IMM's indices on the timeframes you pick: pullbacks to the SMA 20, then an engulfing or outside bar"
#property description "in the daily bias' direction (CandleSetups' rules), with StochDivergence's blue line at or below 20 (BUY) /"
#property description "at or above 80 (SELL), and below / above 50 on the signal candle. Alerts on a new one, optionally"
#property description "only for pairs on CurrencyStrengthMatrix's or FxMomentumMatrix_H1's list, built in. Click a cell to open it."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_PAIR_SOURCE
  {
   SRC_ALL    = 0,   // All pairs (lists ignored)
   SRC_CSM    = 1,   // CurrencyStrengthMatrix's POTENTIAL TRADES
   SRC_FMM    = 2,   // FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS
   SRC_EITHER = 3,   // Either list (CSM or FMM)
   SRC_BOTH   = 4    // Both lists (CSM and FMM)
  };

enum ENUM_DIR_RULE
  {
   DIR_BIAS = 0,     // Daily bias (DailyPivots: close above / below today's PP)
   DIR_SMA  = 1,     // SMA slope (1.00-1.01)
   DIR_BOTH = 2      // Both must agree
  };

//--- CandleSetups 3.10's rules: same values and labels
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
input bool   InpExtraPairs   = true;          // Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN (those the broker has)
input bool   InpIndices      = true;          // Add IMM's indices (those the broker has), IMM's momentum and TODAY as their list
input bool   InpOil          = true;          // Add oil, XTIUSD and XBRUSD (those the broker has), as index rows: 08:00 London-14:30 New York (1.50)
input bool   InpIndexCashOnly = true;         // Indices alert only in their cash session (off = the pairs' alert hours; TODAY still needs cash hours)
input double InpIndexPipPct  = 0.01;          // Indices: a pip for the candle rules' tolerances, % of the close (1.48; 0 = CandleSetups' pip)
input bool   InpSortPairs    = true;          // Pairs in alphabetical order (off = in the order listed)
input string InpSymbolSuffix = "";            // Broker suffix, e.g. .a (common ones are found anyway)
// renamed from InpPairSource in 1.61 so existing charts switch from Both to CSM only
input ENUM_PAIR_SOURCE InpListSource = SRC_CSM;   // Alert only for pairs listed by
input bool   InpListCheck    = true;          // Compare the lists with CSM / FMM when they run (differences in the Experts log)

input group "Timeframes"
input bool  InpM1  = false;                // Scan M1
input bool  InpM2  = false;                // Scan M2
input bool  InpM3  = false;                // Scan M3
input bool  InpM3Indices = false;          // Scan M3 on the indices only (1.44; off since 1.49; "Scan M3" does the pairs too)
input bool  InpM4  = false;                // Scan M4
input bool  InpM5  = true;                 // Scan M5
input bool  InpM6  = true;                 // Scan M6
input bool  InpM10 = true;                 // Scan M10
input bool  InpM12 = true;                 // Scan M12
input bool  InpScanM15 = false;            // Scan M15 (off by default since 1.65; renamed from InpM15 so saved charts switch)
input bool  InpUseM20 = false;             // Scan M20 (off by default since 1.75; renamed from InpM20 so saved charts switch)
input bool  InpScanM30 = false;            // Scan M30 (off by default since 1.64; renamed from InpM30 so saved charts switch)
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
// named InpDirRule until 1.25: the new name makes charts that saved Daily bias load Both
input ENUM_DIR_RULE InpDirFrom = DIR_BOTH; // BUY / SELL direction from
input int   InpMAPeriod       = 20;        // SMA period (on close)
input int   InpSlopeBars      = 5;         // SMA slope rule: SMA higher / lower than N candles ago
input int   InpTouchBars      = 3;         // Touch: the trigger candle or the N-1 before it reached the SMA
input double InpTouchTolAtr   = 0.15;      // Touch counts within this many ATR(14) of the SMA (0 = must reach it)
input bool  InpCloseTrendSide = true;      // Trigger candle must close on the trade side of the SMA
input double InpCloseFib      = 78.6;      // Trigger must close at or beyond this fib % of its own range (0 = off)
input int   InpShowBars       = 5;         // Keep BUY / SELL in the grid for N candles (1-10)

input group "Stochastic filter (StochDivergence's blue Sto Main line)"
input bool   InpStochFilter  = true;       // BUY only after the line reached the low level, SELL the high level
input int    InpStochK       = 5;          // %K period (StochDivergence's KPeriod)
input int    InpStochSlowing = 3;          // Slowing (StochDivergence's Slowing)
input double InpStochHigh    = 80.0;       // SELL: the line at or above this (above until 1.32)
input double InpStochLow     = 20.0;       // BUY: the line at or below this (below until 1.32)
input int    InpStochBars    = 3;          // ... on the engulfing candle or the N-1 before it
input bool   InpStochSigSide = true;       // ...and the signal candle's own line past the middle level (1.33)
input double InpStochMid     = 50.0;       // Middle level: a SELL's signal candle above it, a BUY's below it

input group "Engulfing (CandleSetups 3.10's rule)"
input EEngulfRule EngulfRule     = EB_RULE_TUNED;
input bool   EB_SkipIfOutside    = false;    // No engulfing on a bar that is also an outside bar (CandleSetups: on)
input double EB_CloseWithinXpct  = 40.0;
input double EB_MinBodyPct       = 0.0;
input double EB_MaxBodyPct       = 100.0;
input int    EB_SizeRatioPct     = 100;
input double EB_TolerancePips    = 2.0;
input bool   EB_MustBreak        = false;    // Close beyond previous bar's high/low
input bool   EB_PrevOppColor     = false;    // Previous bar must be opposite color (on in 1.18 only)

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

input group "Bollinger rule"
input bool   InpBandRule         = true;     // Invalid if the trigger touches the middle band and an outer band
input double InpBandDev          = 2.0;      // Bollinger deviation (period = the SMA period)

input group "Daily pivots"
input bool   InpPivotStop        = true;     // No signals once the day's high reached R3 or its low S3 (DailyPivots' Fibonacci)

input group "EMA filter"
input bool            InpEmaFilter = true;       // BUY only if the trigger closes above the EMA, SELL only below it
input int             InpEmaPeriod = 200;        // EMA period (MT5's Moving Average: Exponential, Close)
input ENUM_TIMEFRAMES InpEmaTf     = PERIOD_M30; // EMA timeframe

input group "Trend straightness filter (chop filter, 1.58)"
input bool   InpTrendR2Filter = true;      // Filter out choppy / sideways price action (R^2 of closes in trade direction)
input int    InpTrendR2Bars   = 30;        // Candles for the trend straightness line (R^2)
input double InpTrendR2Min    = 0.30;      // Minimum R^2 in trade direction (0.00-1.00; higher = cleaner trend)

input group "Pullback & trend quality filters (1.59)"
input bool   InpFilterSwingRoom   = false;  // A: require open room to the recent swing high/low (off by default since 1.71)
input int    InpSwingRoomBars     = 20;     // A: candles back to find the recent swing extreme
input double InpSwingRoomMinR     = 0.80;   // A: minimum room to swing extreme, in stop distances (R)
input bool   InpMaxTriggerFilter  = true;   // B: skip oversized trigger candles (chasing a giant spike)
input double InpMaxTriggerAtr     = 1.50;   // B: maximum trigger candle range, in ATR(14)
input bool   InpFilterOuterBand   = false;  // C: prior impulse must have reached the trend-side outer Bollinger Band (off by default since 1.71)
input int    InpOuterBandBars     = 15;     // C: candles before the signal to look for the outer-band push
input double InpOuterBandDev      = 2.0;    // C: outer-band distance in standard deviations (2.0 = Bollinger Band)
input bool   InpFilterEmaClear    = false;  // D: require clearance from the M30 EMA (off by default since 1.71; core M30 EMA side filter stays on)
input double InpEmaClearAtr       = 3.0;    // D: minimum distance past the M30 EMA, in entry-TF ATR(14)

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
input int   InpRescanSeconds   = 5;        // Rescan every N seconds
input bool  InpAlerts          = true;     // Popup alert on a new BUY / SELL
input bool  InpPush            = true;     // Push to your phone (MT5 app; MetaQuotes ID in Tools > Options > Notifications)
input bool  InpPrintToLog      = true;     // Print the signals to the Experts log when they change
input bool  InpLogSignals      = true;     // Alert log: every alert to a CSV (Common\Files\SmaEngulfScanner\<server>_alerts.csv)
input bool  InpLedgerLink      = true;     // Ledger link: a heartbeat for Ledger, and Ledger's status on the info line
input bool   InpAlertWindow    = true;     // Alerts only Monday to Friday, around the London session (daylight saving followed)
// "No alerts on Mondays" (InpNoMonday, on) in 1.25-1.33: the new name makes charts that saved it load Mondays on
input bool   InpMondays        = true;     // Alerts on Mondays too (off: no popup, push or alert-log line on Mondays, so nothing reaches Ledger)
input string InpLondonOpen     = "08:00";  // London open, London time
input string InpLondonClose    = "16:00";  // London close, London time
// named InpStartBefore until 1.26: the new name makes charts that saved 120 load 60
input int    InpStartMinutes   = 60;       // Start alerts this many minutes before the London open
input int    InpStopBefore     = 60;       // ...and stop them this many minutes before the London close (no new trades then)
input int    InpMxnStartMinutes = 0;       // USDMXN / EURMXN: start alerts this many minutes before the London open (1.54; 0 = at it)
// named InpVolExtend (on) in 1.28-1.34: the new name makes charts that saved it load busy days off
input bool   InpBusyDays       = false;    // Busy days: after that, carry on while FXVolIndex says today is busier than normal
input double InpVolAbove       = 1.0;      // ...busier: FXVolIndex's Today above this (1.0 = normal); an hour at or below it ends the day
input string InpNyClose        = "17:00";  // ...until the New York close, New York time
input int    InpNyStopBefore   = 120;      // ...less this many minutes
input int    InpAlertWithin    = 15;       // Alert only within N seconds of the candle close; expired signals are discarded (0 = no limit)

input group "Panel"
input int   InpX            = 10;          // Panel X offset (pixels)
input int   InpY            = 25;          // Panel Y offset (pixels)
input int   InpFontSize     = 9;           // Font size
input bool  InpEligibleOnly = true;        // Start in Eligible-only view (toggle in header)
input bool  InpSmartSort    = true;        // Float active signals, touches & strongest gaps to top
input color InpBgColor      = C'22,24,32'; // Background
input color InpBorderColor  = C'70,70,90'; // Border
input color InpAccentColor  = C'86,156,255'; // Accent (header bar & active view pill)
input color InpHeaderColor  = clrGold;     // Header text
input color InpInfoColor    = clrSilver;   // Info text
input color InpPairColor    = C'226,229,237'; // Pair name
input color InpBuyColor     = clrLime;     // BUY on the last closed candle
input color InpBuyOldColor  = clrMediumSeaGreen; // BUY on an earlier candle
input color InpSellColor    = clrTomato;   // SELL on the last closed candle
input color InpSellOldColor = clrSalmon;   // SELL on an earlier candle
input color InpTouchColor   = C'245,166,35'; // touch (at the SMA, no engulfing yet)
input color InpUpColor      = C'70,140,95';  // Uptrend arrow
input color InpDownColor    = C'170,85,85';  // Downtrend arrow
input color InpDimColor     = C'105,105,120'; // No trend, not on the lists, loading
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb
input string InpTemplateCsm = "SES Chart (clean)";                   // Click: template when CSM lists the pair that way (also when FMM does)
input string InpTemplateFmm = "SES Chart (clean)";                   // Click: template when only FMM lists it
input string InpTemplate    = "SES Chart (clean)";                   // Click: template when no list has it ("" = none)
input string InpTemplateIndex = "SES Chart (clean)";                 // Click: template for an index (IMM's)

#include <IndexSessions.mqh>       // Trim, Upper, SuffixOk (broker names, as FxMomentumMatrix)
#include <ChartTemplateCheck.mqh>  // 1.57: TCK_Add / TCK_Check, a second look at charts opened from the grid

//+------------------------------------------------------------------+
//| The lists, built in (1.36): CurrencyStrengthMatrix's and          |
//| FxMomentumMatrix_H1's own math files, included unchanged, each in |
//| its own namespace (the two use the same global names, so they     |
//| can't share one). The "inputs" those files read are constants     |
//| here, equal to CSM 3.40's and FMM_H1 1.17's defaults. A change to |
//| either file changes these lists too, as it changes the           |
//| indicators'. The list rules on top are copied from               |
//| CurrencyStrengthMatrix.mq5 (ComputeScanner) and                   |
//| FxMomentumMatrix.mqh (SectionOf, Recalc's loading rule).          |
//| 1.40: also CurrencyStrengthExtra.mqh (SGD and XAU, CSM 3.00's     |
//| InpExtraCcy, on by default), unchanged, and CSM 3.00's list over  |
//| the 10 currencies. SGD / XAU never change the 8's strengths, so   |
//| the 28 pairs' lists are the same as before. 1.41-1.45 also had    |
//| ZAR and MXN (CSM 3.10); each extra is measured against the 8      |
//| alone, so removing them (1.46) changed no other pair's list.      |
//| 1.47: XAG (silver, CSM 3.20) the same way; no other list changes. |
//| 1.53: MXN again (CSM 3.30), the same way.                         |
//| 1.60: CSM InpMinRawSd 0.50 (CSM 3.40) and FMM M15+H1 (FMM 1.17).  |
//+------------------------------------------------------------------+
#define SES_EXTRA "AUDSGD,CHFSGD,EURSGD,GBPSGD,NZDSGD,SGDJPY,USDSGD,XAUUSD,XAUEUR,XAUAUD,XAGUSD,USDMXN,EURMXN"   // FxMomentumMatrix.mqh's FMM_EXTRA (= CSX's g_pairsX)
#define SES_MXN   "USDMXN,EURMXN"   // 1.54: these start alerting InpMxnStartMinutes before the London open; SesCompanion copies it

namespace SesCsm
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
   const double          InpMinRawSd      = 0.50;       // Min raw cross-currency SD before z-scoring (matches CSM 3.40)
   const int             InpSmoothPeriod  = 3;          // EMA smoothing on strength (bars)
   const string          InpSuffix        = "";         // Broker symbol suffix
   const double          InpMinSpread     = 1.0;        // Potential trade: min strength gap (strong - weak)
#include <CurrencyStrengthCore.mqh>
#include <CurrencyStrengthExtra.mqh>

   int g_list[CSX_PAIR_TOTAL];   // POTENTIAL TRADES per unified pair index (0-27 g_pairs, 28-40 g_pairsX): +1 BUY, -1 SELL, 0 not listed

   //+---------------------------------------------------------------+
   //| CurrencyStrengthMatrix 3.00's ComputeScanner + PublishList:     |
   //| every strong (> 0) vs weak (< 0) currency of the 10 with a gap  |
   //| >= InpMinSpread, as the real pair CSX_FindPair finds (2.93-     |
   //| 1.39: the 8 and FindTradablePair, the same pairs for the 28).   |
   //| Its move state, pivots and order are display only; InpScanCount |
   //| is 0 (every pair), so no cap.                                   |
   //+---------------------------------------------------------------+
   void BuildList()
     {
      ArrayInitialize(g_list, 0);
      for(int sCi = 0; sCi < CCY_ALL; sCi++)
        {
         if(!g_validAll[sCi] || g_strAll[sCi] <= 0.0)
            continue;
         for(int wCi = 0; wCi < CCY_ALL; wCi++)
           {
            if(!g_validAll[wCi] || g_strAll[wCi] >= 0.0)
               continue;
            double gap = g_strAll[sCi] - g_strAll[wCi];
            if(gap < InpMinSpread)
               continue;
            int pIdx, dir;
            if(!CSX_FindPair(g_ccyAll[sCi], g_ccyAll[wCi], pIdx, dir))
               continue;
            g_list[pIdx] = dir;
           }
        }
     }

   //+---------------------------------------------------------------+
   //| A pair's two currencies and their strengths, for the list       |
   //| check's log line (1.40: also SGD / XAU; 1.47 XAG; 1.53 MXN).    |
   //+---------------------------------------------------------------+
   string PairWhy(const string pair)
     {
      int b = CSX_CcyIndex(StringSubstr(pair, 0, 3), true);
      int q = CSX_CcyIndex(StringSubstr(pair, 3, 3), true);
      if(b < 0 || q < 0)
         return("no strengths");
      return(StringFormat("%s %+.3f, %s %+.3f, gap %.3f, min %.1f", g_ccyAll[b], g_strAll[b],
                          g_ccyAll[q], g_strAll[q], MathAbs(g_strAll[b] - g_strAll[q]), InpMinSpread));
     }
  }

namespace SesFmm
  {
   enum ENUM_IMM_TF_MODE
     {
      IMM_TF_FIXED = 0,
      IMM_TF_CHART = 1
     };
   const ENUM_IMM_TF_MODE InpTFMode        = IMM_TF_FIXED;
   const int              InpROCPeriod     = 14;          // Return lookback (bars)
   const ENUM_TIMEFRAMES  InpTimeframe     = PERIOD_M15;  // Primary timeframe (FMM 1.17)
   const bool             InpUseMTF        = true;        // Blend a confirmation timeframe
   const ENUM_TIMEFRAMES  InpConfirmTF     = PERIOD_H1;   // Confirmation timeframe (FMM 1.17)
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

//+------------------------------------------------------------------+
//| Index rows (1.42): IndexMomentumMatrix 2.10's indices and its     |
//| momentum, the same IndexMomentumCore.mqh math with IMM's defaults.|
//| They equal SesFmm's constants and timeframes (both IMM and FMM   |
//| 1.17 use M15 + H1), while MQL5 includes a file only once; ImmCalc |
//| still keeps explicit g_tfPrim / g_tfConf switching for IMM in     |
//| case their defaults ever diverge again.                           |
//+------------------------------------------------------------------+
#define SES_INDICES "US500,NAS100,US30,US2000,GER40,UK100"   // IndexMomentumMatrix's InpIndexList default (12 in 1.42-1.44, 8 in 1.45-1.55)
#define SES_OIL     "XTIUSD,XBRUSD"   // 1.50: oil, read as index rows (IndexSessions.mqh's oil entries); SesCompanion copies it
#define IMM_TF_PRIM      PERIOD_M15   // IMM's InpTimeframe
#define IMM_TF_CONF      PERIOD_H1    // IMM's InpConfirmTF
#define IMM_LOAD_TIMEOUT 60           // s, IndexMomentumMatrix.mq5's LOAD_TIMEOUT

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

//+------------------------------------------------------------------+
//| IMM's TODAY for the index rows (1.43): IndexCashTrend.mqh,       |
//| included unchanged, as IndexMomentumMatrix's TODAY column. UP =  |
//| price above the high of the cash session's first InpRangeMinutes |
//| and above the session VWAP, DOWN = below both. It reads          |
//| InpRangeMinutes from here: keep it equal to IMM's input.         |
//+------------------------------------------------------------------+
const int InpRangeMinutes = 30;       // IndexMomentumMatrix's InpRangeMinutes (TODAY's opening range)
#include <IndexCashTrend.mqh>

//--- constants
#define PREFIX        "SES_"
#define GV_PREFIX     "SES_A_"
#define GV_SCROLL     "SES_S_"
#define GV_VIEW       "SES_V_"     // 1.62: panel view mode per chart (1 = Eligible, 0 = All)
#define LOG_DIR       "SmaEngulfScanner"   // alert log folder in Common\Files (1.13)
#define LEDGER_FILE   "ledger.txt"         // Ledger's heartbeat in LOG_DIR (1.21)
#define BEAT_SECONDS  10                   // heartbeat written and ledger.txt read every N seconds
#define LEDGER_FRESH  60                   // s: Ledger counts as running while it rewrote ledger.txt this recently
#define LEDGER_LAG    30                   // s Ledger may take to read an alert before it counts as behind
#define GV_CSM        "CSM_L_"     // published by CurrencyStrengthMatrix 2.92+
#define GV_FMM        "FMMH1_L_"   // published by FxMomentumMatrix_H1 1.07+
#define GV_FXV        "FXV_"       // FXV_TODAY / FXV_TIME, published by FXVolIndex 1.01+ (1.28); FXV_UPTO, FXV_HN, FXV_H<i>, FXV_HT<i> 1.02+ (1.29)
#define FXV_HOURS     12           // FXVolIndex's strip: at most this many finished hours
#define FXV_WAIT      10           // s a busy-day signal on the hour waits for FXVolIndex to read that hour (it recalculates 5 s in)
#define LIST_STALE    30           // s: FXVolIndex's heartbeat older than this is not used (CSM / FMM's too until 1.35)
#define LIST_GRACE    60           // s a list may be gone (PC waking up, indicator reloading) before it counts as off
#define CLOSE_SECONDS 15           // scan every second in the first N seconds of each minute (1.14; 15 since 1.16, as InpAlertWithin)
#define FONT_NAME     "Consolas"
#define FONT_BOLD     "Consolas Bold"
#define MAX_RECENT    3            // 1.62: alerts shown in the Recent Alerts strip
#define MAX_PAIRS     60            // rows; 40 until 1.40; the 28 + 14 extra pairs were 42 (1.41; + 10, 38, in 1.46; + 11, 39, in 1.47; + 13, 41, since 1.53), + 12 indices (1.42), 8 in 1.45-1.55, 6 since 1.56
#define MAX_RETRIES   12
#define MAX_SHOW      10
#define D1_BARS       10           // daily bars copied for the pivot points
#define TOUCH_ATR     14           // ATR period for the touch tolerance
#define EMA_KEEP      512          // EMA filter: closed bars of InpEmaTf kept per pair (M30: 10 days)
#define PUSH_GAP      6            // s between pushes: MT5 allows at most 10 a minute
#define PUSH_MAX      255          // MT5's longest push message

//--- can MT5 send pushes (PushState)
#define PUSH_OK       0
#define PUSH_OFF      1            // "Enable Push notifications" is off in MT5's options
#define PUSH_NO_ID    2            // no MetaQuotes ID entered in MT5's options

//--- a CSM / FMM list (ListState)
#define LIST_LIVE     0
#define LIST_WAIT     1            // not live for less than LIST_GRACE: its alerts wait
#define LIST_OFF      2            // not live for LIST_GRACE or longer: alerts pause

#define LEDGER_OK     0            // Ledger is running and has the last alert (1.21)
#define LEDGER_OFF    1            // no ledger.txt from Ledger for LEDGER_FRESH s
#define LEDGER_BEHIND 2            // the last alert is LEDGER_LAG s old and Ledger doesn't have it
#define LEDGER_NEWER  3            // Ledger found a newer SmaEngulfScanner installed: MT5 must reload it

//--- trigger patterns (bits)
#define PAT_ENGULF    1
#define PAT_OUTSIDE   2

//--- cell states
#define CELL_LOADING  0            // history not loaded yet
#define CELL_NA       1            // pair not found at this broker
#define CELL_TREND    2            // no setup: the direction only
#define CELL_TOUCH    3            // direction on, price at the SMA, no trigger yet
#define CELL_SIGNAL   4            // trigger after a touch, in the direction
#define CELL_OFF      5            // 1.44: not scanned: M3 on a pair with InpM3Indices alone

// trendline break in a signal's pattern (1.24)
#define TL_NONE       0
#define TL_WEAK       1
#define TL_STRONG     2

//--- grid columns, in characters from the panel's text edge
#define COL_BIAS      8
#define COL_CSM       10
#define COL_FMM       12
#define COL_GAP       14
#define COL_TF0       20
#define TF_PITCH      8
#define CELL_CHARS    7

//--- display rows (1.62: smart-sorted view with section headers)
#define DISP_ROW      0            // symbol row (rowIdx = index in g_rows)
#define DISP_SEP      1            // section header / divider
#define DISP_MSG      2            // empty-state note

struct DispItem
  {
   int    kind;
   int    rowIdx;
   string label;
  };

struct RecentAlert
  {
   datetime timeLocal;
   int      rowIdx;
   int      tfIdx;
   string   pair;
   string   tfName;
   int      dir;
   bool     csmOk;
   bool     fmmOk;
   bool     isIndex;
   double   r2;
   double   gap;
   int      tlState;
  };

struct PairRow
  {
   string            name;      // as typed in the pair list, upper case
   string            forced;    // broker symbol forced with NAME=SYMBOL
   string            sym;       // broker symbol in use
   string            tried;     // names tried when it wasn't found
   bool              ok;        // found at this broker
   int               digits;
   double            pip;       // CandleSetups' pip: 10 points on 3 / 5 digit symbols (index rows: PatternPip, 1.48)
   int               csm;       // CSM's list: +1 buy, -1 sell, 0 not listed
   int               fmm;       // FMM's list: +1 UPTRENDS, -1 DOWNTRENDS, 0 not listed
   bool              isIndex;   // 1.42: one of IMM's indices (after the pairs)
   int               known;     // ...its IndexSessions.mqh index (KnownIndex), -1 = not a known one
   int               imm;       // ...IMM's momentum: +1 VALUE >= +0.5, -1 <= -0.5, 0 between or not live
   int               today;     // ...1.43: IMM's TODAY: +1 UP, -1 DOWN, 0 mixed, waiting, closed
   ICT_State         ct;        // ...its TODAY reading (IndexCashTrend.mqh)
   IXS_Session       ss;        // ...its cash session (IndexSessions.mqh)
   int               bias;      // daily bias now: +1 above today's PP, -1 below, 0 at it or unknown
   double            pp;        // today's PP, 0 while daily bars load
   double            r3, s3;    // today's Fibonacci R3 / S3 (DailyPivots), rounded to the digits
   bool              extHit;    // today's high has reached R3 or its low S3
   bool              emaOk;     // EMA filter (1.11): emaVal / emaTime are up to date
   int               emaN;      // values kept
   datetime          emaLast;   // open time of the newest closed bar of InpEmaTf used, 0 = none yet
   double            emaVal[EMA_KEEP];  // the EMA at the last emaN closed bars of InpEmaTf, oldest first
   datetime          emaTime[EMA_KEEP]; // their open times
   double            emaNow;    // the EMA now (the forming bar's, at the bid), 0 = unknown
   int               emaSide;   // the bid: +1 above emaNow, -1 below, 0 at it or unknown
  };

struct Cell
  {
   int               state;     // CELL_*
   int               trend;     // direction on the last closed candle (InpDirFrom): +1 BUY side, -1 SELL side, 0 none
   int               slope;     // SMA slope on the last closed candle: +1 up, -1 down, 0 flat
   double            sma;       // SMA on the last closed candle
   double            sto;       // stochastic main line on the last closed candle
   double            r2;        // signed R^2 on the last closed candle in trend's direction (1.58)
   double            outerZ;    // max outer-BB push in SD before last closed candle (1.59)
   double            emaDist;   // distance past M30 EMA in entry ATRs on last closed candle (1.59)
   int               sigDir;    // CELL_SIGNAL: +1 BUY, -1 SELL
   int               sigAge;    // candles closed since the signal candle
   datetime          sigTime;   // signal candle's open time
   int               sigKind;   // PAT_ENGULF | PAT_OUTSIDE
   double            sigSto;    // the stochastic's low (BUY) / high (SELL) in the signal's window
   double            sigStoBar; // the stochastic on the signal candle itself (1.33)
   double            sigPP;     // the signal day's PP
   double            sigClose;  // where the trigger closed in its range, % from its low (BUY) / high (SELL)
   int               sigMid;    // indecision candles between the engulfed candle and the engulfing (0-2)
   double            sigEma;    // the EMA filter's line when the signal closed, 0 = filter off
   double            sigR2;     // signed R^2 on the signal candle in sigDir's direction (1.58)
   double            sigRoom;   // room to recent swing in stop distances (1.59)
   double            sigRngAtr; // signal candle range in ATR(14) (1.59)
   double            sigOuterZ; // prior outer-BB push in SD on signal candle (1.59)
   double            sigEmaDist;// distance past M30 EMA in entry ATRs on signal candle (1.59)
   double            sigPx, sigHi, sigLo; // the signal candle's close, high and low
   int               tlState;   // trendline break in the pattern (1.24): TL_NONE / TL_WEAK / TL_STRONG
   int               tlBars;    // candles from the line's start to the break
   double            tlPast;    // % of the break candle's body past the line
   double            tlSize;    // its body / the average body of the 5 candles before
   double            tlAnchor;  // the wick tip the line starts from
   datetime          tlAnchorAt; // that candle's open time
   double            tlLine;    // the line at the break candle
   datetime          seenTime;  // the age-0 signal candle the scanner has seen closed (1.14)
   datetime          seenAt;    // local time it was first seen; the lists must be newer
  };

//--- state
ENUM_TIMEFRAMES g_tfs[];
PairRow         g_rows[];
Cell            g_cells[];               // row * g_nTf + timeframe
int             g_nRows        = 0;
int             g_nTf          = 0;
bool            g_m3Index      = false;  // 1.44: M3 is in the grid for the index rows only (InpM3Indices)
int             g_pending      = 0;
int             g_retries      = 0;
int             g_timerSeconds = 0;
datetime        g_lastScan     = 0;
bool            g_firstScan    = true;
bool            g_csmLive      = false;
bool            g_fmmLive      = false;
datetime        g_csmBeat      = 0;      // CSM's / FMM's heartbeat: local time of their last update
datetime        g_fmmBeat      = 0;
datetime        g_csmLost      = 0;      // local time CSM's list was first seen not live, 0 while live
datetime        g_fmmLost      = 0;      // the same for FMM's
datetime        g_lastRead     = 0;      // local time of the last UpdateLists
SesFmm::IMC_State g_fmmM[];              // FMM's momentum per row (1.36: the lists are built here)
bool            g_fmmPair[];             // ...the row is found and one of FMM_H1's 28 pairs
int             g_csmIdx[];              // row -> CurrencyStrengthCore's g_pairs index, -1 = not one of its 28
datetime        g_fmmInit      = 0;      // local time FMM's part started loading (its 60 s timeout)
bool            g_hasIndex     = false;  // 1.42: index rows exist
bool            g_hasOil       = false;  // 1.50: oil rows exist
bool            g_immLive      = false;  // ...IMM's momentum has loaded (IndexMomentumMatrix's rule)
datetime        g_immBeat      = 0;      // ...its heartbeat, as CSM's / FMM's
datetime        g_immLost      = 0;      // ...first seen not live, 0 while live
datetime        g_immInit      = 0;      // ...when it started loading (its 60 s timeout)
bool            g_listsInit    = false;  // InitLists ran: handles to release
bool            g_chkOn[2];              // list check (1.36): CSM's / FMM's indicator seen running
int             g_chkN[2];               // ...comparisons since g_chkSince
int             g_chkDiff[2];            // ...of those, how many had a pair that differed
int             g_chkAll[2];             // ...comparisons since start-up, and with a difference
int             g_chkAllDiff[2];
datetime        g_chkSince     = 0;      // start of the current hourly count
datetime        g_chkWarned[];           // per list and row: when a difference was last logged
bool            g_pauseShown   = false;
string          g_lastLog      = "";
struct TimedMessage { string text; datetime expires; };
TimedMessage    g_newMsgs[];
#define SES_OUTBOX "SmaEngulfScanner\\pending\\"
struct QueuedCsv { string name,line,id,receipt; datetime sent; bool durable; };
QueuedCsv g_csv[];
bool g_csvWarned=false;
TimedMessage    g_pushQueue[];           // phone messages waiting to be sent, oldest first
datetime        g_lastPush     = 0;      // local time of the last push attempt
int             g_pushState    = PUSH_OK; // PUSH_*, checked every scan while push is on
bool            g_pushWarned   = false;  // the "not set up" popup has been shown
int             g_lonOpenMin   = 420;    // when alerts start: InpLondonOpen - InpStartMinutes, minutes after midnight London time
int             g_lonCloseMin  = 900;    // when alerts end: InpLondonClose - InpStopBefore, minutes after midnight London time
int             g_nyEndMin     = 900;    // busy days (1.28): InpNyClose - InpNyStopBefore, minutes after midnight New York time
bool            g_fxvLive      = false;  // FXVolIndex's heartbeat is fresh (1.28)
double          g_fxvToday     = -1.0;   // its Today reading, -1 = none
datetime        g_fxvUpto      = 0;      // 1.29: GMT end of the last bar its readings include
int             g_fxvHn        = 0;      // ...its finished hours, newest first: how many,
double          g_fxvHour[FXV_HOURS];    // ...each one's reading (the Last 12h bar)
datetime        g_fxvHourAt[FXV_HOURS];  // ...and its start, GMT
datetime        g_started      = 0;      // Ledger link (1.21): TimeGMT() at start-up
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
string          g_installed    = "";     // ...the newest SmaEngulfScanner it found installed
string          g_bkName[];              // broker symbols, for the name scan at start-up
string          g_bkUpper[];

//--- panel and scrolling
double          g_cw           = 7.0;    // character width (px)
int             g_fontH        = 14;     // text height (px)
int             g_lineH        = 18;     // line height (px)
int             g_fsS          = 8;      // small label font size
int             g_scroll       = 0;      // first visible display slot
int             g_visible      = 0;      // display rows shown
int             g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel bounds
int             g_thumbY       = 0;
int             g_slotRow[];             // visible row slot -> index in g_rows (-1 for dividers/messages)
string          g_used[];                // object names in the current layout
bool            g_hover        = false;
long            g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;
bool            g_viewEligible = true;   // 1.62: true = Eligible/Active view, false = All
DispItem        g_disp[];                // 1.62: ordered display items for the grid
int             g_dispN        = 0;
RecentAlert     g_recent[MAX_RECENT];    // 1.62: last MAX_RECENT alerts fired this session
int             g_recentN      = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   g_m3Index = (!InpM3 && InpM3Indices && (InpIndices || InpOil));   // 1.44: dropped again below if the broker has no index
   BuildTfs(InpM3 || g_m3Index);

   if(g_nTf == 0)
     {
      Print("SmaEngulfScanner: turn on at least one timeframe.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMAPeriod < 2 || InpSlopeBars < 1 || InpTouchBars < 1 || InpTouchTolAtr < 0.0 || InpShowBars < 1 || InpShowBars > MAX_SHOW
      || InpCloseFib < 0.0 || InpCloseFib > 100.0 || InpMaxMiddle < 0 || InpMaxMiddle > 2 || PB_ClearBars < 0
      || HM_MinTrendBars < 1 || InpBandDev <= 0.0)
     {
      PrintFormat("SmaEngulfScanner: SMA period >= 2, slope and touch candles >= 1, touch tolerance >= 0, "
                  "close fib level 0 to 100, indecision candles 0 to 2, PB_ClearBars >= 0, HM_MinTrendBars >= 1, "
                  "Bollinger deviation > 0, and BUY / SELL kept for 1 to %d candles.", MAX_SHOW);
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_lonOpenMin  = ParseHHMM(InpLondonOpen);
   g_lonCloseMin = ParseHHMM(InpLondonClose);
   if(InpAlertWindow && (g_lonOpenMin < 0 || g_lonOpenMin >= 1440 || g_lonCloseMin < 0 || g_lonCloseMin >= 1440))
     {
      Print("SmaEngulfScanner: London open and London close must be times like 08:00 and 16:00.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_lonOpenMin  -= InpStartMinutes;         // 1.22: alerts start before the London open (2 hours in 1.23-1.26)
   g_lonCloseMin -= InpStopBefore;           // 1.17: no new trades in the London session's last hour
   if(InpAlertWindow && (InpStartMinutes < 0 || InpStopBefore < 0 || InpMxnStartMinutes < 0 || g_lonOpenMin < 0 || g_lonCloseMin < 0))
     {
      Print("SmaEngulfScanner: start and stop alerts 0 or more minutes before the London open and close, and not before midnight London time.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_nyEndMin = ParseHHMM(InpNyClose) - InpNyStopBefore;   // 1.28: busy days carry on to here
   if(InpAlertWindow && InpBusyDays && (ParseHHMM(InpNyClose) < 0 || ParseHHMM(InpNyClose) >= 1440 || InpNyStopBefore < 0
                                        || g_nyEndMin < 0 || InpVolAbove < 0.0))
     {
      Print("SmaEngulfScanner: the New York close must be a time like 17:00, busy-day alerts must stop 0 or more minutes "
            "before it and not before midnight New York time, and the busy level must be 0 or more.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpAlertWithin < 0)
     {
      Print("SmaEngulfScanner: alert within N seconds of the close must be 0 or more.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpEmaFilter && (InpEmaPeriod < 2 || InpEmaPeriod > 1000 || PeriodSeconds(InpEmaTf) <= 0))
     {
      Print("SmaEngulfScanner: EMA period 2 to 1000, and a valid EMA timeframe.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpTrendR2Filter && (InpTrendR2Bars < 5 || InpTrendR2Bars > 200 || InpTrendR2Min < 0.0 || InpTrendR2Min > 1.0))
     {
      Print("SmaEngulfScanner: trend straightness candles 5 to 200, and minimum R^2 0.00 to 1.00.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpFilterSwingRoom && (InpSwingRoomBars < 2 || InpSwingRoomBars > 200 || InpSwingRoomMinR < 0.0))
     {
      Print("SmaEngulfScanner: swing-room candles 2 to 200, and minimum room >= 0.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMaxTriggerFilter && InpMaxTriggerAtr <= 0.0)
     {
      Print("SmaEngulfScanner: maximum trigger candle size (ATR) must be > 0.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpFilterOuterBand && (InpOuterBandBars < 1 || InpOuterBandBars > 100 || InpOuterBandDev <= 0.0))
     {
      Print("SmaEngulfScanner: outer-band lookback 1 to 100, and deviation > 0.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpFilterEmaClear && InpEmaClearAtr < 0.0)
     {
      Print("SmaEngulfScanner: EMA clearance (ATR) must be >= 0.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpStochK < 1 || InpStochSlowing < 1 || InpStochBars < 1
      || InpStochLow < 0.0 || InpStochHigh > 100.0 || InpStochLow >= InpStochHigh
      || InpStochMid < 0.0 || InpStochMid > 100.0)
     {
      Print("SmaEngulfScanner: stochastic %K, slowing and candles >= 1, 0 <= low level < high level <= 100, middle level 0 to 100.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   // templates save chart objects: drop a stale panel copy
   ObjectsDeleteAll(0, PREFIX);
   IndicatorSetString(INDICATOR_SHORTNAME, "SmaEngulfScanner");

   LoadBrokerSymbols();
   ParseSymbols();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);
   if(g_m3Index && !g_hasIndex)                // 1.44: no index rows, so no M3 column
     {
      g_m3Index = false;
      BuildTfs(InpM3);
      if(g_nTf == 0)
        {
         Print("SmaEngulfScanner: turn on at least one timeframe (M3 on the indices only, and this broker has none of them).");
         return(INIT_PARAMETERS_INCORRECT);
        }
     }
   InitLists();

   ArrayResize(g_cells, g_nRows * g_nTf);
   for(int p = 0; p < g_nRows; p++)
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         g_cells[k].state      = CellOff(p, t) ? CELL_OFF : (g_rows[p].ok ? CELL_LOADING : CELL_NA);
         g_cells[k].trend      = 0;
         g_cells[k].slope      = 0;
         g_cells[k].sma        = 0.0;
         g_cells[k].sto        = 0.0;
         g_cells[k].sigDir     = 0;
         g_cells[k].sigAge     = 0;
         g_cells[k].sigTime    = 0;
         g_cells[k].sigKind    = 0;
         g_cells[k].sigSto     = 0.0;
         g_cells[k].sigStoBar  = 0.0;
         g_cells[k].sigPP      = 0.0;
         g_cells[k].sigClose   = 0.0;
         g_cells[k].sigMid     = 0;
         g_cells[k].sigEma     = 0.0;
         g_cells[k].sigPx      = 0.0;
         g_cells[k].sigHi      = 0.0;
         g_cells[k].sigLo      = 0.0;
         g_cells[k].seenTime   = 0;
         g_cells[k].seenAt     = 0;
        }

   // mouse events for wheel scrolling; chart scrolling is paused while over the panel
   g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
   g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
   g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
   g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   // keep the scroll position and view mode across re-initialisation
   string gv = ScrollGv();
   if(GlobalVariableCheck(gv))
      g_scroll = (int)GlobalVariableGet(gv);
   g_viewEligible = InpEligibleOnly;
   string vgv = ViewGv();
   if(GlobalVariableCheck(vgv))
      g_viewEligible = (GlobalVariableGet(vgv) > 0.5);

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
   FlushAlertLog();
   if(ArraySize(g_csv)>0) PrintFormat("SES: %d CSV alerts awaiting retry on shutdown",ArraySize(g_csv));
   ChartSetInteger(0, CHART_MOUSE_SCROLL, g_origMouseScroll);
   ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_origKeyboard);
   ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
   ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, g_origWheel);
   if(reason == REASON_REMOVE)
     {
      GlobalVariableDel(ScrollGv());
      GlobalVariableDel(ViewGv());
     }
   if(g_listsInit)
     {
      SesCsm::CS_Release();
      SesCsm::CSX_Release();
      for(int p = 0; p < ArraySize(g_fmmM); p++)
         SesFmm::IMC_Release(g_fmmM[p]);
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
   // a 1-second timer (1.14): scan every second in the first seconds of
   // each minute, when candles close, otherwise every InpRescanSeconds
   // (at most 5 s while history for some pairs is still downloading)
   FlushAlertLog();
   LinkTick();
   TCK_Check();                               // 1.57: charts opened from the grid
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
//| Row objects are named SES_r<slot>_<part>: n = pair, c / f = the  |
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

   if(id == CHARTEVENT_OBJECT_DELETE && sparam == PREFIX + "bg")
     {
      DrawPanel();                // rebuild cleanly if template swap removed bg
      return;
     }

   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == PREFIX + "btn_elig" || sparam == PREFIX + "btn_elig_t")
     {
      if(!g_viewEligible)
        {
         g_viewEligible = true;
         g_scroll = 0;
         SaveViewGv();
         DrawPanel();
        }
      return;
     }
   if(sparam == PREFIX + "btn_all" || sparam == PREFIX + "btn_all_t")
     {
      if(g_viewEligible)
        {
         g_viewEligible = false;
         g_scroll = 0;
         SaveViewGv();
         DrawPanel();
        }
      return;
     }

   string recHead = PREFIX + "rec_";
   if(StringFind(sparam, recHead) == 0)
     {
      int rus = StringFind(sparam, "_", StringLen(recHead));
      if(rus > StringLen(recHead))
        {
         int ri = (int)StringToInteger(StringSubstr(sparam, StringLen(recHead), rus - StringLen(recHead)));
         if(ri >= 0 && ri < g_recentN)
           {
            int p = g_recent[ri].rowIdx;
            int t = g_recent[ri].tfIdx;
            if(p >= 0 && p < g_nRows && g_rows[p].ok && t >= 0 && t < g_nTf)
              {
               string src = "";
               OpenChart(g_rows[p].sym, g_tfs[t], TemplateFor(p, t, src));
              }
           }
        }
      return;
     }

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

   // a timeframe cell (or its pill) opens that timeframe, the rest of the row the first one
   string part = StringSubstr(sparam, us + 1);
   int t = 0;
   if(StringSubstr(part, 0, 2) == "pt")
      t = (int)StringToInteger(StringSubstr(part, 2));
   else if(StringSubstr(part, 0, 1) == "t")
      t = (int)StringToInteger(StringSubstr(part, 1));
   if(t < 0 || t >= g_nTf)
      t = 0;
   if(CellOff(p, t))                          // 1.44: a pair's empty M3 cell opens the next timeframe
      t = (t + 1 < g_nTf) ? t + 1 : 0;
   string source = "";
   OpenChart(g_rows[p].sym, g_tfs[t], TemplateFor(p, t, source));
  }

//+------------------------------------------------------------------+
//| The template for a chart opened from pair p, timeframe t: the     |
//| template of the list the setup is on. CSM's when CSM lists the    |
//| pair in the cell's direction (also when FMM does), FMM's when     |
//| only FMM does, InpTemplate otherwise and in "All pairs" mode.     |
//| Only the lists the mode uses count. The direction is the signal's,|
//| else the cell's direction, else today's bias. source = "CSM",     |
//| "FMM" or "".                                                      |
//+------------------------------------------------------------------+
string TemplateFor(const int p, const int t, string &source)
  {
   source = "";
   if(g_rows[p].isIndex)                       // 1.42: IMM's index template
     {
      source = "IMM";
      return(InpTemplateIndex);
     }
   if(InpListSource == SRC_ALL)
      return(InpTemplate);
   int k   = p * g_nTf + t;
   int dir = g_rows[p].bias;
   if(g_cells[k].state == CELL_SIGNAL)
      dir = g_cells[k].sigDir;
   else if(g_cells[k].trend != 0)
      dir = g_cells[k].trend;
   if(dir == 0)
      return(InpTemplate);
   if(UsesCsm() && g_csmLive && g_rows[p].csm == dir)
     {
      source = "CSM";
      return(InpTemplateCsm);
     }
   if(UsesFmm() && g_fmmLive && g_rows[p].fmm == dir)
     {
      source = "FMM";
      return(InpTemplateFmm);
     }
   return(InpTemplate);
  }

//+------------------------------------------------------------------+
// "Click to open with CSM's template (regular currency pair ltf (clean))."
string ClickText(const int p, const int t)
  {
   string source = "";
   string name = Trim(TemplateFor(p, t, source));
   string whose = (source == "") ? "the default template" : source + "'s template";
   if(name == "")
      return("Click to open (no template).");
   return("Click to open with " + whose + " (" + name + ").");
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
      PrintFormat("SmaEngulfScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
      return;
     }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = TemplatePath(tplName);
   if(tpl != "")
     {
      if(!ChartApplyTemplate(chart, tpl))
         PrintFormat("SmaEngulfScanner: could not apply template %s to %s %s (error %d)", tpl, sym, TfName(tf), GetLastError());
      else
         TCK_Add(chart, tpl);                  // 1.57: its candle colours are checked once it has loaded
     }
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
//| Pairs (FxMomentumMatrix's name lookup)                            |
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
   return(UseSymbol(r, sym));
  }

//+------------------------------------------------------------------+
//| The pip the candle rules use for their tolerances (EB_ / HM_     |
//| TolerancePips, PB_ClearPips). A pair: CandleSetups' pip. An      |
//| index row (1.48): InpIndexPipPct (0.01) % of the signal candle's |
//| close, about what a pip is on the pairs (EURUSD 0.0001 on 1.16 is|
//| 0.009%, USDJPY 0.006%). Index quotes have 1 or 2 digits, so      |
//| CandleSetups' pip was one point there: the 2-pip tolerance was   |
//| 0.02 points on JPN225 at 60,000, now 12.                         |
//+------------------------------------------------------------------+
double PatternPip(const PairRow &row, const double close)
  {
   if(!row.isIndex || InpIndexPipPct <= 0.0)
      return(row.pip);
   return(MathMax(row.pip, close * InpIndexPipPct / 100.0));
  }

//+------------------------------------------------------------------+
// the row takes broker symbol sym ("" = not found): selected in Market
// Watch, its digits and CandleSetups' pip
bool UseSymbol(PairRow &r, const string sym)
  {
   if(sym == "")
      return(false);
   if(!SymbolSelect(sym, true))
     {
      PrintFormat("SmaEngulfScanner: %s found as %s but it can't be added to Market Watch (error %d)",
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
//| An index's broker name (1.42), as IndexMomentumMatrix's           |
//| ResolveRow: the name, then IndexSessions.mqh's canonical name and |
//| aliases,                                                          |
//| each with the suffix input and bare, then with any suffix the     |
//| broker uses (FTMO's .cash).                                       |
//+------------------------------------------------------------------+
bool ResolveIndexRow(PairRow &r)
  {
   string cands[];
   int nc = 0;
   AddCand(cands, nc, r.name);
   if(r.known >= 0)
     {
      AddCand(cands, nc, g_kName[r.known]);
      string a[];
      int na = StringSplit(g_kAlias[r.known], ',', a);
      for(int j = 0; j < na; j++)
         AddCand(cands, nc, a[j]);
     }
   string sfx = Trim(InpSymbolSuffix);
   string sym = "";
   for(int k = 0; k < nc && sym == ""; k++)
     {
      if(sfx != "" && TrySymbol(cands[k] + sfx, sym))
         break;
      TrySymbol(cands[k], sym);
     }
   for(int k = 0; k < nc && sym == ""; k++)
      ScanSymbol(cands[k], sym);
   r.tried = "";
   for(int k = 0; k < nc; k++)
      r.tried += (k > 0 ? ", " : "") + cands[k];
   return(UseSymbol(r, sym));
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
   r.isIndex = false;
   r.known = -1;
   r.imm = 0;
   r.today = 0;
   ICT_Reset(r.ct);
   IXS_ResetSession(r.ss);
   r.bias = 0;
   r.pp = 0.0;
   r.r3 = 0.0;
   r.s3 = 0.0;
   r.extHit = false;
   r.emaOk = false;
   r.emaN = 0;
   r.emaLast = 0;
   r.emaNow = 0.0;
   r.emaSide = 0;
  }

//+------------------------------------------------------------------+
//| InpSymbols -> rows, in alphabetical order since 1.30. Since 1.40, |
//| with InpExtraPairs, also the SGD pairs and gold (1.41-1.45 also   |
//| ZAR and MXN; 1.47 XAGUSD; 1.53 USDMXN, EURMXN again) this broker  |
//| has (SES_EXTRA, as FxMomentumMatrix 1.12 / 1.15 / 1.16:           |
//| any it lacks are left out, not shown as not found).               |
//+------------------------------------------------------------------+
void ParseSymbols()
  {
   string names[], forced[];
   bool   extra[];
   int n = 0;
   string list = InpSymbols, own[];
   int nUser = StringSplit(list, ',', own);      // entries from InpSymbols come first
   if(InpExtraPairs)
      list += "," + SES_EXTRA;
   string parts[];
   int np = StringSplit(list, ',', parts);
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
      ArrayResize(extra, n + 1);
      names[n]  = Upper(nm);
      forced[n] = fz;
      extra[n]  = (k >= nUser);                  // from SES_EXTRA
      n++;
     }
   if(n > MAX_PAIRS)
     {
      PrintFormat("SmaEngulfScanner: %d pairs listed, only the first %d are used", n, MAX_PAIRS);
      n = MAX_PAIRS;
     }

   // 1.30: rows in alphabetical order (AUDCAD .. USDJPY), whatever order the
   // input lists them in, so charts that saved the old order sort too
   if(InpSortPairs)
      for(int i = 1; i < n; i++)
        {
         string nm = names[i], fz = forced[i];
         bool   ex = extra[i];
         int    j  = i - 1;
         for(; j >= 0 && StringCompare(names[j], nm) > 0; j--)
           {
            names[j + 1]  = names[j];
            forced[j + 1] = forced[j];
            extra[j + 1]  = extra[j];
           }
         names[j + 1]  = nm;
         forced[j + 1] = fz;
         extra[j + 1]  = ex;
        }

   string lacks = "";
   g_nRows = 0;
   ArrayResize(g_rows, n);
   for(int i = 0; i < n; i++)
     {
      InitRow(g_rows[g_nRows]);
      g_rows[g_nRows].name   = names[i];
      g_rows[g_nRows].forced = forced[i];
      g_rows[g_nRows].ok     = ResolveRow(g_rows[g_nRows]);
      if(!g_rows[g_nRows].ok && extra[i])
        {
         lacks += " " + names[i];
         continue;
        }
      if(!g_rows[g_nRows].ok)
         PrintFormat("SmaEngulfScanner: %s not found at this broker (tried %s)", g_rows[g_nRows].name, g_rows[g_nRows].tried);
      g_nRows++;
     }
   ArrayResize(g_rows, g_nRows);
   if(lacks != "")
      PrintFormat("SmaEngulfScanner: extra pairs not at this broker, left out:%s", lacks);

   // 1.42: IMM's indices this broker has, after the pairs, in IMM's order;
   // 1.50: then oil, read the same way (IndexSessions.mqh's oil entries)
   g_hasIndex = false;
   g_hasOil   = false;
   string idxList = InpIndices ? SES_INDICES : "";
   if(InpOil)
      idxList += (idxList == "" ? "" : ",") + SES_OIL;
   if(idxList == "")
      return;
   string ix[];
   int    ni = StringSplit(idxList, ',', ix);
   lacks = "";
   for(int i = 0; i < ni && g_nRows < MAX_PAIRS; i++)
     {
      ArrayResize(g_rows, g_nRows + 1);
      InitRow(g_rows[g_nRows]);
      g_rows[g_nRows].name    = ix[i];
      g_rows[g_nRows].isIndex = true;
      g_rows[g_nRows].known   = KnownIndex(ix[i]);
      g_rows[g_nRows].ok      = ResolveIndexRow(g_rows[g_nRows]);
      if(!g_rows[g_nRows].ok)
        {
         lacks += " " + ix[i];
         continue;
        }
      if(g_rows[g_nRows].known >= 0)
         ParseSessSpec(g_kSess[g_rows[g_nRows].known], g_rows[g_nRows].ss);
      g_hasIndex = true;
      if(IsOilRow(g_nRows))
         g_hasOil = true;
      g_nRows++;
     }
   ArrayResize(g_rows, g_nRows);
   if(lacks != "")
      PrintFormat("SmaEngulfScanner: indices / oil not at this broker, left out:%s", lacks);
  }

//+------------------------------------------------------------------+
//| The built-in lists (1.36), set up as the indicators do: CSM's 28  |
//| pairs and ATR handles (CS_Init, as CurrencyStrengthMatrix's       |
//| OnInit), and for FMM each row's ATR on M15 and H1 (IMC_Setup, then|
//| IMC_CreateHandles' calls without the ADX / EMA its move state     |
//| uses; the list doesn't need them). FxMomentumMatrix_H1's pair     |
//| list is the same 28 pairs as CurrencyStrengthCore's g_pairs, plus |
//| (1.40) the same SGD / gold pairs (1.47: and XAGUSD; 1.53 the MXN  |
//| pairs) as                                                         |
//| CurrencyStrengthExtra's g_pairsX, so one unified index            |
//| (CSX_PairName) serves both.                                       |
//| CSX_Init as in CSM 3.00's OnInit (InpExtraCcy, InpShowScanner).   |
//+------------------------------------------------------------------+
void InitLists()
  {
   SesCsm::CS_Init(true, false);
   SesCsm::CSX_Init(true, true);
   SesFmm::IMC_Setup();
   g_fmmInit = TimeLocal();
   g_immInit = g_fmmInit;
   ArrayResize(g_fmmM, g_nRows);
   ArrayResize(g_fmmPair, g_nRows);
   ArrayResize(g_csmIdx, g_nRows);
   ArrayResize(g_chkWarned, 2 * g_nRows);
   ArrayInitialize(g_chkWarned, 0);
   ArrayInitialize(g_chkOn, false);
   ArrayInitialize(g_chkN, 0);
   ArrayInitialize(g_chkDiff, 0);
   ArrayInitialize(g_chkAll, 0);
   ArrayInitialize(g_chkAllDiff, 0);
   for(int p = 0; p < g_nRows; p++)
     {
      SesFmm::IMC_Reset(g_fmmM[p]);
      g_csmIdx[p] = -1;
      for(int i = 0; i < CSX_PAIR_TOTAL; i++)
         if(SesCsm::CSX_PairName(i) == g_rows[p].name)
            g_csmIdx[p] = i;
      g_fmmPair[p] = (g_rows[p].ok && g_csmIdx[p] >= 0);
      if(g_rows[p].isIndex && g_rows[p].ok)     // 1.42: IMM's ATR on M15 and H1
        {
         double tmp[];
         CopyClose(g_rows[p].sym, IMM_TF_PRIM, 0, SesFmm::g_roc + 2, tmp);
         CopyClose(g_rows[p].sym, IMM_TF_CONF, 0, SesFmm::g_roc + 2, tmp);
         g_fmmM[p].hAtrP = iATR(g_rows[p].sym, IMM_TF_PRIM, SesFmm::g_atrN);
         g_fmmM[p].hAtrC = iATR(g_rows[p].sym, IMM_TF_CONF, SesFmm::g_atrN);
        }
      if(!g_fmmPair[p])
         continue;
      string sym = g_rows[p].sym;
      double tmp[];
      CopyClose(sym, SesFmm::g_tfPrim, 0, SesFmm::g_roc + 2, tmp);
      if(SesFmm::g_useMTF)
         CopyClose(sym, SesFmm::g_tfConf, 0, SesFmm::g_roc + 2, tmp);
      g_fmmM[p].hAtrP = iATR(sym, SesFmm::g_tfPrim, SesFmm::g_atrN);
      if(SesFmm::g_useMTF)
         g_fmmM[p].hAtrC = iATR(sym, SesFmm::g_tfConf, SesFmm::g_atrN);
     }
   g_listsInit = true;
   g_chkSince  = TimeLocal();
  }

//+------------------------------------------------------------------+
//| The lists, built here since 1.36 (until 1.35 read from the        |
//| terminal global variables CurrencyStrengthMatrix and              |
//| FxMomentumMatrix_H1 publish, so both had to run).                 |
//| - CSM: CalculateStrength, then the list once it has stopped       |
//|   loading (CSM publishes nothing while it loads).                 |
//| - FMM: each pair's momentum, and FxMomentumMatrix.mqh's loading   |
//|   rule: every pair found has momentum on H1 and H2, or 60 s have  |
//|   passed.                                                         |
//| A live list gets this build's time as its heartbeat, so           |
//| ListsUpdatedSince still waits for the first build after a candle  |
//| was seen closed, as it waited for CSM's / FMM's first update.     |
//+------------------------------------------------------------------+
void UpdateLists()
  {
   datetime now = TimeLocal();

   SesCsm::CalculateStrength();
   SesCsm::CSX_Calculate();                      // SGD / XAU (1.40), XAG (1.47), MXN (1.53), as CSM 3.00's Recalc
   g_csmLive = !SesCsm::g_csLoading;
   if(g_csmLive)
     {
      SesCsm::BuildList();
      g_csmBeat = now;
      // 1.73/1.76: publish only valid currency strength scores for SesChart (clear invalid extras)
      int nCcy = ArraySize(SesCsm::g_ccyAll);
      for(int c = 0; c < nCcy; c++)
        {
         string gvn = "CSM_SC_" + SesCsm::g_ccyAll[c];
         if(SesCsm::g_validAll[c])
            GlobalVariableSet(gvn, SesCsm::g_strAll[c]);
         else if(GlobalVariableCheck(gvn))
            GlobalVariableDel(gvn);
        }
      GlobalVariableSet("CSM_SC_TIME", (double)now);
     }

   int found = 0, ready = 0;
   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_fmmPair[p])
         continue;
      found++;
      SesFmm::IMC_CalcMomentum(g_fmmM[p], g_rows[p].sym);
      if(g_fmmM[p].primOk && (!SesFmm::g_useMTF || g_fmmM[p].confOk))
         ready++;
     }
   bool complete = (ready >= found);
   bool timedOut = (now - g_fmmInit >= FMM_LOAD_TIMEOUT);
   g_fmmLive = !(found > 0 && (ready == 0 || (!complete && !timedOut)));
   if(g_fmmLive)
      g_fmmBeat = now;

   // 1.42: IMM's momentum for the index rows, with IndexMomentumMatrix's
   // loading rule (every index found has M15 and H1 momentum, or 60 s)
   int iFound = 0, iReady = 0;
   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].isIndex || !g_rows[p].ok)
         continue;
      iFound++;
      ImmCalc(p);
      if(g_fmmM[p].primOk && g_fmmM[p].confOk)
         iReady++;
     }
   bool iTimedOut = (now - g_immInit >= IMM_LOAD_TIMEOUT);
   g_immLive = !(iFound > 0 && (iReady == 0 || (iReady < iFound && !iTimedOut)));
   if(g_immLive)
      g_immBeat = now;

   // 1.43: IMM's TODAY for the index rows, as IndexMomentumMatrix's Recalc:
   // the session (open and quoting), then IndexCashTrend's reading
   if(g_hasIndex)
     {
      g_now = TimeTradeServer();
      UpdateServerOffset();
      for(int p = 0; p < g_nRows; p++)
        {
         if(!g_rows[p].isIndex || !g_rows[p].ok)
            continue;
         UpdateSession(g_rows[p].ss, g_rows[p].sym);
         ICT_Update(g_rows[p].ct, g_rows[p].sym, g_rows[p].ss);
        }
     }

   for(int p = 0; p < g_nRows; p++)
     {
      g_rows[p].csm = (g_csmLive && g_csmIdx[p] >= 0) ? SesCsm::g_list[g_csmIdx[p]] : 0;
      g_rows[p].fmm = g_fmmLive ? SesFmm::ListOf(g_fmmPair[p], g_fmmM[p]) : 0;
      g_rows[p].imm = (g_immLive && g_rows[p].isIndex) ? SesFmm::ListOf(g_rows[p].ok, g_fmmM[p]) : 0;
      g_rows[p].today = (g_rows[p].isIndex && g_rows[p].ct.state == ICT_OK) ? g_rows[p].ct.dir : 0;
     }

   // when each list was first seen not built; a gap in our own scanning (PC
   // asleep, terminal frozen) starts its grace again
   int  maxGap = MathMax(LIST_GRACE, 3 * MathMax(2, InpRescanSeconds));
   bool gap    = (g_lastRead > 0 && now - g_lastRead > maxGap);
   g_csmLost = g_csmLive ? 0 : ((g_csmLost > 0 && !gap) ? g_csmLost : now);
   g_fmmLost = g_fmmLive ? 0 : ((g_fmmLost > 0 && !gap) ? g_fmmLost : now);
   g_immLost = g_immLive ? 0 : ((g_immLost > 0 && !gap) ? g_immLost : now);
   g_lastRead = now;

   CheckLists(now);

   // FXVolIndex's Today (1.28): FXV_TODAY, with the same heartbeat rule;
   // since 1.29 also its finished hours and how far its bars go
   datetime fxvBeat = ListBeat(GV_FXV);
   g_fxvLive  = (fxvBeat > 0 && now - fxvBeat <= LIST_STALE);
   g_fxvToday = g_fxvLive ? GvOr(GV_FXV + "TODAY", -1.0) : -1.0;
   g_fxvUpto  = g_fxvLive ? (datetime)GvOr(GV_FXV + "UPTO", 0.0) : 0;
   g_fxvHn    = g_fxvLive ? MathMax(0, MathMin(FXV_HOURS, (int)GvOr(GV_FXV + "HN", 0.0))) : 0;
   for(int i = 0; i < g_fxvHn; i++)
     {
      g_fxvHour[i]   = GvOr(GV_FXV + "H" + IntegerToString(i), -1.0);
      g_fxvHourAt[i] = (datetime)GvOr(GV_FXV + "HT" + IntegerToString(i), 0.0);
     }
  }

//+------------------------------------------------------------------+
//| IMM's momentum for index row p (1.42): IndexMomentumCore's        |
//| IMC_CalcMomentum through SesFmm, with explicit IMM timeframes     |
//| M15 + H1 (matching FMM 1.17 since 1.60). The row's ATR handles    |
//| are on M15 / H1 (InitLists).                                      |
//+------------------------------------------------------------------+
void ImmCalc(const int p)
  {
   ENUM_TIMEFRAMES prim = SesFmm::g_tfPrim, conf = SesFmm::g_tfConf;
   SesFmm::g_tfPrim = IMM_TF_PRIM;
   SesFmm::g_tfConf = IMM_TF_CONF;
   SesFmm::IMC_CalcMomentum(g_fmmM[p], g_rows[p].sym);
   SesFmm::g_tfPrim = prim;
   SesFmm::g_tfConf = conf;
  }

//+------------------------------------------------------------------+
//| InpListCheck (1.36): while CurrencyStrengthMatrix /               |
//| FxMomentumMatrix_H1 still run in this terminal, compare the lists |
//| they publish (CSM_L_*, FMMH1_L_*) with the built-in ones, when    |
//| both were worked out in the same second. A difference goes to the |
//| Experts log with the numbers behind it, once a pair per 10        |
//| minutes; a count goes there every hour. Both use the forming H1   |
//| bar, so a value right at the line can differ when a tick comes    |
//| between the two.                                                  |
//+------------------------------------------------------------------+
void CheckLists(const datetime now)
  {
   if(!InpListCheck)
      return;
   for(int src = 0; src < 2; src++)
     {
      string prefix = (src == 0) ? GV_CSM : GV_FMM;
      string who    = (src == 0) ? "CurrencyStrengthMatrix" : "FxMomentumMatrix_H1";
      bool   live   = (src == 0) ? g_csmLive : g_fmmLive;
      if(!live || ListBeat(prefix) != now)
         continue;
      if(!g_chkOn[src])
        {
         g_chkOn[src] = true;
         PrintFormat("SmaEngulfScanner: %s runs in this terminal too: checking the built-in %s list against it",
                     who, src == 0 ? "CSM" : "FMM");
        }
      bool differs = false;
      for(int p = 0; p < g_nRows; p++)
        {
         if(g_csmIdx[p] < 0 || !GlobalVariableCheck(prefix + g_rows[p].name))
            continue;                            // 1.40: an older CSM / FMM publishes no SGD / gold pairs (1.47: no XAGUSD; 1.53: no MXN pairs)
         int theirs = ListValue(prefix, g_rows[p].name);
         int ours   = (src == 0) ? g_rows[p].csm : g_rows[p].fmm;
         if(theirs == ours)
            continue;
         differs = true;
         int w = src * g_nRows + p;
         if(now - g_chkWarned[w] < 600)
            continue;
         g_chkWarned[w] = now;
         string why;
         if(src == 0)
            why = SesCsm::PairWhy(SesCsm::CSX_PairName(g_csmIdx[p]));
         else
            why = g_fmmM[p].primOk ? StringFormat("VALUE %+.3f, line %.1f", g_fmmM[p].value, SesFmm::InpMinValue)
                                   : "no momentum yet";
         PrintFormat("SmaEngulfScanner: list check: %s %s list built-in %+d, %s %+d (%s)",
                     g_rows[p].name, src == 0 ? "CSM" : "FMM", ours, who, theirs, why);
        }
      g_chkN[src]++;
      g_chkAll[src]++;
      if(differs)
        {
         g_chkDiff[src]++;
         g_chkAllDiff[src]++;
        }
     }
   if(now - g_chkSince >= 3600)
     {
      if(g_chkN[0] + g_chkN[1] > 0)
         PrintFormat("SmaEngulfScanner: list check, last hour: CSM %d comparisons, %d with a difference; FMM %d, %d",
                     g_chkN[0], g_chkDiff[0], g_chkN[1], g_chkDiff[1]);
      ArrayInitialize(g_chkN, 0);
      ArrayInitialize(g_chkDiff, 0);
      g_chkSince = now;
     }
  }

//+------------------------------------------------------------------+
// " List check: CSM 1200 comparisons, none differed; FMM not running."
string CheckText()
  {
   if(!InpListCheck)
      return("");
   string s = " Check against the indicators since start-up:";
   for(int src = 0; src < 2; src++)
     {
      string who = (src == 0) ? "CSM" : "FMM";
      if(!g_chkOn[src])
         s += StringFormat(" %s not running here, nothing to compare%s", who, src == 0 ? ";" : ".");
      else
         s += StringFormat(" %s %d comparisons, %s%s", who, g_chkAll[src],
                           g_chkAllDiff[src] == 0 ? "none differed" : IntegerToString(g_chkAllDiff[src]) + " differed (Experts log)",
                           src == 0 ? ";" : ".");
     }
   return(s);
  }

//+------------------------------------------------------------------+
// a terminal global variable, or `none` if it doesn't exist
double GvOr(const string name, const double none)
  {
   return(GlobalVariableCheck(name) ? GlobalVariableGet(name) : none);
  }

//+------------------------------------------------------------------+
// the first of FXVolIndex's finished hours starting at `from` (GMT) or
// later whose reading is InpVolAbove or less, 0 = none (1.29). The
// hours come newest first, so the last one found is the earliest.
datetime QuietHourSince(const datetime from)
  {
   datetime first = 0;
   for(int i = 0; i < g_fxvHn; i++)
      if(g_fxvHourAt[i] >= from && g_fxvHour[i] >= 0.0 && g_fxvHour[i] <= InpVolAbove)
         first = g_fxvHourAt[i];
   return(first);
  }

//+------------------------------------------------------------------+
// busy day (1.28): FXVolIndex is live and its Today is above InpVolAbove,
// and (1.29) no finished hour since `from` (the London part's end) read
// InpVolAbove or less
bool VolBusy(const datetime from)
  {
   return(g_fxvLive && g_fxvToday >= 0.0 && g_fxvToday > InpVolAbove && QuietHourSince(from) == 0);
  }

//+------------------------------------------------------------------+
// FXVolIndex's figures for the info tooltip (1.29): Today and, in the
// busy-day part, the finished hours since it began (PC clock)
string VolTip()
  {
   if(g_fxvToday < 0.0)
      return("; it has no reading yet.");
   string   s   = StringFormat("; Today now %.2f", g_fxvToday);
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e) || now < c)
      return(s + ".");
   string hrs = "";
   for(int i = g_fxvHn - 1; i >= 0; i--)                // oldest first
      if(g_fxvHourAt[i] >= c && g_fxvHour[i] >= 0.0)
         hrs += (hrs == "" ? "" : ", ") + TimeToString(PcTime(g_fxvHourAt[i]), TIME_MINUTES) + " " + DoubleToString(g_fxvHour[i], 2);
   datetime q = QuietHourSince(c);
   return(s + (hrs == "" ? "" : "; hours since, by their start: " + hrs)
          + (q > 0 ? StringFormat("; the %s hour read %.2f or less, so they're off for today.",
                                  TimeToString(PcTime(q), TIME_MINUTES), InpVolAbove) : "."));
  }

//+------------------------------------------------------------------+
// a signal whose candle closed at server time `closeSrv` may be decided
// (1.29): in the busy-day part, once FXVolIndex has read the bars up to
// the hour its candle closed in, so an hour that just ended counts; it
// recalculates 5 s into a bar. After FXV_WAIT s it goes ahead anyway.
// Anywhere else at once.
bool VolCaughtUp(const datetime closeSrv)
  {
   if(!InpAlertWindow || !InpBusyDays || !g_fxvLive)
      return(true);
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e) || now < c)
      return(true);
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   off = (long)(MathRound(off / 900.0) * 900);          // the server's offset from GMT, whole quarter hours
   long closeGmt = (long)closeSrv - off;
   return((long)g_fxvUpto >= closeGmt - closeGmt % 3600 || (long)now - closeGmt > FXV_WAIT);
  }

//+------------------------------------------------------------------+
// LIST_LIVE / LIST_WAIT / LIST_OFF (1.10): a list that stops updating
// gets LIST_GRACE to come back before it counts as off. Since 1.36 a
// list is not live only while its data loads (UpdateLists)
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
int ImmState()
  {
   return(ListState(g_immLive, g_immLost));
  }

//+------------------------------------------------------------------+
// the lists line's word for a built-in list (1.37; live / wait / off
// until 1.36, from when the lists came from the indicators)
string StateText(const int st)
  {
   return(st == LIST_LIVE ? "ready" : (st == LIST_WAIT ? "loading" : "off"));
  }

//+------------------------------------------------------------------+
// a list's heartbeat: the local time it was last updated, 0 = none
datetime ListBeat(const string prefix)
  {
   string gv = prefix + "TIME";
   if(!GlobalVariableCheck(gv))
      return(0);
   return((datetime)GlobalVariableGet(gv));
  }

//+------------------------------------------------------------------+
// the live lists the mode uses were updated after t (1.14): a signal
// waits for CSM's / FMM's first update after its candle was seen
// closed, so a list that changes as the candle closes (a new H1 bar on
// the hour) is the new one. Since 1.36 that update is the next scan's
// build (UpdateLists), a second later in the first seconds of a minute
bool ListsUpdatedSince(const datetime t)
  {
   if(UsesCsm() && g_csmLive && g_csmBeat <= t)
      return(false);
   if(UsesFmm() && g_fmmLive && g_fmmBeat <= t)
      return(false);
   if(g_hasIndex && g_immLive && g_immBeat <= t)     // 1.42: IMM's, for the index rows
      return(false);
   return(true);
  }

//+------------------------------------------------------------------+
int ListValue(const string prefix, const string name)
  {
   string gv = prefix + name;
   if(!GlobalVariableCheck(gv))
      return(0);
   double v = GlobalVariableGet(gv);
   return(v > 0.5 ? 1 : (v < -0.5 ? -1 : 0));
  }

//+------------------------------------------------------------------+
bool UsesCsm()
  {
   return(InpListSource == SRC_CSM || InpListSource == SRC_EITHER || InpListSource == SRC_BOTH);
  }

//+------------------------------------------------------------------+
bool UsesFmm()
  {
   return(InpListSource == SRC_FMM || InpListSource == SRC_EITHER || InpListSource == SRC_BOTH);
  }

//+------------------------------------------------------------------+
// a BUY (dir +1) / SELL (dir -1) on this pair may alert; an index (1.42)
// when IMM's momentum points that way, whatever the CSM / FMM mode, and
// (1.43) IMM's TODAY too: UP for a BUY, DOWN for a SELL
bool Allowed(const int p, const int dir)
  {
   if(g_rows[p].isIndex)
      return(InpListSource == SRC_ALL || (g_immLive && g_rows[p].imm == dir && g_rows[p].today == dir));
   bool c = g_csmLive && g_rows[p].csm == dir;
   bool f = g_fmmLive && g_rows[p].fmm == dir;
   switch(InpListSource)
     {
      case SRC_CSM:    return(c);
      case SRC_FMM:    return(f);
      case SRC_EITHER: return(c || f);
      case SRC_BOTH:   return(c && f);
      default:         return(true);
     }
  }

//+------------------------------------------------------------------+
// 1.63: eligible right now in direction dir: on the list, today hasn't
// hit R3 / S3 (InpPivotStop), and price is on the trade side of the
// M30 EMA (InpEmaFilter)
bool EligibleDir(const int p, const int dir)
  {
   if(!g_rows[p].ok || !Allowed(p, dir))
      return(false);
   if(InpPivotStop && g_rows[p].extHit)
      return(false);
   if(InpEmaFilter && g_rows[p].emaOk && g_rows[p].emaNow > 0.0 && g_rows[p].emaSide != dir)
      return(false);
   return(true);
  }

//+------------------------------------------------------------------+
// the mode has no list to go by: what it needs is off (Either: both), not
// just waiting for an update
bool ListsPaused()
  {
   bool c = (CsmState() == LIST_OFF);
   bool f = (FmmState() == LIST_OFF);
   switch(InpListSource)
     {
      case SRC_CSM:    return(c);
      case SRC_FMM:    return(f);
      case SRC_EITHER: return(c && f);
      case SRC_BOTH:   return(c || f);
      default:         return(false);
     }
  }

//+------------------------------------------------------------------+
string ModeText()
  {
   switch(InpListSource)
     {
      case SRC_CSM:    return("CSM list");
      case SRC_FMM:    return("FMM list");
      case SRC_EITHER: return("CSM or FMM list");
      case SRC_BOTH:   return("CSM and FMM lists");
      default:         return("all pairs");
     }
  }

//+------------------------------------------------------------------+
// the lists the mode needs that aren't built yet, e.g. "FMM list" (1.36;
// the indicators' names until 1.35)
string MissingText()
  {
   bool c = UsesCsm() && !g_csmLive;
   bool f = UsesFmm() && !g_fmmLive;
   if(c && f)
      return("CSM and FMM lists");
   return(c ? "CSM list" : (f ? "FMM list" : ""));
  }

//+------------------------------------------------------------------+
//| Alert window (1.08): since 1.22 from InpStartMinutes (60; 120 in  |
//| 1.23-1.26) minutes before the London open to InpStopBefore        |
//| (60, 1.17) minutes before the London close, in London time with   |
//| its daylight saving                                               |
//| (IndexSessions' ZoneOffsetSec: GMT+0 / +1). 1.08-1.21 opened at   |
//| the Tokyo open. Worked out in GMT from this PC's clock, so the    |
//| broker's own DST change doesn't move it. The window of date `day` |
//| in GMT: [day + start - London offset, day + end - London offset), |
//| a day longer if the end comes first. Monday to Friday only        |
//| (1.10): `day` is also the window's date in London.                |
//| Busy days (1.28): [c, e) is open too while VolBusy(). e is        |
//| InpNyClose - InpNyStopBefore in New York time with its daylight   |
//| saving (15:00 New York, 19:00 / 20:00 GMT); e = c when it's off   |
//| or the New York end comes first.                                  |
//+------------------------------------------------------------------+
void WindowOn(const datetime day, datetime &o, datetime &c, datetime &e)
  {
   o = (datetime)((long)day + g_lonOpenMin * 60 - ZoneOffsetSec(Z_LON, day));
   c = (datetime)((long)day + g_lonCloseMin * 60 - ZoneOffsetSec(Z_LON, day));
   if(c <= o)
      c += 86400;
   e = c;
   if(InpBusyDays)
     {
      datetime ny = (datetime)((long)day + g_nyEndMin * 60 - ZoneOffsetSec(Z_NY, day));
      if(ny > c)
         e = ny;
     }
  }

//+------------------------------------------------------------------+
// GMT date `day` has a window: Monday to Friday (1.10), Tuesday to Friday with InpMondays off (1.25)
bool WindowDay(const datetime day)
  {
   MqlDateTime dt;
   TimeToStruct(day, dt);
   return(dt.day_of_week >= (InpMondays ? 1 : 2) && dt.day_of_week <= 5);
  }

//+------------------------------------------------------------------+
// Mondays are off and it is Monday in London now (1.25): also with InpAlertWindow off
bool MondayOff()
  {
   if(InpMondays)
      return(false);
   datetime    now = TimeGMT();
   MqlDateTime dt;
   TimeToStruct((datetime)((long)now + ZoneOffsetSec(Z_LON, DayStart(now))), dt);
   return(dt.day_of_week == 1);
  }

//+------------------------------------------------------------------+
// the window open at `now` (o <= now < e, its busy-day part included),
// or else the next one; false if none in the next week. Windows never
// overlap, so the first one still open at `now` is it.
bool NextWindow(const datetime now, datetime &o, datetime &c, datetime &e)
  {
   for(int k = -1; k <= 8; k++)
     {
      datetime day = DayStart(now) + k * 86400;
      if(!WindowDay(day))
         continue;
      WindowOn(day, o, c, e);
      if(e > now)
         return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
// alerts may go out now (with InpAlertWindow off: always, except on a
// Monday that is off); in the busy-day part only while VolBusy() (1.28)
bool InAlertWindow()
  {
   if(!InpAlertWindow)
      return(!MondayOff());
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e) || now < o)
      return(false);
   return(now < c || VolBusy(c));
  }

//+------------------------------------------------------------------+
// row p may alert now (1.42): a pair in the alert window (InAlertWindow;
// 1.54: USDMXN / EURMXN from InpMxnStartMinutes before the London open);
// an index, with InpIndexCashOnly, in its cash session, not on a Monday
// that is off
bool RowAlertWindow(const int p)
  {
   if(!g_rows[p].isIndex || !InpIndexCashOnly || !g_rows[p].ss.hasSess)
      return(InAlertWindow() && (!IsMxnRow(p) || MxnStarted()));
   return(!MondayOff() && CashOpen(p));
  }

//+------------------------------------------------------------------+
// 1.55: a pair's signal candle that closed at the alert window's end
// (15:00 London) is only checked a second later, after the window. It
// still alerts within InpAlertWithin (15 s; 15 when that is 0) of its
// close, as a candle closing a minute earlier would. closeSrv is the
// candle's close in server time. Index rows keep their cash session.
bool ClosedAtWindowEnd(const int p, const datetime closeSrv)
  {
   if(!InpAlertWindow || (g_rows[p].isIndex && InpIndexCashOnly && g_rows[p].ss.hasSess))
      return(false);
   int within = (InpAlertWithin > 0) ? InpAlertWithin : 15;
   if(TimeTradeServer() - closeSrv > within)
      return(false);
   UpdateServerOffset();
   datetime closeGmt = (datetime)((long)closeSrv - g_srvOff), o, c, e;
   if(!NextWindow(closeGmt - 1, o, c, e))      // the window still open a second before the close
      return(false);
   return(closeGmt - 1 >= o && closeGmt <= c && (!IsMxnRow(p) || closeGmt >= MxnStart(o)));  // the candle closed in it, at its end at the latest
  }

//+------------------------------------------------------------------+
// index row p's cash session is open now (1.42): IndexSessions.mqh's
// LastSession, in exchange time with its daylight saving, weekdays only
bool CashOpen(const int p)
  {
   UpdateServerOffset();
   g_now = TimeTradeServer();
   datetime o, c;
   if(!LastSession(g_rows[p].ss, g_now, o, c))
      return(false);
   return(g_now >= o && g_now < c);
  }

//+------------------------------------------------------------------+
// "cash session NY 09:30-16:00, open till 23:00 local" (1.42)
string CashText(const int p)
  {
   if(!g_rows[p].ss.hasSess)
      return("no cash session known, so the pairs' alert hours");
   UpdateServerOffset();
   g_now = TimeTradeServer();
   datetime o, c;
   string s = (IsOilRow(p) ? "session " : "cash session ") + SessText(g_rows[p].ss);   // 1.50: oil's isn't a cash session
   if(LastSession(g_rows[p].ss, g_now, o, c) && g_now >= o && g_now < c)
      return(s + ", open till " + TimeToString(PcTime((datetime)((long)c - g_srvOff)), TIME_MINUTES) + " local");
   if(NextSession(g_rows[p].ss, g_now, o, c))
      return(s + ", closed; opens " + CandleTime(PcTime((datetime)((long)o - g_srvOff))) + " local");
   return(s + ", closed");
  }

//+------------------------------------------------------------------+
// row p is USDMXN or EURMXN (1.54, SES_MXN)
bool IsMxnRow(const int p)
  {
   return(!g_rows[p].isIndex && StringFind("," + SES_MXN + ",", "," + g_rows[p].name + ",") >= 0);
  }

//+------------------------------------------------------------------+
// the broker has USDMXN or EURMXN rows (1.54)
bool HasMxnRows()
  {
   for(int p = 0; p < g_nRows; p++)
      if(g_rows[p].ok && IsMxnRow(p))
         return(true);
   return(false);
  }

//+------------------------------------------------------------------+
// the MXN pairs' part of today's window has begun (1.54): the window's
// start moved from InpStartMinutes to InpMxnStartMinutes before the
// London open (never earlier than the window itself). Call it inside
// the window; with the window off, always.
bool MxnStarted()
  {
   if(!InpAlertWindow)
      return(true);
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e))
      return(false);
   return(now >= MxnStart(o));
  }

datetime MxnStart(const datetime windowOpen)
  {
   int late = InpStartMinutes - InpMxnStartMinutes;
   return((datetime)((long)windowOpen + (long)(late > 0 ? late : 0) * 60));
  }

//+------------------------------------------------------------------+
// "the London open (08:00 London)" / "30 min before the London open": when the MXN pairs' alerts start (1.54)
string MxnStartText()
  {
   return((InpMxnStartMinutes > 0 ? StringFormat("%d min before ", InpMxnStartMinutes) : "") + "the London open ("
          + InpLondonOpen + " London)");
  }

//+------------------------------------------------------------------+
// row p is one of the oil rows (1.50, SES_OIL)
bool IsOilRow(const int p)
  {
   return(g_rows[p].isIndex && StringFind("," + SES_OIL + ",", "," + g_rows[p].name + ",") >= 0);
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
// the current or next window on this PC's clock, e.g. "now Tue
// 11:00-19:00, on busy days to 00:00"
string WindowText()
  {
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e))
      return("none in the next week");
   return((now >= o ? "now " : "next ") + CandleTime(PcTime(o)) + "-" + TimeToString(PcTime(c), TIME_MINUTES)
          + (e > c ? ", on busy days to " + TimeToString(PcTime(e), TIME_MINUTES) : ""));
  }

//+------------------------------------------------------------------+
// "quiet till 11:00" (PC clock), with the day when it is more than a
// day off: after Friday's window "quiet till Mon 11:00" ("Tue" with
// InpMondays off, and all through a Monday that is off)
string QuietTill(const datetime now, const datetime o)
  {
   return("quiet till " + (o - now > 86400 || MondayOff() ? CandleTime(PcTime(o)) : TimeToString(PcTime(o), TIME_MINUTES)));
  }

//+------------------------------------------------------------------+
// the info line's window state, PC clock:
// - inside the window: "alerts till 19:00 (busy: 00:00)", or "(no FXVolIndex)"
// - after it, on a busy day (1.28): "busy day: alerts till 00:00"
// - after it, on any other day: "not busy: quiet till 11:00", or
//   "no FXVolIndex: ..." / "no vol reading: ..."; "cooled off: ..."
//   once an hour since read at or below the level (1.29)
// - outside: "quiet till 11:00"
string WindowState()
  {
   datetime now = TimeGMT(), o, c, e;
   if(!NextWindow(now, o, c, e))
      return("quiet");
   if(now < o)
      return(QuietTill(now, o));
   if(now < c)
      return("alerts till " + TimeToString(PcTime(c), TIME_MINUTES)
             + (e > c ? (g_fxvLive ? " (busy: " + TimeToString(PcTime(e), TIME_MINUTES) + ")" : " (no FXVolIndex)") : ""));
   if(VolBusy(c))
      return("busy day: alerts till " + TimeToString(PcTime(e), TIME_MINUTES));
   string why = !g_fxvLive ? "no FXVolIndex" : (g_fxvToday < 0.0 ? "no vol reading"
                : (QuietHourSince(c) > 0 ? "cooled off" : "not busy"));
   datetime o2, c2, e2;
   if(!NextWindow(e, o2, c2, e2))
      return(why + ": quiet");
   return(why + ": " + QuietTill(now, o2));
  }

//+------------------------------------------------------------------+
// one popup (and push) when list mode has no list left, one when it's back;
// silent on a Monday that is off (1.25): a state that lasts is told on Tuesday
void CheckPause()
  {
   if(InpListSource == SRC_ALL || (!InpAlerts && !InpPush) || MondayOff())
      return;
   bool paused = ListsPaused();
   if(paused && !g_pauseShown)
     {
      g_pauseShown = true;
      if(InpAlerts)
         Alert("SMA engulf: alerts paused, no ", MissingText(),
               " yet (its H1 / H4 / H2 bars haven't loaded after a minute)");
      if(InpPush && InAlertWindow())
         QueuePush("alerts paused, no " + MissingText() + " yet");
     }
   else if(!paused && g_pauseShown)
     {
      g_pauseShown = false;
      if(InpAlerts)
         Alert("SMA engulf: alerts resumed (", ModeText(), ")");
      if(InpPush && InAlertWindow())
         QueuePush("alerts resumed (" + ModeText() + ")");
     }
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void InvalidateCell(Cell &c)
  {
   ZeroMemory(c);
   c.state = CELL_LOADING;
  }

void Scan()
  {
   ArrayResize(g_newMsgs, 0);
   g_pending = 0;
   UpdateLists();

   int      need = BarsNeeded();
   MqlRates r[], d1[];
   ArraySetAsSeries(r, false);
   ArraySetAsSeries(d1, false);

   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].ok)
         continue;

      // daily bars for the pivot points; d1[nd-1] is today
      int nd = CopyRates(g_rows[p].sym, PERIOD_D1, 0, D1_BARS, d1);
      g_rows[p].pp     = 0.0;
      g_rows[p].bias   = 0;
      g_rows[p].extHit = false;
      g_rows[p].emaOk = false;
      g_rows[p].emaNow = 0.0;
      g_rows[p].emaSide = 0;
      if(nd >= 2)
        {
         g_rows[p].pp = DayPP(d1[nd - 2]);
         double bid   = SymbolInfoDouble(g_rows[p].sym, SYMBOL_BID);
         g_rows[p].bias = (bid > g_rows[p].pp) ? 1 : (bid < g_rows[p].pp ? -1 : 0);
         DayR3S3(d1[nd - 2], g_rows[p].digits, g_rows[p].r3, g_rows[p].s3);
         g_rows[p].extHit = d1[nd - 1].high >= g_rows[p].r3 || d1[nd - 1].low <= g_rows[p].s3;
        }
      else
        {
         nd = 0;
         if(InpDirFrom != DIR_SMA || InpPivotStop)
           {
            for(int t = 0; t < g_nTf; t++)
               if(!CellOff(p,t)) InvalidateCell(g_cells[p*g_nTf+t]);
            g_pending++;     // no daily bars yet: no direction, retried on the next timer
            continue;
           }
        }

      // the EMA filter's line (1.11); while its bars load, no signals on this pair
      g_rows[p].emaOk   = !InpEmaFilter || UpdateEma(g_rows[p]);
      g_rows[p].emaNow  = 0.0;
      g_rows[p].emaSide = 0;
      if(!g_rows[p].emaOk)
         g_pending++;
      else if(InpEmaFilter)
        {
         double bid = SymbolInfoDouble(g_rows[p].sym, SYMBOL_BID);
         if(bid > 0.0 && EmaAt(g_rows[p], TimeTradeServer(), bid, g_rows[p].emaNow))
            g_rows[p].emaSide = (bid > g_rows[p].emaNow) ? 1 : (bid < g_rows[p].emaNow ? -1 : 0);
        }

      for(int t = 0; t < g_nTf; t++)
        {
         if(CellOff(p, t))                     // 1.44: M3 on a pair with "M3 on the indices only"
            continue;
         // shift 0 (forming) back to the oldest bar the SMA needs; r[need-1] is the forming candle
         if(!g_rows[p].emaOk || CopyRates(g_rows[p].sym, g_tfs[t], 0, need, r) != need)
           {
            InvalidateCell(g_cells[p*g_nTf+t]);
            g_pending++;     // history not ready yet, retried on the next timer
            continue;
           }

         int k = p * g_nTf + t;
         EvalCell(g_rows[p], g_tfs[t], r, need, d1, nd, g_cells[k]);
         if(g_cells[k].state == CELL_SIGNAL && g_cells[k].sigAge == 0)
           {
            if(g_cells[k].seenTime != g_cells[k].sigTime)
              {
               g_cells[k].seenTime = g_cells[k].sigTime;
               g_cells[k].seenAt   = TimeLocal();
              }
            // once CSM / FMM have updated after the close (1.14), and on busy days
            // FXVolIndex has read the hour it closed in (1.29): alert it if the
            // lists allow it, and log the alert (1.20: alerts only)
            if(ListsUpdatedSince(g_cells[k].seenAt) && VolCaughtUp(g_cells[k].sigTime + PeriodSeconds(g_tfs[t]))
               && Notifies(p, g_cells[k])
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
//| Bars per pair / timeframe: the oldest signal candle checked       |
//| (shift InpShowBars) needs the SMA InpSlopeBars and InpTouchBars-1 |
//| candles further back, and each SMA needs InpMAPeriod closes; the  |
//| stochastic InpStochBars-1 candles back, InpStochK + InpStochSlowing|
//| - 1 bars each; the touch tolerance's ATR TOUCH_ATR + 1 bars each.  |
//| The touch and stochastic windows stretch to the longest pattern   |
//| (InpMaxMiddle + 2 candles), and its oldest indecision candle looks |
//| back PB_ClearBars / HM_MinTrendBars candles.                      |
//+------------------------------------------------------------------+
int BarsNeeded()
  {
   int pat   = InpMaxMiddle + 2;
   int touch = MathMax(InpTouchBars, pat);
   int sma   = InpShowBars + MathMax(InpSlopeBars, touch - 1) + InpMAPeriod;
   int sto   = InpShowBars + MathMax(InpStochBars, pat) + InpStochK + InpStochSlowing - 2;
   int atr   = InpShowBars + touch + TOUCH_ATR;
   int ind   = InpShowBars + InpMaxMiddle + MathMax(PB_ClearBars, HM_MinTrendBars) + 2;
   int tl    = InpShowBars + InpMaxMiddle + InpTlMaxBars + 3;   // 1.24: the line's start and the 2 candles before it
   int r2    = InpTrendR2Filter ? (InpShowBars + InpTrendR2Bars + 1) : 0;
   int sw    = InpFilterSwingRoom ? (InpShowBars + InpSwingRoomBars + 1) : 0;
   int bb    = InpFilterOuterBand ? (InpShowBars + InpOuterBandBars + InpMAPeriod) : 0;
   return(MathMax(MathMax(MathMax(sma, sto), MathMax(atr, ind)), MathMax(MathMax(tl, r2), MathMax(sw, bb))));
  }

//+------------------------------------------------------------------+
// DailyPivots' PP from the day before: (H + L + C) / 3, not rounded
double DayPP(const MqlRates &prevDay)
  {
   return((prevDay.high + prevDay.low + prevDay.close) / 3.0);
  }

//+------------------------------------------------------------------+
// DailyPivots' Fibonacci R3 / S3 from the day before: PP +/- 1.000 x its
// range, rounded like DailyPivots' price labels (DailyPivotHit.mqh's rule),
// so a high that touches the shown line counts
void DayR3S3(const MqlRates &prevDay, const int digits, double &r3, double &s3)
  {
   double pp  = DayPP(prevDay);
   double rng = prevDay.high - prevDay.low;
   r3 = NormalizeDouble(pp + rng, digits);
   s3 = NormalizeDouble(pp - rng, digits);
  }

//+------------------------------------------------------------------+
//| The day of the candle opening at barTime had reached its R3 or S3 |
//| by the candle's close: its high from the day's open to that       |
//| candle at or above R3, or its low at or below S3. Quick no when   |
//| the whole day so far hasn't, else read the timeframe's bars of    |
//| that day. false when the day's bars aren't there.                 |
//+------------------------------------------------------------------+
int PivotExtremeHit(const PairRow &pr, const ENUM_TIMEFRAMES tf, const datetime barTime,
                     const MqlRates &d1[], const int nd)
  {
   int d = nd - 1;
   while(d >= 0 && d1[d].time > barTime)
      d--;
   if(d < 1)
      return(-1);
   double r3, s3;
   DayR3S3(d1[d - 1], pr.digits, r3, s3);
   if(d1[d].high < r3 && d1[d].low > s3)
      return(0);                         // not even by now

   // One snapshot for both extremes. Missing history is not a pass.
   MqlRates bars[];
   int count = CopyRates(pr.sym, tf, d1[d].time, barTime, bars);
   if(count <= 0 || bars[count-1].time != barTime ||
      !SeriesInfoInteger(pr.sym,tf,SERIES_SYNCHRONIZED))
      return(-1);
   for(int k=0; k<count; k++)
      if(bars[k].high >= r3 || bars[k].low <= s3)
         return(1);
   // If the candle series starts mid-session, the earlier hit is unknown.
   if(bars[0].time > d1[d].time && iBarShift(pr.sym,tf,d1[d].time,false) < 0)
      return(-1);
   return(0);
  }

//+------------------------------------------------------------------+
//| EMA filter (1.11): MT5's Moving Average (Exponential, Close) of    |
//| InpEmaPeriod on InpEmaTf, the white line in Galib's templates.     |
//| Recomputed when a bar of InpEmaTf closes, over its last 5 x period  |
//| closed bars, seeded with the oldest close as MT5 does; after that  |
//| many bars the seed no longer shows ((1 - 2/201)^1000 = 5e-5 of     |
//| it). The last EMA_KEEP values are kept. false while those bars     |
//| load.                                                              |
//+------------------------------------------------------------------+
bool UpdateEma(PairRow &pr)
  {
   datetime newest = iTime(pr.sym, InpEmaTf, 1);
   if(newest == 0)
      return(false);
   if(newest == pr.emaLast)
      return(true);

   double a = 2.0 / (InpEmaPeriod + 1.0);

   // Fast incremental update when already seeded (1.77): avoids copying 1,000 M30 bars at :00/:30
   if(pr.emaN > 0 && pr.emaLast > 0 && newest > pr.emaLast)
     {
      MqlRates inc[];
      ArraySetAsSeries(inc, false);
      int cnt = CopyRates(pr.sym, InpEmaTf, pr.emaLast + 1, newest, inc);
      if(cnt > 0 && cnt <= 20 && inc[cnt - 1].time == newest)
        {
         double e = pr.emaVal[pr.emaN - 1];
         for(int j = 0; j < cnt; j++)
           {
            e += a * (inc[j].close - e);
            if(pr.emaN < EMA_KEEP)
              {
               pr.emaVal[pr.emaN]  = e;
               pr.emaTime[pr.emaN] = inc[j].time;
               pr.emaN++;
              }
            else
              {
               for(int k = 0; k < EMA_KEEP - 1; k++)
                 {
                  pr.emaVal[k]  = pr.emaVal[k + 1];
                  pr.emaTime[k] = pr.emaTime[k + 1];
                 }
               pr.emaVal[EMA_KEEP - 1]  = e;
               pr.emaTime[EMA_KEEP - 1] = inc[j].time;
              }
           }
         pr.emaLast = newest;
         return(true);
        }
     }

   int      want = 5 * InpEmaPeriod;
   MqlRates m[];
   ArraySetAsSeries(m, false);
   if(CopyRates(pr.sym, InpEmaTf, 1, want, m) != want)
      return(false);
   double e    = m[0].close;
   int    keep = MathMin(want, EMA_KEEP);
   int    from = want - keep;
   for(int i = 0; i < want; i++)
     {
      if(i > 0)
         e += a * (m[i].close - e);
      if(i >= from)
        {
         pr.emaVal[i - from]  = e;
         pr.emaTime[i - from] = m[i].time;
        }
     }
   pr.emaN    = keep;
   pr.emaLast = m[want - 1].time;
   return(true);
  }

//+------------------------------------------------------------------+
// the EMA as the InpEmaTf chart shows it when a candle closes at t with
// this close: the EMA of the last bar of InpEmaTf closed before then,
// moved by the close (the forming bar's EMA). When t is a bar's own
// close, that bar is still forming at t, so the bar before it is used.
// false when t is older than the bars kept.
bool EmaAt(const PairRow &pr, const datetime t, const double close, double &ema)
  {
   int per = PeriodSeconds(InpEmaTf);
   for(int k = pr.emaN - 1; k >= 0; k--)
      if(pr.emaTime[k] + per < t)
        {
         ema = pr.emaVal[k] + 2.0 / (InpEmaPeriod + 1.0) * (close - pr.emaVal[k]);
         return(true);
        }
   return(false);
  }

//+------------------------------------------------------------------+
// the EMA filter passes for a candle closing at t: a BUY closes above the
// EMA, a SELL below. Always with InpEmaFilter off (ema = 0); never while
// its bars load.
bool EmaSideOk(const PairRow &pr, const datetime t, const double close, const int dir, double &ema)
  {
   ema = 0.0;
   if(!InpEmaFilter)
      return(true);
   if(!pr.emaOk || !EmaAt(pr, t, close, ema))
      return(false);
   return(dir > 0 ? close > ema : close < ema);
  }

//+------------------------------------------------------------------+
// "M30 EMA200"
string EmaName()
  {
   return(TfName(InpEmaTf) + " EMA" + IntegerToString(InpEmaPeriod));
  }

//+------------------------------------------------------------------+
//| One pair / timeframe. r[] is non-series: r[n-1] is the forming    |
//| candle (shift 0), r[n-2] the last closed one (shift 1). d1[] are  |
//| the last nd daily bars, non-series (0 when they aren't loaded).   |
//+------------------------------------------------------------------+
void EvalCell(const PairRow &pr, const ENUM_TIMEFRAMES tf, const MqlRates &r[], const int n, const MqlRates &d1[],
              const int nd, Cell &c)
  {
   // each bar's PP: from the daily bar before the one it falls in; 0 = unknown
   double pp[];
   ArrayResize(pp, n);
   int d = nd - 1;
   for(int i = n - 1; i >= 0; i--)
     {
      while(d >= 0 && d1[d].time > r[i].time)
         d--;
      pp[i] = (d >= 1) ? DayPP(d1[d - 1]) : 0.0;
     }

   double sma[];
   ArrayResize(sma, n);
   for(int i = 0; i < n; i++)
     {
      sma[i] = 0.0;
      if(i < InpMAPeriod - 1)
         continue;
      double sum = 0.0;
      for(int j = i - InpMAPeriod + 1; j <= i; j++)
         sum += r[j].close;
      sma[i] = sum / InpMAPeriod;
     }

   // StochDivergence's Sto Main (its blue line): MT5's Stochastic on
   // Low/High, %K over InpStochK bars smoothed over InpStochSlowing bars;
   // 50 where there aren't enough bars yet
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

   // ATR(TOUCH_ATR) for the touch tolerance: the average true range of the
   // last TOUCH_ATR bars, as MT5's ATR; 0 where there aren't enough bars yet
   double atr[];
   ArrayResize(atr, n);
   for(int i = 0; i < n; i++)
     {
      atr[i] = 0.0;
      if(i < TOUCH_ATR)
         continue;
      double sum = 0.0;
      for(int k = i - TOUCH_ATR + 1; k <= i; k++)
         sum += MathMax(r[k].high, r[k - 1].close) - MathMin(r[k].low, r[k - 1].close);
      atr[i] = sum / TOUCH_ATR;
     }

   int last = n - 2;
   c.state   = CELL_TREND;
   c.trend   = DirAt(r, sma, pp, last);
   c.slope   = TrendAt(sma, last);
   c.sma     = sma[last];
   c.sto     = sto[last];
   c.r2      = (c.trend != 0) ? TrendR2At(r, last, c.trend, InpTrendR2Bars) : 0.0;
   c.outerZ  = (c.trend != 0) ? OuterBandAt(r, sma, last, c.trend, InpOuterBandBars) : 0.0;
   double emaLast = 0.0;
   if(InpEmaFilter && c.trend != 0 && pr.emaOk)
      EmaAt(pr, r[last].time + PeriodSeconds(tf), r[last].close, emaLast);
   c.emaDist = (InpEmaFilter && c.trend != 0 && emaLast > 0.0) ? EmaClearAtr(r[last].close, emaLast, atr[last], c.trend) : 0.0;
   c.sigDir  = 0;
   c.sigAge  = 0;
   c.sigTime = 0;
   c.sigKind = 0;
   c.sigSto  = 0.0;
   c.sigStoBar = 0.0;
   c.sigPP   = 0.0;
   c.sigClose = 0.0;
   c.sigMid  = 0;
   c.sigEma  = 0.0;
   c.sigR2   = 0.0;
   c.sigRoom = 0.0;
   c.sigRngAtr = 0.0;
   c.sigOuterZ = 0.0;
   c.sigEmaDist = 0.0;
   c.sigPx   = 0.0;
   c.sigHi   = 0.0;
   c.sigLo   = 0.0;
   c.tlState = TL_NONE;
   c.tlBars  = 0;
   c.tlPast  = 0.0;
   c.tlSize  = 0.0;
   c.tlAnchor = 0.0;
   c.tlAnchorAt = 0;
   c.tlLine  = 0.0;

   // newest signal among the last InpShowBars closed candles
   for(int s = 1; s <= InpShowBars; s++)
     {
      int    i = n - 1 - s;
      int    kind = 0, mid = 0;
      double stoX = 0.0, emaX = 0.0, r2X = 0.0, roomX = 0.0, rngX = 0.0, ozX = 0.0, edX = 0.0;
      int    dir = SignalAt(r, sma, sto, pp, atr, i, PatternPip(pr, r[i].close), kind, mid, stoX);
      if(dir != 0 && InpPivotStop)
        {
         int hit = PivotExtremeHit(pr,tf,r[i].time,d1,nd);
         if(hit < 0)
           {
            InvalidateCell(c);
            g_pending++;
            return;
           }
         if(hit > 0) dir = 0;
        }                            // the day had already reached R3 / S3 by this candle
      if(dir != 0 && !EmaSideOk(pr, r[i].time + PeriodSeconds(tf), r[i].close, dir, emaX))
         dir = 0;                            // closed on the wrong side of the M30 EMA 200
      if(dir != 0 && !TrendR2Ok(r, i, dir, r2X))
         dir = 0;                            // choppy / sideways price action (1.58)
      if(dir != 0 && !SwingRoomOk(r, i, dir, roomX))
         dir = 0;                            // not enough room to the recent swing (1.59)
      if(dir != 0 && !TriggerSizeOk(r, atr, i, rngX))
         dir = 0;                            // oversized trigger candle (1.59)
      if(dir != 0 && !OuterBandOk(r, sma, i, dir, ozX))
         dir = 0;                            // no prior outer-band push (1.59)
      if(dir != 0 && !EmaClearOk(r[i].close, emaX, atr[i], dir, edX))
         dir = 0;                            // too close to the M30 EMA 200 (1.59)
      if(dir != 0)
        {
         c.state   = CELL_SIGNAL;
         c.sigDir  = dir;
         c.sigAge  = s - 1;
         c.sigTime = r[i].time;
         c.sigKind = kind;
         c.sigSto  = stoX;
         c.sigStoBar = sto[i];
         c.sigPP   = pp[i];
         c.sigClose = ClosePct(r[i], dir);
         c.sigMid  = mid;
         c.sigEma  = emaX;
         c.sigR2   = r2X;
         c.sigRoom = roomX;
         c.sigRngAtr = rngX;
         c.sigOuterZ = ozX;
         c.sigEmaDist = edX;
         c.sigPx   = r[i].close;
         c.sigHi   = r[i].high;
         c.sigLo   = r[i].low;
         // the first candle after the engulfed one to close through a line
         for(int b = i - mid; b <= i; b++)
            if(TlBreakAt(r, atr, b, dir, c))
               break;
         return;
        }
     }

   // touch: everything but the trigger is in place (direction, SMA
   // touched, the stochastic beyond its level, price on the trade side
   // of the EMA), so a trigger closing on the forming candle would count
   double stoNow = 0.0, emaNow = 0.0, r2Now = 0.0, ozNow = 0.0, edNow = 0.0;
   if(c.trend != 0 && !(InpPivotStop && pr.extHit)
      && EmaSideOk(pr, r[n - 1].time + PeriodSeconds(tf), r[n - 1].close, c.trend, emaNow)
      && TrendR2Ok(r, n - 1, c.trend, r2Now)
      && OuterBandOk(r, sma, n - 1, c.trend, ozNow)
      && EmaClearOk(r[n - 1].close, emaNow, atr[last], c.trend, edNow)
      && StochReached(sto, n - 1, c.trend, InpStochBars, stoNow))
      for(int s = 0; s < InpTouchBars; s++)
         if(Touched(r, sma, atr, n - 1 - s, c.trend))
           {
            c.state = CELL_TOUCH;
            break;
           }
  }

//+------------------------------------------------------------------+
//| Trendline break at bar b (1.24), the line as Galib draws it: it   |
//| runs against the trade, from the wick tip of the swing the counter|
//| move started at, as steep as it can with every close on the far   |
//| side and InpTlMaxPierce wicks through. For a SELL: a rising line  |
//| under the lows, broken by a bearish close below it. A BUY is the  |
//| same sum on negated prices. Fills c's tl* fields; false = none.   |
//| research/tlb_test/tl_rules.js is a copy: keep the two the same.   |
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
// the popup's and the log's wording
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
//| BUY (+1) / SELL (-1) at bar i: the direction (InpDirFrom), a      |
//| trigger in it (TriggerAt), (InpCloseTrendSide) a close on the     |
//| trade side of the SMA, a close at or beyond InpCloseFib % of its  |
//| range, not touching the middle and an outer Bollinger band, the   |
//| stochastic below / above its level and a touch of the SMA (within |
//| the tolerance). The last two may be on bar i or the candles before|
//| it: their window, stretched to cover the whole pattern. kind = the|
//| trigger's PAT_* bits, mid = indecision candles in it.             |
//+------------------------------------------------------------------+
int SignalAt(const MqlRates &r[], const double &sma[], const double &sto[], const double &pp[], const double &atr[],
             const int i, const double pip, int &kind, int &mid, double &stoX)
  {
   kind = 0;
   mid  = 0;
   stoX = 0.0;
   int dir = DirAt(r, sma, pp, i);
   if(dir == 0)
      return(0);
   kind = TriggerAt(r, i, dir, pip, mid);
   if(kind == 0)
      return(0);
   if(InpCloseTrendSide && (dir > 0 ? r[i].close <= sma[i] : r[i].close >= sma[i]))
      return(0);
   if(InpCloseFib > 0.0 && ClosePct(r[i], dir) < InpCloseFib - 1e-9)
      return(0);
   if(BandInvalid(r, sma, i))
      return(0);
   int pat = mid + 2;                        // candles in the pattern, engulfed candle to trigger
   if(!StochReached(sto, i, dir, MathMax(InpStochBars, pat), stoX))
      return(0);
   for(int j = i; j > i - MathMax(InpTouchBars, pat); j--)
      if(Touched(r, sma, atr, j, dir))
         return(dir);
   return(0);
  }

//+------------------------------------------------------------------+
//| The trigger at bar i in direction dir, as PAT_* bits (0 = none):  |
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
//| Bollinger rule: the trigger candle touches the middle band and    |
//| the upper or lower band (bands: SMA +/- InpBandDev standard       |
//| deviations of the last InpMAPeriod closes, as MT5's Bollinger).   |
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
//| Direction at bar i by InpDirFrom: the daily bias (bar i's close   |
//| above / below its day's PP, DailyPivots' rule), the SMA slope, or |
//| both agreeing. 0 = none (at the PP, flat SMA, no daily bars).     |
//+------------------------------------------------------------------+
int DirAt(const MqlRates &r[], const double &sma[], const double &pp[], const int i)
  {
   int bias = 0;
   if(pp[i] > 0.0)
      bias = (r[i].close > pp[i]) ? 1 : (r[i].close < pp[i] ? -1 : 0);
   int slope = TrendAt(sma, i);
   switch(InpDirFrom)
     {
      case DIR_SMA:  return(slope);
      case DIR_BOTH: return(bias == slope ? bias : 0);
      default:       return(bias);
     }
  }

//+------------------------------------------------------------------+
// the stochastic reached InpStochLow or below (BUY, dir +1) / InpStochHigh
// or above (SELL) on bar i or the bars-1 before it (strictly beyond until
// 1.32), and (InpStochSigSide, 1.33) bar i's own value is below / above
// InpStochMid; extreme = its lowest / highest value there. Always true with
// the filter off.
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
// SMA slope at bar i: higher (+1) / lower (-1) than InpSlopeBars bars earlier
int TrendAt(const double &sma[], const int i)
  {
   double now = sma[i], before = sma[i - InpSlopeBars];
   if(now > before)
      return(1);
   if(now < before)
      return(-1);
   return(0);
  }

//+------------------------------------------------------------------+
//| Signed R^2 of closes over `bars` ending at bar i, in direction   |
//| `dir` (1.58): +R^2 when the regression line slopes with the      |
//| trade, -R^2 when against it, 0 when flat or insufficient bars.   |
//+------------------------------------------------------------------+
double TrendR2At(const MqlRates &r[], const int i, const int dir, const int bars)
  {
   if(dir == 0 || bars < 3 || i < bars - 1)
      return(0.0);
   double base = r[i - bars + 1].close;
   double sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0, syy = 0.0;
   for(int j = 0; j < bars; j++)
     {
      double x = (double)j;
      double y = r[i - bars + 1 + j].close - base;
      sx  += x;
      sy  += y;
      sxx += x * x;
      sxy += x * y;
      syy += y * y;
     }
   double num  = (double)bars * sxy - sx * sy;
   double denX = (double)bars * sxx - sx * sx;
   double denY = (double)bars * syy - sy * sy;
   if(denX <= 0.0 || denY <= 0.0)
      return(0.0);
   double corr = num / MathSqrt(denX * denY);
   double r2   = corr * corr;
   return((dir * corr >= 0.0) ? r2 : -r2);
  }

//+------------------------------------------------------------------+
// true when trend straightness filter is off or R^2 >= InpTrendR2Min
bool TrendR2Ok(const MqlRates &r[], const int i, const int dir, double &r2Val)
  {
   r2Val = TrendR2At(r, i, dir, InpTrendR2Bars);
   if(!InpTrendR2Filter)
      return(true);
   return(r2Val >= InpTrendR2Min - 1e-9);
  }

//+------------------------------------------------------------------+
//| Filter A (1.59): room from signal close to the recent swing      |
//| high (BUY) / low (SELL) over `bars` prior candles, in stop       |
//| distances (signal close -> low / high).                          |
//+------------------------------------------------------------------+
double SwingRoomAt(const MqlRates &r[], const int i, const int dir, const int bars)
  {
   if(dir == 0 || bars < 1 || i < bars)
      return(0.0);
   double stopDist = (dir > 0) ? (r[i].close - r[i].low) : (r[i].high - r[i].close);
   if(stopDist <= 0.0)
      return(0.0);
   double ext = (dir > 0) ? r[i - 1].high : r[i - 1].low;
   for(int k = i - bars; k < i; k++)
      ext = (dir > 0) ? MathMax(ext, r[k].high) : MathMin(ext, r[k].low);
   return(dir * (ext - r[i].close) / stopDist);
  }

//+------------------------------------------------------------------+
// true when swing-room filter is off or room >= InpSwingRoomMinR
bool SwingRoomOk(const MqlRates &r[], const int i, const int dir, double &roomR)
  {
   if(!InpFilterSwingRoom)
     {
      roomR = 0.0;
      return(true);
     }
   roomR = SwingRoomAt(r, i, dir, InpSwingRoomBars);
   return(roomR >= InpSwingRoomMinR - 1e-9);
  }

//+------------------------------------------------------------------+
// Filter B (1.59): trigger candle high-low range in ATR(14)
double TriggerSizeAtr(const MqlRates &r[], const double &atr[], const int i)
  {
   if(i < 0 || atr[i] <= 0.0)
      return(0.0);
   return((r[i].high - r[i].low) / atr[i]);
  }

//+------------------------------------------------------------------+
// true when max-trigger filter is off or range <= InpMaxTriggerAtr
bool TriggerSizeOk(const MqlRates &r[], const double &atr[], const int i, double &rngAtr)
  {
   rngAtr = TriggerSizeAtr(r, atr, i);
   if(!InpMaxTriggerFilter || atr[i] <= 0.0)
      return(true);
   return(rngAtr <= InpMaxTriggerAtr + 1e-9);
  }

//+------------------------------------------------------------------+
//| Filter C (1.59): furthest excursion to the trend-side outer      |
//| Bollinger Band (in SD) across the `bars` candles before bar i.   |
//+------------------------------------------------------------------+
double OuterBandAt(const MqlRates &r[], const double &sma[], const int i, const int dir, const int bars)
  {
   if(dir == 0 || bars < 1 || i - bars < InpMAPeriod - 1)
      return(0.0);
   double maxZ = 0.0;
   for(int k = i - bars; k < i; k++)
     {
      if(sma[k] <= 0.0)
         continue;
      double sum = 0.0;
      for(int j = k - InpMAPeriod + 1; j <= k; j++)
         sum += (r[j].close - sma[k]) * (r[j].close - sma[k]);
      double sd = MathSqrt(sum / InpMAPeriod);
      if(sd <= 0.0)
         continue;
      double z = (dir > 0) ? (r[k].high - sma[k]) / sd : (sma[k] - r[k].low) / sd;
      if(z > maxZ)
         maxZ = z;
     }
   return(maxZ);
  }

//+------------------------------------------------------------------+
// true when outer-band filter is off or prior push >= InpOuterBandDev
bool OuterBandOk(const MqlRates &r[], const double &sma[], const int i, const int dir, double &maxZ)
  {
   if(!InpFilterOuterBand)
     {
      maxZ = 0.0;
      return(true);
     }
   maxZ = OuterBandAt(r, sma, i, dir, InpOuterBandBars);
   return(maxZ >= InpOuterBandDev - 1e-9);
  }

//+------------------------------------------------------------------+
// Filter D (1.59): distance past the M30 EMA in entry-TF ATR(14)
double EmaClearAtr(const double close, const double ema, const double atrVal, const int dir)
  {
   if(dir == 0 || ema <= 0.0 || atrVal <= 0.0)
      return(0.0);
   return(dir * (close - ema) / atrVal);
  }

//+------------------------------------------------------------------+
// true when EMA clearance filter is off or distance >= InpEmaClearAtr
bool EmaClearOk(const double close, const double ema, const double atrVal, const int dir, double &distAtr)
  {
   if(!InpEmaFilter || !InpFilterEmaClear || ema <= 0.0 || atrVal <= 0.0)
     {
      distAtr = 0.0;
      return(true);
     }
   distAtr = EmaClearAtr(close, ema, atrVal, dir);
   return(distAtr >= InpEmaClearAtr - 1e-9);
  }

//+------------------------------------------------------------------+
// price reached the SMA from the trade side: the low (BUY) or high (SELL)
// at or through it, or within InpTouchTolAtr x ATR(14) of it
bool Touched(const MqlRates &r[], const double &sma[], const double &atr[], const int j, const int dir)
  {
   double tol = InpTouchTolAtr * atr[j];
   return(dir > 0 ? r[j].low <= sma[j] + tol : r[j].high >= sma[j] - tol);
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
//| Detect)                                                           |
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
// how the direction was decided, for alerts and the log:
// "below PP", "SMA falling" or "below PP, SMA falling"; pp, if given, follows "PP"
string DirText(const int dir, const string pp = "")
  {
   string bias  = ((dir > 0) ? "above PP" : "below PP") + (pp == "" ? "" : " " + pp);
   string slope = (dir > 0) ? "SMA rising" : "SMA falling";
   switch(InpDirFrom)
     {
      case DIR_SMA:  return(slope);
      case DIR_BOTH: return(bias + ", " + slope);
      default:       return(bias);
     }
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last candle alerted, so reloading or switching charts never       |
//| repeats an alert. Returns what became of a new signal: "alert"    |
//| (then logged, LogAlert), "quiet hours", "start-up" or     |
//| "alerts off"; "" when there is nothing new (old candle, handled   |
//| before).                                                          |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Current CSM strength spread (base - quote) for FX / Extras, or   |
//| IMM momentum VALUE for indices / oil (1.62).                     |
//+------------------------------------------------------------------+
double PairGap(const int p, bool &ok)
  {
   ok = false;
   if(p < 0 || p >= g_nRows || !g_rows[p].ok)
      return(0.0);
   if(g_rows[p].isIndex)
     {
      ok = (g_immLive && g_fmmM[p].primOk);
      return(ok ? g_fmmM[p].value : 0.0);
     }
   if(!g_csmLive)
      return(0.0);
   int b = SesCsm::CSX_CcyIndex(StringSubstr(g_rows[p].name, 0, 3), true);
   int q = SesCsm::CSX_CcyIndex(StringSubstr(g_rows[p].name, 3, 3), true);
   if(b >= 0 && q >= 0 && SesCsm::g_validAll[b] && SesCsm::g_validAll[q])
     {
      ok = true;
      return(SesCsm::g_strAll[b] - SesCsm::g_strAll[q]);
     }
   return(0.0);
  }

//+------------------------------------------------------------------+
//| Save a fired alert in the dashboard's Recent Alerts strip (1.62).|
//+------------------------------------------------------------------+
void RecordRecent(const int p, const int t)
  {
   int k   = p * g_nTf + t;
   int dir = g_cells[k].sigDir;
   bool gOk = false;
   double gap = PairGap(p, gOk);

   RecentAlert ra;
   ra.timeLocal = TimeLocal();
   ra.rowIdx    = p;
   ra.tfIdx     = t;
   ra.pair      = g_rows[p].name;
   ra.tfName    = TfName(g_tfs[t]);
   ra.dir       = dir;
   ra.csmOk     = g_rows[p].isIndex ? (g_immLive && g_rows[p].today == dir) : (g_csmLive && g_rows[p].csm == dir);
   ra.fmmOk     = g_rows[p].isIndex ? (g_immLive && g_rows[p].imm == dir)   : (g_fmmLive && g_rows[p].fmm == dir);
   ra.isIndex   = g_rows[p].isIndex;
   ra.r2        = g_cells[k].sigR2;
   ra.gap       = gOk ? gap : 0.0;
   ra.tlState   = g_cells[k].tlState;

   datetime now = ra.timeLocal;
   for(int i = 0; i < g_recentN; i++)
      if(g_recent[i].pair == ra.pair && g_recent[i].tfName == ra.tfName && g_recent[i].dir == ra.dir
         && (now - g_recent[i].timeLocal) <= 60)
        {
         g_recent[i] = ra;
         return;
        }

   int keep = MathMin(g_recentN, MAX_RECENT - 1);
   for(int i = keep; i > 0; i--)
      g_recent[i] = g_recent[i - 1];
   g_recent[0] = ra;
   g_recentN = MathMin(MAX_RECENT, g_recentN + 1);
  }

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

   // outside the alert window (an index: its cash session, 1.42): recorded
   // above, so it doesn't fire when the window opens. 1.55: a pair's candle
   // that closed at the window's end still counts (ClosedAtWindowEnd)
   if(!RowAlertWindow(p) && !ClosedAtWindowEnd(p, bt + PeriodSeconds(tf)))
      return("quiet hours");

   // too long after the close to be taken at the next candle's open (1.15): a pair
   // that joined the lists minutes later, or a scanner that just started
   if(InpAlertWithin > 0 && TimeTradeServer() - (bt + PeriodSeconds(tf)) > InpAlertWithin)
      return("");

   int dir = g_cells[k].sigDir;
   int n   = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   datetime expires = InpAlertWithin > 0 ? bt + PeriodSeconds(tf) + InpAlertWithin : 0;
   g_newMsgs[n].expires = expires;
   g_newMsgs[n].text = StringFormat("%s %s %s | %s after SMA%d touch, %s%s | %s%s",
                               TfName(tf), g_rows[p].name, dir > 0 ? "BUY" : "SELL",
                               TriggerText(g_cells[k].sigKind, g_cells[k].sigMid), InpMAPeriod, DirText(dir),
                               StochText(g_cells[k]), TlText(g_cells[k]), ListsAgree(p, dir));

   // the phone gets a shorter line, so several fit in one push
   if(InpPush)
      QueuePush(StringFormat("%s %s %s (%s%s, %s%s)", g_rows[p].name, TfName(tf), dir > 0 ? "BUY" : "SELL",
                             DirText(dir), InpStochFilter ? StringFormat(", sto %.0f", g_cells[k].sigSto) : "",
                             TlShort(g_cells[k]), ListsShort(p, dir)),expires);
   // publish latest alert candle + direction for AlertStopLine (1.72)
   string gvKey = g_rows[p].sym + "_" + IntegerToString((int)tf);
   GlobalVariableSet("SES_LT_" + gvKey, (double)bt);
   GlobalVariableSet("SES_LD_" + gvKey, (double)dir);

   RecordRecent(p, t);
   return("alert");
  }

//+------------------------------------------------------------------+
//| Alert log (1.13; alerts only since 1.20): one CSV line per alert  |
//| (popup / push sent) in Common\Files\LOG_DIR\<trade server>_alerts |
//| .csv, for Ledger to record as accepted or rejected trades.        |
//| alert_id = PAIR-TF-<UTC candle open>-<server> since v1.67:    an |
//| alert goes out once per pair, timeframe and candle (CheckNew).    |
//| Times are UTC (as Ledger's) plus the PC's clock.                  |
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

   string server = LogServer();
   string suffix = server;
   StringReplace(suffix,"%","%25");
   StringReplace(suffix,",","%2C");
   id += "-" + suffix;
   string name = LOG_DIR + "\\" + server + "_alerts.csv";
   int      dg   = g_rows[p].digits;
   int      dir  = g_cells[k].sigDir;
   datetime sent = TimeGMT();
   bool     ix   = g_rows[p].isIndex;              // 1.42: csm 0, fmm = IMM's; list_mode "IMM + TODAY" (1.43; "IMM list" in 1.42)
   string line = StringFormat("%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%.0f,%s,%s,%.1f,%s,%s,%s,%s\r\n",
                                   id, IsoTime(sent), IsoTime(TimeLocal()), IsoTime(btUtc),
                                   g_rows[p].name, g_rows[p].sym, TfName(g_tfs[t]), dir > 0 ? "BUY" : "SELL",
                                   TriggerText(g_cells[k].sigKind, g_cells[k].sigMid),
                                   DoubleToString(g_cells[k].sigPx, dg), DoubleToString(g_cells[k].sigHi, dg),
                                   DoubleToString(g_cells[k].sigLo, dg), g_cells[k].sigClose, DoubleToString(g_cells[k].sma, dg),
                                   InpEmaFilter ? DoubleToString(g_cells[k].sigEma, dg) : "", g_cells[k].sigSto,
                                   DoubleToString(g_cells[k].sigPP, dg), ix ? "0" : LogList(g_csmLive, g_rows[p].csm),
                                   ix ? LogList(g_immLive, g_rows[p].imm) : LogList(g_fmmLive, g_rows[p].fmm),
                                   ix ? "IMM + TODAY" : ModeText());
   int n = ArraySize(g_csv);
   if(ArrayResize(g_csv,n+1) != n+1)
     {
      Print("SES: cannot queue alert ",id);
      return;
     }
   g_csv[n].name=name;
   g_csv[n].line=line;
   g_csv[n].receipt=SES_OUTBOX+IntegerToString((long)sent)+"-"+id+".pending";
   g_csv[n].durable=false;
   g_csv[n].id=id;
   g_csv[n].sent=sent;
   FlushAlertLog();
  }

// A terminal-local receipt survives a restart even when the shared CSV is locked.
// Publish by rename so recovery never consumes a half-written receipt.
bool SaveReceipt(QueuedCsv &item)
  {
   string staging=item.receipt+"."+IntegerToString(ChartID())+".tmp";
   int h=FileOpen(staging,FILE_WRITE|FILE_BIN);
   if(h==INVALID_HANDLE) return(false);
   string data=item.name+"\r\n"+IntegerToString((long)item.sent)+"\r\n"+item.line;
   uchar bytes[];
   int n=StringToCharArray(data,bytes,0,WHOLE_ARRAY,CP_UTF8)-1;
   bool ok=n>0 && (int)FileWriteArray(h,bytes,0,n)==n;
   ResetLastError();
   FileFlush(h);
   int err=GetLastError();
   FileClose(h);
   return(ok && err==0 && FileMove(staging,0,item.receipt,FILE_REWRITE));
  }

void RestoreAlertLog()
  {
   string file;
   long search=FileFindFirst(SES_OUTBOX+"*.pending",file);
   if(search==INVALID_HANDLE) return;
   do
     {
      string path=SES_OUTBOX+file;
      bool known=false;
      for(int j=0;j<ArraySize(g_csv);j++)
         if(g_csv[j].receipt==path) { known=true; break; }
      if(known) continue;
      int h=FileOpen(path,FILE_READ|FILE_TXT|FILE_ANSI|FILE_SHARE_READ,0,CP_UTF8);
      if(h==INVALID_HANDLE) continue;
      QueuedCsv item;
      item.name=FileReadString(h);
      item.sent=(datetime)StringToInteger(FileReadString(h));
      string row=FileReadString(h);
      FileClose(h);
      int comma=StringFind(row,",");
      if(comma<=0 || item.sent<=0 || StringFind(item.name,LOG_DIR+"\\")!=0) continue;
      item.id=StringSubstr(row,0,comma);
      item.line=row+"\r\n";
      item.receipt=path;
      item.durable=true;
      int n=ArraySize(g_csv);
      if(ArrayResize(g_csv,n+1)==n+1) g_csv[n]=item;
     }
   while(FileFindNext(search,file));
   FileFindClose(search);
  }

// Hold the CSV writer lock across lookup, tail repair and append. A receipt
// may remain after a successful append if the process stopped before deletion.
bool CommitRow(const int h,const QueuedCsv &item,bool &added)
  {
   const string header="alert_id,alert_utc,alert_pc,candle_open_utc,pair,symbol,tf,side,trigger,close,high,low,"
                       "close_pct,sma,ema,stoch,pp,csm,fmm,list_mode\r\n";
   uchar prefix[],chunk[];
   int width=StringToCharArray(item.id+",",prefix,0,WHOLE_ARRAY,CP_ACP)-1;
   ulong end=FileSize(h), rowStart=0, pos=0;
   bool matches=true,found=false;
   while(pos<end)
     {
      int want=(int)MathMin(32768,(double)(end-pos));
      if((int)FileReadArray(h,chunk,0,want)!=want) return(false);
      for(int i=0;i<want;i++,pos++)
        {
         ulong col=pos-rowStart;
         if(chunk[i]==10)
           {
            if(matches && col>=(ulong)width) found=true;
            matches=true;
            rowStart=pos+1;
           }
         else if(col<(ulong)width && chunk[i]!=prefix[(int)col]) matches=false;
        }
     }
   if(found) return(true);
   string payload=(rowStart==0 ? header : "")+item.line;
   uchar bytes[];
   int length=StringToCharArray(payload,bytes,0,WHOLE_ARRAY,CP_ACP)-1;
   ulong partial=end-rowStart;
   if(length<=0 || partial>=(ulong)length) return(false);
   if(partial>0)
     {
      if(!FileSeek(h,(long)rowStart,SEEK_SET) ||
         FileReadArray(h,chunk,0,(int)partial)!=(uint)partial) return(false);
      for(int i=0;i<(int)partial;i++) if(chunk[i]!=bytes[i]) return(false);
     }
   int count=length-(int)partial;
   if((int)FileWriteArray(h,bytes,(int)partial,count)!=count) return(false);
   added=true;
   return(true);
  }

bool AppendAlert(QueuedCsv &item,bool &added)
  {
   int h=FileOpen(item.name,FILE_READ|FILE_WRITE|FILE_BIN|FILE_COMMON|FILE_SHARE_READ);
   if(h==INVALID_HANDLE) return(false);
   bool ok=CommitRow(h,item,added);
   ResetLastError();
   FileFlush(h);
   int err=GetLastError();
   FileClose(h);
   return(ok && err==0);
  }

void FlushAlertLog()
  {
   static datetime nextRecovery=0;
   if(TimeLocal()>=nextRecovery)
     {
      RestoreAlertLog();
      nextRecovery=TimeLocal()+60;
     }
   for(int i=0;i<ArraySize(g_csv);)
     {
      bool added=false;
      if(!g_csv[i].durable) g_csv[i].durable=SaveReceipt(g_csv[i]);
      if(!AppendAlert(g_csv[i],added))
        {
         if(!g_csvWarned) PrintFormat("SES: retrying %s (saved to disk: %s, error %d)",g_csv[i].id,
                                      g_csv[i].durable ? "yes" : "no",GetLastError());
         g_csvWarned=true;
         i++;
         continue;
        }
      if(added && g_csv[i].name==LOG_DIR+"\\"+LogServer()+"_alerts.csv")
         AlertLogged(g_csv[i].id,g_csv[i].sent);
      if(g_csv[i].durable && !FileDelete(g_csv[i].receipt) && FileIsExist(g_csv[i].receipt)) { i++; continue; }
      ArrayRemove(g_csv,i,1);
     }
   if(ArraySize(g_csv)==0) g_csvWarned=false;
  }

void AlertLogged(const string id,const datetime sent)
  {
   g_lastAlertId  = id;
   g_lastAlertUtc = sent;
   CountToday();
   g_alertsToday++;
   if(InpLedgerLink)
      WriteStatus();
  }

//+------------------------------------------------------------------+
//| Ledger link (1.21). The channel is files in Common\Files\LOG_DIR,  |
//| as an indicator can't use sockets or WebRequest:                   |
//|   <server>_scanner.json  here -> Ledger: a heartbeat every          |
//|                          BEAT_SECONDS and after each alert          |
//|   ledger.txt             Ledger -> here: what it has received       |
//| Ledger watches the folder, so an alert reaches it in about a second.|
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
                                   SES_VERSION, LogServer(), TerminalId(), (long)g_started * 1000,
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
   if(g_installed != "" && VersionNewer(g_installed, SES_VERSION))
      return(LEDGER_NEWER);
   if(g_lastAlertId != "" && g_ledgerHasUtc < (long)g_lastAlertUtc * 1000 && TimeGMT() - g_lastAlertUtc > LEDGER_LAG)
      return(LEDGER_BEHIND);
   return(LEDGER_OK);
  }

//+------------------------------------------------------------------+
// "1.22" newer than "1.21"? Dotted numbers compared part by part.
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
         return(" SmaEngulfScanner " + g_installed + " is installed, but this chart still runs " + SES_VERSION
                + ". Close and reopen MT5 to load it.");
     }
   return(" Ledger isn't running (no word from it for over a minute), or it is older than 1.10. Alerts still go to"
          " the log, and Ledger reads them when it starts.");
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
// a list's value for the log: +1 / -1 / 0, ? when it isn't live
string LogList(const bool live, const int v)
  {
   if(!live)
      return("?");
   return(v > 0 ? "+1" : (v < 0 ? "-1" : "0"));
  }

//+------------------------------------------------------------------+
// ", CSM+FMM": the lists that have the pair this way, for the phone
string ListsShort(const int p, const int dir)
  {
   if(InpListSource == SRC_ALL)
      return("");
   if(g_rows[p].isIndex)                       // 1.42; 1.43 with TODAY
      return(Allowed(p, dir) ? ", IMM+TODAY" : "");
   bool c = g_csmLive && g_rows[p].csm == dir;
   bool f = g_fmmLive && g_rows[p].fmm == dir;
   if(c && f)
      return(", CSM+FMM");
   return(c ? ", CSM" : (f ? ", FMM" : ""));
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
// " | CSM buy, FMM up": the lists that list the pair this way
string ListsAgree(const int p, const int dir)
  {
   if(InpListSource == SRC_ALL)
      return("");
   if(g_rows[p].isIndex)                       // 1.42: " | IMM up +0.62"; 1.43: ", TODAY UP"
      return(Allowed(p, dir)
             ? StringFormat(" | IMM %s %+.2f, TODAY %s", dir > 0 ? "up" : "down", g_fmmM[p].value, dir > 0 ? "UP" : "DOWN") : "");
   string s = "";
   if(g_csmLive && g_rows[p].csm == dir)
      s = (dir > 0) ? "CSM buy" : "CSM sell";
   if(g_fmmLive && g_rows[p].fmm == dir)
      s += (s == "" ? "" : ", ") + ((dir > 0) ? "FMM up" : "FMM down");
   return(s == "" ? "" : " | " + s);
  }

//+------------------------------------------------------------------+
void SendAlerts()
  {
   int n = ArraySize(g_newMsgs);
   if(n == 0)
      return;

   if(InpAlerts)
      for(int i = 0; i < n; i++)
         if(g_newMsgs[i].expires == 0 || TimeTradeServer() <= g_newMsgs[i].expires)
            Alert("SMA engulf: ", g_newMsgs[i].text);
  }

//+------------------------------------------------------------------+
//| Phone notifications (MT5's SendNotification to the MetaQuotes ID  |
//| set in Tools > Options > Notifications). Messages queue up and go |
//| out as fast as MT5 allows (10 a minute, PUSH_GAP apart), as many  |
//| per push as fit in PUSH_MAX characters.                           |
//+------------------------------------------------------------------+
void QueuePush(const string msg, const datetime expires=0)
  {
   int n = ArraySize(g_pushQueue);
   ArrayResize(g_pushQueue, n + 1);
   g_pushQueue[n].text = msg;
   g_pushQueue[n].expires = expires;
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
         Alert("SMA engulf: phone notifications are on, but ", PushProblem(), ". ", PushHowTo());
        }
      ArrayResize(g_pushQueue, 0);         // nothing can go out: don't send a backlog later
      return;
     }
   g_pushWarned = false;

   int n = ArraySize(g_pushQueue);
   datetime now = TimeTradeServer();
   for(int k=n-1; k>=0; k--)
      if(g_pushQueue[k].expires != 0 && now > g_pushQueue[k].expires)
         ArrayRemove(g_pushQueue,k,1);
   n = ArraySize(g_pushQueue);
   if(n == 0 || TimeLocal() - g_lastPush < PUSH_GAP)
      return;

   // as many queued lines as fit in one push
   string msg  = "SMA engulf: " + g_pushQueue[0].text;
   int    used = 1;
   while(used < n && StringLen(msg) + 2 + StringLen(g_pushQueue[used].text) <= PUSH_MAX)
     {
      msg += "; " + g_pushQueue[used].text;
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
   PrintFormat("SmaEngulfScanner: push not sent (error %d): %s", err, msg);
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
         string line = StringFormat("%-4s %-8s %-4s %s  %s, close %.0f%%, %s%s, %s%s", TfName(g_tfs[t]), g_rows[p].name,
                                    dir > 0 ? "BUY" : "SELL", CandleTime(g_cells[k].sigTime), TriggerText(g_cells[k].sigKind, g_cells[k].sigMid),
                                    g_cells[k].sigClose, DirText(dir), StochText(g_cells[k]), TlShort(g_cells[k]),
                                    !Allowed(p, dir) ? "  (not on the lists)" : (Notifies(p, g_cells[k]) ? "" : "  (no alert: trendlines only)"));
         int n = ArraySize(lines);
         ArrayResize(lines, n + 1);
         lines[n] = line;
         text += line + "\n";
        }

   if(text == g_lastLog)
      return;
   g_lastLog = text;

   PrintFormat("SmaEngulfScanner: %d BUY / SELL in the last %d closed candles (alerts: %s)",
               ArraySize(lines), InpShowBars, ModeText());
   for(int i = 0; i < ArraySize(lines); i++)
      Print("  ", lines[i]);
  }

//+------------------------------------------------------------------+
//| Panel                                                            |
//+------------------------------------------------------------------+
int RowPriority(const int p, int &bestAge, double &absGap)
  {
   bestAge = 999;
   bool gOk = false;
   absGap = MathAbs(PairGap(p, gOk));
   if(!gOk)
      absGap = 0.0;

   bool hasSigAllowed = false, hasTouchAllowed = false, hasOtherSetup = false;
   for(int t = 0; t < g_nTf; t++)
     {
      int k = p * g_nTf + t;
      if(g_cells[k].state == CELL_SIGNAL)
        {
         if(Notifies(p, g_cells[k]) && EligibleDir(p, g_cells[k].sigDir))
           {
            hasSigAllowed = true;
            if(g_cells[k].sigAge < bestAge)
               bestAge = g_cells[k].sigAge;
           }
         else
            hasOtherSetup = true;
        }
      else if(g_cells[k].state == CELL_TOUCH)
        {
         if(EligibleDir(p, g_cells[k].trend))
            hasTouchAllowed = true;
         else
            hasOtherSetup = true;
        }
     }
   if(hasSigAllowed)
      return(4);
   if(hasTouchAllowed)
      return(3);
   if(EligibleDir(p, 1) || EligibleDir(p, -1))
      return(2);
   if(hasOtherSetup)
      return(1);
   return(0);
  }

//+------------------------------------------------------------------+
void SortRowIndices(int &idx[], const int &tier[], const int &age[], const double &agap[])
  {
   int n = ArraySize(idx);
   if(!InpSmartSort || n <= 1)
      return;
   for(int i = 1; i < n; i++)
     {
      int cur = idx[i], j = i - 1;
      while(j >= 0)
        {
         int prv = idx[j];
         bool move = false;
         if(tier[cur] != tier[prv])
            move = (tier[cur] > tier[prv]);
         else if(tier[cur] == 4 && age[cur] != age[prv])
            move = (age[cur] < age[prv]);
         else if(MathAbs(agap[cur] - agap[prv]) > 0.001)
            move = (agap[cur] > agap[prv]);
         else
            move = (cur < prv);
         if(!move)
            break;
         idx[j + 1] = prv;
         j--;
        }
      idx[j + 1] = cur;
     }
  }

//+------------------------------------------------------------------+
void AddDispItem(const int kind, const int rowIdx, const string label)
  {
   int n = ArraySize(g_disp);
   ArrayResize(g_disp, n + 1);
   g_disp[n].kind   = kind;
   g_disp[n].rowIdx = rowIdx;
   g_disp[n].label  = label;
  }

//+------------------------------------------------------------------+
void BuildDisplayList()
  {
   ArrayResize(g_disp, 0);
   int tier[], age[];
   double agap[];
   ArrayResize(tier, g_nRows);
   ArrayResize(age,  g_nRows);
   ArrayResize(agap, g_nRows);

   int grpFx[], grpIx[], grpOff[];
   for(int p = 0; p < g_nRows; p++)
     {
      tier[p] = RowPriority(p, age[p], agap[p]);
      if(tier[p] >= 2)
        {
         if(g_rows[p].isIndex)
           { int k = ArraySize(grpIx); ArrayResize(grpIx, k + 1); grpIx[k] = p; }
         else
           { int k = ArraySize(grpFx); ArrayResize(grpFx, k + 1); grpFx[k] = p; }
        }
      else
        { int k = ArraySize(grpOff); ArrayResize(grpOff, k + 1); grpOff[k] = p; }
     }

   SortRowIndices(grpFx,  tier, age, agap);
   SortRowIndices(grpIx,  tier, age, agap);
   SortRowIndices(grpOff, tier, age, agap);

   for(int i = 0; i < ArraySize(grpFx); i++)
      AddDispItem(DISP_ROW, grpFx[i], "");

   if(ArraySize(grpIx) > 0)
     {
      AddDispItem(DISP_SEP, -1, "INDICES & OIL  (C = TODAY \x00B7 F = IMM)");
      for(int i = 0; i < ArraySize(grpIx); i++)
         AddDispItem(DISP_ROW, grpIx[i], "");
     }

   if(g_viewEligible && ArraySize(g_disp) == 0)
      AddDispItem(DISP_MSG, -1, StringFormat("No eligible symbols right now \x2014 click [All %d] above", g_nRows));

   if(!g_viewEligible && ArraySize(grpOff) > 0)
     {
      AddDispItem(DISP_SEP, -1, "INELIGIBLE  (list / R3-S3 / EMA)");
      for(int i = 0; i < ArraySize(grpOff); i++)
         AddDispItem(DISP_ROW, grpOff[i], "");
     }

   g_dispN = ArraySize(g_disp);
  }

//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   if(t < 0.0) t = 0.0;
   if(t > 1.0) t = 1.0;
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound(( ia      & 0xFF) + ((( ib      & 0xFF) - ( ia      & 0xFF)) * t));
   int g  = (int)MathRound(((ia >> 8)  & 0xFF) + ((((ib >> 8)  & 0xFF) - ((ia >> 8)  & 0xFF)) * t));
   int bl = (int)MathRound(((ia >> 16) & 0xFF) + ((((ib >> 16) & 0xFF) - ((ia >> 16) & 0xFF)) * t));
   return((color)(r | (g << 8) | (bl << 16)));
  }

//+------------------------------------------------------------------+
void DelSlotContent(const string slot)
  {
   for(int i = ObjectsTotal(0, -1, -1) - 1; i >= 0; i--)
     {
      string name = ObjectName(0, i, -1, -1);
      if(StringFind(name, slot) == 0 && name != slot + "z")
         ObjectDelete(0, name);
     }
  }

//+------------------------------------------------------------------+
// objects are updated in place (never deleted and recreated) so scrolling doesn't flicker
void DrawPanel()
  {
   // if the background was dropped (template swap / first draw), clear stale objects so draw order stays clean
   if(ObjectFind(0, PREFIX + "bg") < 0)
      ObjectsDeleteAll(0, PREFIX);

   ArrayResize(g_used, 0);
   MeasureFont();
   BuildDisplayList();

   color cHead   = Mix(InpBgColor, clrWhite, 0.06);
   color cRecent = Mix(InpBgColor, clrWhite, 0.035);
   color cZebra  = Mix(InpBgColor, clrWhite, 0.03);
   color cDiv    = Mix(InpBgColor, clrWhite, 0.14);
   color cBorder = Mix(InpBgColor, clrWhite, 0.18);

   int pad         = 8;
   int hdrPadY     = 6;
   int hdrH        = 2 * g_lineH + hdrPadY;
   int recentLines = MathMax(1, g_recentN);
   int recH        = recentLines * g_lineH + 4;
   int colH        = g_lineH + 2;
   int legH        = g_lineH + 4;
   int total       = g_dispN;

   // overhead outside the scrolling grid
   int chromeH = 1 + hdrH + 1 + recH + 1 + colH + 2 + legH + pad / 2;

   // fit the chart's height (FxMomentumMatrix's rule); the rest scrolls
   int chartH  = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   int visible = total;
   if(chartH > 0)
     {
      int avail = chartH - 2 * InpY - chromeH;
      int fit   = avail / g_lineH;
      if(fit < total)
         visible = MathMin(total, MathMax(4, (avail - g_lineH) / g_lineH));
     }
   bool scroll = (visible < total);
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
            if(g_cells[k].sigDir > 0) buys++;
            else                      sells++;
           }
        }

   int    csmSt     = CsmState();
   int    fmmSt     = FmmState();
   int    immSt     = ImmState();
   bool   listsWarn = (UsesCsm() && csmSt == LIST_OFF) || (UsesFmm() && fmmSt == LIST_OFF) || ListsPaused();
   bool   pushWarn  = InpPush && g_pushState != PUSH_OK;
   bool   ledgerWarn = InpLedgerLink && g_ledgerState != LEDGER_OK;

   int    eligCnt = EligibleCount();
   string btnEligTxt = StringFormat("Eligible %s", eligCnt < 0 ? "?" : IntegerToString(eligCnt));
   string btnAllTxt  = StringFormat("All %d", g_nRows);
   int    btnEligW   = CX(StringLen(btnEligTxt) + 1.4);
   int    btnAllW    = CX(StringLen(btnAllTxt) + 1.4);

   string titleStr = StringFormat("SMA%d ENGULF v%s", InpMAPeriod, SES_VERSION);
   string sigStr   = (buys == 0 && sells == 0) ? "0 signals"
                     : (buys > 0 && sells > 0 ? StringFormat("%d BUY  %d SELL", buys, sells)
                        : (buys > 0 ? StringFormat("%d BUY", buys) : StringFormat("%d SELL", sells)));

   // Row 2 status pills
   string listPillTxt = (InpListSource == SRC_ALL ? "All pairs" : ModeText())
                        + (InpTlOnly ? " + TL" : "")
                        + (ListsPaused() ? " (PAUSED)" : (MissingText() != "" ? " (wait)" : ""));
   string winTxt = InpAlertWindow ? WindowState() : (MondayOff() ? "no Mon alerts" : "all hours");
   bool   winOpen = !MondayOff() && (!InpAlertWindow || InAlertWindow());
   string pushTxt = InpPush ? (g_pushState == PUSH_OK ? "Push ON" : "PUSH OFF") : "";
   string ledTxt  = InpLedgerLink ? LedgerText() : "";
   string scanTxt = (g_lastScan == 0) ? "Scanning..."
                    : ("Scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
                       + (g_pending > 0 ? StringFormat(" (load %d)", g_pending) : ""));

   int wListP = CX(StringLen(listPillTxt) + 1.4);
   int wWinP  = CX(StringLen(winTxt) + 1.4);
   int wPushP = (pushTxt != "") ? CX(StringLen(pushTxt) + 1.4) : 0;
   int wLedP  = (ledTxt != "")  ? CX(StringLen(ledTxt) + 1.4)  : 0;
   int pillsW = wListP + 6 + wWinP + (wPushP > 0 ? 6 + wPushP : 0) + (wLedP > 0 ? 6 + wLedP : 0);

   int row1W  = CX(StringLen(titleStr) + StringLen(sigStr) + 4) + btnEligW + 6 + btnAllW;
   int row2W  = pillsW + CX(StringLen(scanTxt) + 2);
   string legend = StringFormat("+ strong  ~ weak TL  |  touch SMA%d  |  GAP = CSM/IMM", InpMAPeriod);
   string foot   = scroll ? StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + visible, total) : "";

   int rowChars = COL_TF0 + g_nTf * TF_PITCH - 1;
   int textW    = MathMax(CX(rowChars), MathMax(row1W, row2W));
   uint mw = 0, mh = 0;
   if(TextGetSize(legend, mw, mh)) textW = MathMax(textW, (int)mw);
   if(foot != "" && TextGetSize(foot, mw, mh)) textW = MathMax(textW, (int)mw);

   int sbW    = scroll ? g_lineH : 0;
   int width  = textW + pad * 2 + (scroll ? sbW + 6 : 0);
   int height = chromeH + visible * g_lineH + (scroll ? g_lineH : 0);

   g_px1 = InpX;
   g_py1 = InpY;
   g_px2 = InpX + width;
   g_py2 = InpY + height;
   CreateRect(PREFIX + "bg", InpX, InpY, width, height, InpBgColor, cBorder, 0);

   int x     = InpX + pad;
   int right = InpX + width - pad;
   int y     = InpY + 1;

   //--- header band + left accent stripe --------------------------------
   CreateRect(PREFIX + "hd_bg",  InpX + 1, y, width - 2, hdrH, cHead, cHead, 0);
   CreateRect(PREFIX + "hd_acc", InpX + 1, y, 3,         hdrH, InpAccentColor, InpAccentColor, 1);

   string hdrTip = "Direction: " + DirRuleText() + ". Trigger: CandleSetups' engulfing"
                   + (InpOutsideTrigger ? " or outside bar" : "")
                   + (InpCloseFib > 0.0 ? StringFormat(", closing at or beyond the %.1f%% fib level of its own range.", InpCloseFib) : ".")
                   + (InpMaxMiddle > 0 ? StringFormat(" The engulfed candle may be up to %d pin bars / hanging men back.", InpMaxMiddle) : "")
                   + (InpBandRule ? " Not if the trigger touches the middle and an outer Bollinger band." : "")
                   + (InpEmaFilter ? " A BUY's trigger closes above the " + EmaName() + ", a SELL's below it." : "")
                   + " Touch: the SMA" + TolText() + ".";
   if(InpStochFilter)
     {
      hdrTip += StringFormat(" STO: StochDivergence's blue Sto Main line (%d,%d) at or below %.0f for a BUY / at or above %.0f"
                             " for a SELL on the trigger candle or the %d before it", InpStochK, InpStochSlowing,
                             InpStochLow, InpStochHigh, InpStochBars - 1);
      hdrTip += InpStochSigSide ? StringFormat(", and below / above %.0f on the trigger candle itself.", InpStochMid) : ".";
     }

   int hy1  = y + 4;
   int pillH = g_lineH - 2;
   CreateLabelEx(PREFIX + "hdr", x, hy1 + 1, titleStr, InpHeaderColor, hdrTip, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   color sigClr = (buys > 0 && sells == 0) ? InpBuyColor : ((sells > 0 && buys == 0) ? InpSellColor : (buys + sells > 0 ? InpPairColor : InpDimColor));
   CreateLabelEx(PREFIX + "hsig", x + CX(StringLen(titleStr) + 2), hy1 + 1, sigStr, sigClr,
                 "Allowed BUY / SELL signals currently visible across all pairs", InpFontSize, (buys + sells > 0) ? FONT_BOLD : FONT_NAME, ANCHOR_LEFT_UPPER, 2);

   // clickable view toggles on right of header row 1
   int bxAll  = right - btnAllW;
   int bxElig = bxAll - 6 - btnEligW;
   color bgActive   = Mix(cHead, InpAccentColor, 0.28);
   color bgInactive = Mix(cHead, clrWhite, 0.04);
   CreatePill(PREFIX + "btn_elig", PREFIX + "btn_elig_t", bxElig, hy1, btnEligW, pillH,
              g_viewEligible ? bgActive : bgInactive, g_viewEligible ? InpAccentColor : cBorder,
              btnEligTxt, g_viewEligible ? clrWhite : InpInfoColor,
              "Show only eligible / active symbols (sorted by signals, touches, and strongest gap)",
              g_viewEligible ? FONT_BOLD : FONT_NAME, g_fsS, 6);
   CreatePill(PREFIX + "btn_all", PREFIX + "btn_all_t", bxAll, hy1, btnAllW, pillH,
              !g_viewEligible ? bgActive : bgInactive, !g_viewEligible ? InpAccentColor : cBorder,
              btnAllTxt, !g_viewEligible ? clrWhite : InpInfoColor,
              "Show all symbols (eligible sorted on top, inactive pairs below)",
              !g_viewEligible ? FONT_BOLD : FONT_NAME, g_fsS, 6);

   // Row 2: status pills + scan time
   int hy2 = hy1 + g_lineH;
   int px  = x;
   color listBg  = listsWarn ? Mix(cHead, InpTouchColor, 0.22) : (MissingText() != "" ? Mix(cHead, InpTouchColor, 0.14) : Mix(cHead, InpAccentColor, 0.14));
   color listBd  = listsWarn ? InpTouchColor : Mix(cHead, InpAccentColor, 0.45);
   color listTxt = listsWarn ? InpTouchColor : InpPairColor;
   CreatePill(PREFIX + "st_list", PREFIX + "st_list_t", px, hy2, wListP, pillH, listBg, listBd, listPillTxt, listTxt, ListsTip(), FONT_NAME, g_fsS, 5);
   px += wListP + 6;

   string infoTip = !InpPush ? "Phone notifications are off (input \"Push to your phone\")."
                    : (pushWarn ? "Phone notifications can't be sent: " + PushProblem() + ". " + PushHowTo()
                       : "BUY / SELL alerts also go to the MT5 app on your phone (MetaQuotes ID in Tools > Options > Notifications). "
                         "At most 10 pushes a minute; several signals share one push.");
   if(InpAlertWindow)
      infoTip += " Alerts run " + (InpMondays ? "Monday" : "Tuesday") + " to Friday from "
                 + (InpStartMinutes > 0 ? StringFormat("%d min before ", InpStartMinutes) : "") + "the London open (" + InpLondonOpen + " London) to "
                 + (InpStopBefore > 0 ? StringFormat("%d min before ", InpStopBefore) : "") + "the London close (" + InpLondonClose
                 + " London), " + WindowText() + " on this PC's clock; daylight saving is followed. "
                 + (HasMxnRows() ? "USDMXN and EURMXN start at " + MxnStartText() + " (1.54). " : "")
                 + "A candle that closes at the window's end still alerts, within "
                 + IntegerToString(InpAlertWithin > 0 ? InpAlertWithin : 15) + " s of its close (1.55). "
                 + "Outside it the grid still shows every signal, but there's no popup or push.";
   if(InpAlertWindow && InpBusyDays)
      infoTip += StringFormat(" Busy days: after that, alerts carry on until %d min before the New York close (%s New York) "
                              "while FXVolIndex's Today is above %.2f, and stop for the day after the first full hour that reads "
                              "%.2f or less", InpNyStopBefore, InpNyClose, InpVolAbove, InpVolAbove)
                 + (!g_fxvLive ? "; FXVolIndex isn't running in this terminal, so they stop at the usual time." : VolTip());
   if(!InpMondays)
      infoTip += " On Mondays (London time) the grid still shows every signal, but nothing alerts or goes to the alert log, so Ledger doesn't record them.";
   if(InpLedgerLink)
      infoTip += LedgerTip();

   color winBg  = winOpen ? Mix(cHead, InpBuyOldColor, 0.18) : Mix(cHead, clrWhite, 0.04);
   color winBd  = winOpen ? Mix(cHead, InpBuyOldColor, 0.45) : cBorder;
   color winClr = winOpen ? InpBuyOldColor : InpDimColor;
   CreatePill(PREFIX + "st_win", PREFIX + "st_win_t", px, hy2, wWinP, pillH, winBg, winBd, winTxt, winClr, infoTip, FONT_NAME, g_fsS, 5);
   px += wWinP + 6;

   if(pushTxt != "")
     {
      color pBg  = pushWarn ? Mix(cHead, InpTouchColor, 0.22) : Mix(cHead, InpBuyOldColor, 0.16);
      color pBd  = pushWarn ? InpTouchColor : Mix(cHead, InpBuyOldColor, 0.42);
      color pClr = pushWarn ? InpTouchColor : InpBuyOldColor;
      CreatePill(PREFIX + "st_push", PREFIX + "st_push_t", px, hy2, wPushP, pillH, pBg, pBd, pushTxt, pClr, infoTip, FONT_NAME, g_fsS, 5);
      px += wPushP + 6;
     }
   if(ledTxt != "")
     {
      color lBg  = ledgerWarn ? Mix(cHead, InpTouchColor, 0.22) : Mix(cHead, InpBuyOldColor, 0.16);
      color lBd  = ledgerWarn ? InpTouchColor : Mix(cHead, InpBuyOldColor, 0.42);
      color lClr = ledgerWarn ? InpTouchColor : InpBuyOldColor;
      CreatePill(PREFIX + "st_led", PREFIX + "st_led_t", px, hy2, wLedP, pillH, lBg, lBd, ledTxt, lClr,
                 InpLedgerLink ? LedgerTip() : "", FONT_NAME, g_fsS, 5);
     }
   CreateLabelEx(PREFIX + "scan", right, hy2 + 1, scanTxt, g_pending > 0 ? InpTouchColor : InpInfoColor,
                 infoTip, g_fsS, FONT_NAME, ANCHOR_RIGHT_UPPER, 2);

   y += hdrH;
   CreateRect(PREFIX + "div_h", InpX + 1, y, width - 2, 1, cDiv, cDiv, 1);
   y += 1;

   //--- Recent Alerts strip --------------------------------------------
   bool recNew = (ObjectFind(0, PREFIX + "rec_bg") < 0);
   CreateRect(PREFIX + "rec_bg", InpX + 1, y, width - 2, recH, cRecent, cRecent, 0);
   int ry = y + 2;
   if(g_recentN == 0)
     {
      if(recNew && ObjectFind(0, PREFIX + "rec_empty") >= 0)
         ObjectDelete(0, PREFIX + "rec_empty");
      CreateLabelEx(PREFIX + "rec_empty", x, ry + 1, "RECENT   waiting for alerts this session\x2026",
                    InpDimColor, "The last 3 fired alerts appear here for quick one-click opening",
                    g_fsS, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
     }
   else
     {
      datetime nowLoc = TimeLocal();
      for(int i = 0; i < g_recentN; i++)
        {
         RecentAlert ra = g_recent[i];
         string rp = PREFIX + "rec_" + IntegerToString(i) + "_";
         bool up   = (ra.dir > 0);
         bool hot  = (nowLoc - ra.timeLocal <= 300);
         color dc  = up ? (hot ? InpBuyColor : InpBuyOldColor) : (hot ? InpSellColor : InpSellOldColor);
         color rbg = Mix(cRecent, dc, hot ? 0.14 : 0.06);
         string srcTag = ra.isIndex ? (ra.csmOk && ra.fmmOk ? "IMM+TODAY" : "IMM")
                                    : (ra.csmOk && ra.fmmOk ? "C+F" : (ra.csmOk ? "C" : (ra.fmmOk ? "F" : "-")));
         string gapTag = ra.isIndex ? StringFormat("val %+.1f", ra.gap) : StringFormat("gap %+.1f", ra.gap);
         string tlTag  = (ra.tlState == TL_STRONG ? "+" : (ra.tlState == TL_WEAK ? "~" : ""));
         string line   = StringFormat("%s %s  %-7s %-4s %-5s  %s · R2 %.2f · %s",
                                      (i == 0 ? "LAST" : "    "),
                                      TimeToString(ra.timeLocal, TIME_MINUTES),
                                      ra.pair, ra.tfName, (up ? "BUY" : "SELL") + tlTag,
                                      srcTag, ra.r2, gapTag);
         string rtip   = StringFormat("Click to open %s %s chart (%s at %s, %s, R2 %.2f, %s)",
                                      ra.pair, ra.tfName, up ? "BUY" : "SELL",
                                      TimeToString(ra.timeLocal, TIME_MINUTES), srcTag, ra.r2, gapTag);
         bool newRbg = (ObjectFind(0, rp + "bg") < 0);
         CreateRect(rp + "bg",  InpX + 1, ry, width - 2, g_lineH - 1, rbg, rbg, 1);
         CreateRect(rp + "acc", InpX + 1, ry, 3,         g_lineH - 1, dc,  dc,  2);
         ObjectSetString(0, rp + "bg",  OBJPROP_TOOLTIP, rtip);
         ObjectSetString(0, rp + "acc", OBJPROP_TOOLTIP, rtip);
         if(newRbg)
           {
            ObjectDelete(0, rp + "txt");
            ObjectDelete(0, rp + "open");
           }
         CreateLabelEx(rp + "txt",  x,     ry + 1, line, up ? (hot ? clrWhite : InpPairColor) : (hot ? clrWhite : InpPairColor), rtip,
                       g_fsS, hot ? FONT_BOLD : FONT_NAME, ANCHOR_LEFT_UPPER, 3);
         CreateLabelEx(rp + "open", right, ry + 1, "OPEN \x203A", InpAccentColor, rtip,
                       g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER, 3);
         ry += g_lineH;
        }
     }
   y += recH;
   CreateRect(PREFIX + "div_r", InpX + 1, y, width - 2, 1, cDiv, cDiv, 1);
   y += 2;

   //--- column headers -------------------------------------------------
   CreateLabelEx(PREFIX + "h_pair", x, y + 1, "PAIR", InpInfoColor, "Click a timeframe cell to open that chart", g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   CreateLabelEx(PREFIX + "h_d", x + CX(COL_BIAS), y + 1, "D", InpInfoColor,
                 "Daily bias now, DailyPivots' rule: price above (\x25B2) / below (\x25BC) today's PP", g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   CreateLabelEx(PREFIX + "h_c", x + CX(COL_CSM), y + 1, "C", InpInfoColor,
                 "CurrencyStrengthMatrix's POTENTIAL TRADES, built in"
                 + string(g_hasIndex ? "; on an index, IndexMomentumMatrix's TODAY" : ""), g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   if(UsesFmm() || g_hasIndex)
      CreateLabelEx(PREFIX + "h_f", x + CX(COL_FMM), y + 1, UsesFmm() ? "F" : "I", InpInfoColor,
                    UsesFmm()
                    ? ("FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS (M15+H1), built in"
                       + string(g_hasIndex ? "; on an index, IndexMomentumMatrix's momentum" : ""))
                    : "IndexMomentumMatrix (IMM) on indices & oil (FMM is off for FX)",
                    g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   CreateLabelEx(PREFIX + "h_g", x + CX(COL_GAP + 4.8), y + 1, "GAP", InpInfoColor,
                 "CSM strength spread (base minus quote); IMM momentum VALUE on indices & oil", g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER, 2);
   int tfAreaX = x + CX(COL_TF0);
   int tfAreaW = (right - (scroll ? sbW + 6 : 0)) - tfAreaX;
   int tfPitch = (g_nTf > 0) ? MathMax(CX(TF_PITCH), tfAreaW / g_nTf) : CX(TF_PITCH);
   int tfPillW = MathMax(CX(CELL_CHARS) + 3, MathMin(tfPitch - 6, CX(CELL_CHARS + 3)));

   for(int t = 0; t < g_nTf; t++)
      CreateLabelEx(PREFIX + "h_t" + IntegerToString(t), tfAreaX + t * tfPitch, y + 1, TfName(g_tfs[t]), InpInfoColor,
                    (g_m3Index && g_tfs[t] == PERIOD_M3)
                    ? "M3, scanned on the indices only (\"Scan M3 on the indices only\"). Click an index's cell to open it on M3"
                    : "Click a cell to open that pair on " + TfName(g_tfs[t]),
                    g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
   y += g_lineH;
   CreateRect(PREFIX + "div_c", InpX + 1, y, width - 2, 1, cDiv, cDiv, 1);
   y += 2;

   //--- grid rows (named by screen slot so scrolling doesn't flicker) --
   int listY = y;
   int rowAreaW = (scroll ? (InpX + width - pad - sbW - 4) : (InpX + width - 1)) - (InpX + 1);
   ArrayResize(g_slotRow, visible);
   for(int s = 0; s < visible; s++)
     {
      int      di   = first + s;
      DispItem item = g_disp[di];
      string   slot = PREFIX + "r" + IntegerToString(s) + "_";

      if(item.kind == DISP_SEP)
        {
         g_slotRow[s] = -1;
         DelSlotContent(slot);
         ObjectDelete(0, slot + "z");
         CreateRect(slot + "sep_l", x, y + g_lineH - 2, textW - (scroll ? sbW + 4 : 0), 1, cDiv, cDiv, 1);
         CreateLabelEx(slot + "sep_t", x, y + 1, item.label, InpAccentColor, item.label, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, 2);
         y += g_lineH;
         continue;
        }
      if(item.kind == DISP_MSG)
        {
         g_slotRow[s] = -1;
         DelSlotContent(slot);
         ObjectDelete(0, slot + "z");
         CreateLabelEx(slot + "msg", x, y + 2, item.label, InpDimColor, "", InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
         y += g_lineH;
         continue;
        }

      int p = item.rowIdx;
      g_slotRow[s] = p;
      bool odd = (s % 2 == 1);
      if(odd)
        {
         bool newZ = (ObjectFind(0, slot + "z") < 0);
         CreateRect(slot + "z", InpX + 1, y, rowAreaW, g_lineH, cZebra, cZebra, 0);
         if(newZ)
            DelSlotContent(slot);
        }
      else
         ObjectDelete(0, slot + "z");

      bool rowHot = false;
      for(int t = 0; t < g_nTf; t++)
        {
         Cell cc = g_cells[p * g_nTf + t];
         if((cc.state == CELL_SIGNAL && Notifies(p, cc) && EligibleDir(p, cc.sigDir)) || (cc.state == CELL_TOUCH && EligibleDir(p, cc.trend)))
           { rowHot = true; break; }
        }
      bool anyEligible = EligibleDir(p, 1) || EligibleDir(p, -1);
      color nameClr    = anyEligible ? (rowHot ? clrWhite : InpPairColor) : InpDimColor;
      int   ryText    = y + 2;

      CreateLabelEx(slot + "n", x, ryText, StringFormat("%-7s", g_rows[p].name), nameClr, PairTip(p),
                    InpFontSize, rowHot ? FONT_BOLD : FONT_NAME, ANCHOR_LEFT_UPPER, 2);
      CreateLabelEx(slot + "d", x + CX(COL_BIAS), ryText, BiasMark(g_rows[p]), BiasColor(g_rows[p]), BiasTip(g_rows[p]),
                    InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
      if(g_rows[p].isIndex)
        {
         CreateLabelEx(slot + "c", x + CX(COL_CSM), ryText, TodayMark(p), TodayColor(p), TodayTip(p),
                       InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
         CreateLabelEx(slot + "f", x + CX(COL_FMM), ryText, ListMark(immSt, g_rows[p].imm),
                       ListColor(immSt, g_rows[p].imm), ImmTip(p), InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
        }
      else
        {
         CreateLabelEx(slot + "c", x + CX(COL_CSM), ryText, ListMark(csmSt, g_rows[p].csm),
                       ListColor(csmSt, g_rows[p].csm), ListTip("CurrencyStrengthMatrix's POTENTIAL TRADES", csmSt, g_rows[p].csm, "buy", "sell"),
                       InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
         if(UsesFmm())
            CreateLabelEx(slot + "f", x + CX(COL_FMM), ryText, ListMark(fmmSt, g_rows[p].fmm),
                          ListColor(fmmSt, g_rows[p].fmm), ListTip("FxMomentumMatrix_H1", fmmSt, g_rows[p].fmm, "UPTRENDS", "DOWNTRENDS"),
                          InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
         else if(ObjectFind(0, slot + "f") >= 0)
            ObjectDelete(0, slot + "f");
        }

      // GAP column (CSM spread for FX/Extras, IMM VALUE for Indices/Oil)
      bool gOk = false;
      double gapVal = PairGap(p, gOk);
      string gapTxt = (gOk && MathAbs(gapVal) >= 0.05) ? StringFormat("%+.1f", gapVal) : "\x00B7";
      color  gapClr = InpDimColor;
      if(gOk && anyEligible)
         gapClr = (gapVal > 0.0 ? InpBuyOldColor : (gapVal < 0.0 ? InpSellOldColor : InpDimColor));
      string gapTip = g_rows[p].isIndex ? ImmTip(p)
                      : (SesCsm::PairWhy(g_rows[p].name) + " (CSM strength gap: base minus quote)");
      CreateLabelEx(slot + "g", x + CX(COL_GAP + 4.8), ryText, gapTxt, gapClr, gapTip,
                    InpFontSize, FONT_NAME, ANCHOR_RIGHT_UPPER, 2);

      for(int t = 0; t < g_nTf; t++)
        {
         int   k     = p * g_nTf + t;
         Cell  c     = g_cells[k];
         int   cx    = tfAreaX + t * tfPitch;
         string ctxt = CellText(c);
         color  cclr = CellColor(p, c);
         string ctip = CellTip(p, t);

         bool isSigPill   = (c.state == CELL_SIGNAL && Notifies(p, c) && EligibleDir(p, c.sigDir));
         bool isTouchPill = (c.state == CELL_TOUCH && EligibleDir(p, c.trend));
         if(isSigPill || isTouchPill)
           {
            bool fresh = (isSigPill && c.sigAge == 0);
            color baseTint = isSigPill ? (c.sigDir > 0 ? InpBuyOldColor : InpSellOldColor) : InpTouchColor;
            color pillBg   = Mix(InpBgColor, baseTint, fresh ? 0.28 : 0.14);
            color pillBd   = fresh ? cclr : Mix(InpBgColor, baseTint, 0.35);
            CreatePill(slot + "pt" + IntegerToString(t), slot + "t" + IntegerToString(t),
                       cx - 2, y + 1, tfPillW, g_lineH - 2,
                       pillBg, pillBd, ctxt, cclr, ctip, fresh ? FONT_BOLD : FONT_NAME, InpFontSize, 3);
           }
         else
           {
            CreateLabelEx(slot + "t" + IntegerToString(t), cx, ryText, StringFormat("%-7s", ctxt),
                          cclr, ctip, InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
           }
        }
      y += g_lineH;
     }

   //--- legend & footer ------------------------------------------------
   y += 2;
   CreateRect(PREFIX + "div_l", InpX + 1, y, width - 2, 1, cDiv, cDiv, 1);
   y += 3;

   string legendTip = "BUY / SELL: ";
   legendTip += InpOutsideTrigger ? "engulfing or outside bar" : "engulfing";
   legendTip += " in the direction (" + DirRuleText() + ") after price touched the SMA";
   if(InpStochFilter)
      legendTip += " and the stochastic's blue line reached its level"
                   + (InpStochSigSide ? StringFormat(" (and is below / above %.0f on the signal candle)", InpStochMid) : "");
   legendTip += " (n = candles closed since). "
                "touch: everything but the trigger is in place, a trigger on this candle would count. ";
   if(InpDirFrom == DIR_BIAS)
      legendTip += "\x00B7: no setup. ";
   else
      legendTip += "\x25B2 / \x25BC / \x2500: direction up / down / none. ";
   legendTip += "D: daily bias. C / F: CurrencyStrengthMatrix's / FxMomentumMatrix_H1's list, built in"
                + string(g_hasIndex ? "; on an index (after the pairs) C is IndexMomentumMatrix's TODAY and F its momentum" : "")
                + ". GAP: CSM spread (IMM VALUE on indices). Grey: not on the lists (no alert).";
   CreateLabelEx(PREFIX + "legend", x, y, legend, InpInfoColor, legendTip, g_fsS, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
   y += g_lineH;
   if(scroll)
      CreateLabelEx(PREFIX + "foot", x, y, foot, InpInfoColor, "", g_fsS, FONT_NAME, ANCHOR_LEFT_UPPER, 2);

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

   // remove objects not used in this layout (e.g. toggling Eligible/All or collapsing pills)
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
   g_fsS = MathMax(7, InpFontSize - 1);
   TextSetFont(FONT_NAME, -InpFontSize * 10);
   uint w = 0, h = 0;
   if(TextGetSize("0000000000", w, h) && w > 0)
     {
      g_cw    = w / 10.0;
      g_fontH = (int)h;
      g_lineH = g_fontH + 5;
     }
   else
     {
      g_cw    = InpFontSize * 0.8;
      g_fontH = InpFontSize * 2;
      g_lineH = g_fontH + 5;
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
void CreateLabelEx(const string name, int x, int y, const string text, const color clr, const string tooltip,
                   const int fontSize, const string font, const ENUM_ANCHOR_POINT anchor, const int zorder)
  {
   bool isNew = (ObjectFind(0, name) < 0);
   EnsureObject(name, OBJ_LABEL);
   if(isNew)
     {
      ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
     }
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ANCHOR)    != anchor)   ObjectSetInteger(0, name, OBJPROP_ANCHOR,    anchor);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)        ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)        ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_FONTSIZE)  != fontSize) ObjectSetInteger(0, name, OBJPROP_FONTSIZE,  fontSize);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_COLOR)     != clr)      ObjectSetInteger(0, name, OBJPROP_COLOR,     clr);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ZORDER)    != zorder)   ObjectSetInteger(0, name, OBJPROP_ZORDER,    zorder);
   if(isNew || ObjectGetString(0,  name, OBJPROP_FONT)      != font)     ObjectSetString(0,  name, OBJPROP_FONT,      font);
   if(isNew || ObjectGetString(0,  name, OBJPROP_TEXT)      != text)     ObjectSetString(0,  name, OBJPROP_TEXT,      text);
   string tipVal = (tooltip == "" ? "\n" : tooltip);
   if(isNew || ObjectGetString(0,  name, OBJPROP_TOOLTIP)   != tipVal)   ObjectSetString(0,  name, OBJPROP_TOOLTIP,   tipVal);
  }

//+------------------------------------------------------------------+
void CreateLabel(const string name, int x, int y, const string text, const color clr, const string tooltip)
  {
   CreateLabelEx(name, x, y, text, clr, tooltip, InpFontSize, FONT_NAME, ANCHOR_LEFT_UPPER, 2);
  }

//+------------------------------------------------------------------+
void CreatePill(const string bgName, const string lblName, int x, int y, int w, int h,
                const color bg, const color border, const string text, const color textClr,
                const string tooltip, const string font = FONT_NAME, const int fontSize = 0,
                const int padX = 5)
  {
   bool created = (ObjectFind(0, bgName) < 0);
   CreateRect(bgName, x, y, MathMax(4, w), MathMax(4, h), bg, border, 1);
   ObjectSetString(0, bgName, OBJPROP_TOOLTIP, tooltip == "" ? "\n" : tooltip);
   if(created && ObjectFind(0, lblName) >= 0)
      ObjectDelete(0, lblName);
   int fs = (fontSize > 0) ? fontSize : InpFontSize;
   int ty = y + MathMax(0, (h - (fs == g_fsS ? g_fontH - 1 : g_fontH)) / 2);
   CreateLabelEx(lblName, x + padX, ty, text, textClr, tooltip, fs, font, ANCHOR_LEFT_UPPER, 2);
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
// the grid's timeframes, in order; m3 = an M3 column (InpM3, or since
// 1.44 InpM3Indices for the index rows alone)
void BuildTfs(const bool m3)
  {
   ArrayResize(g_tfs, 0);
   AddTf(InpM1,  PERIOD_M1);
   AddTf(InpM2,  PERIOD_M2);
   AddTf(m3,     PERIOD_M3);
   AddTf(InpM4,  PERIOD_M4);
   AddTf(InpM5,  PERIOD_M5);
   AddTf(InpM6,  PERIOD_M6);
   AddTf(InpM10, PERIOD_M10);
   AddTf(InpM12,     PERIOD_M12);
   AddTf(InpScanM15, PERIOD_M15);
   AddTf(InpUseM20,  PERIOD_M20);
   AddTf(InpScanM30, PERIOD_M30);
   AddTf(InpH1,      PERIOD_H1);
   AddTf(InpH2,  PERIOD_H2);
   AddTf(InpH3,  PERIOD_H3);
   AddTf(InpH4,  PERIOD_H4);
   AddTf(InpH6,  PERIOD_H6);
   AddTf(InpH8,  PERIOD_H8);
   AddTf(InpH12, PERIOD_H12);
   AddTf(InpD1,  PERIOD_D1);
   AddTf(InpW1,  PERIOD_W1);
   g_nTf = ArraySize(g_tfs);
  }

//+------------------------------------------------------------------+
// pair row p's cell on timeframe t isn't scanned (1.44): the M3 column
// is there for the index rows alone (InpM3Indices without InpM3)
bool CellOff(const int p, const int t)
  {
   return(g_m3Index && !g_rows[p].isIndex && g_tfs[t] == PERIOD_M3);
  }

//+------------------------------------------------------------------+
void ScrollBy(const int delta)
  {
   int maxScroll = MathMax(0, g_dispN - g_visible);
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
string ViewGv()
  {
   return(GV_VIEW + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
void SaveViewGv()
  {
   string gv = ViewGv();
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, g_viewEligible ? 1.0 : 0.0);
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
// " (within 0.15 ATR)", or "" when the SMA must be reached
string TolText()
  {
   if(InpTouchTolAtr <= 0.0)
      return("");
   return(StringFormat(" (within %.2f ATR)", InpTouchTolAtr));
  }

//+------------------------------------------------------------------+
string DirRuleText()
  {
   switch(InpDirFrom)
     {
      case DIR_SMA:  return(StringFormat("SMA%d slope over %d candles", InpMAPeriod, InpSlopeBars));
      case DIR_BOTH: return(StringFormat("daily bias and SMA%d slope agreeing", InpMAPeriod));
      default:       return("daily bias, close above / below today's PP");
     }
  }

//+------------------------------------------------------------------+
// the D column: today's bias from the bid, as DailyPivots shows it
string BiasMark(const PairRow &r)
  {
   if(!r.ok || r.pp <= 0.0)
      return("?");
   if(r.bias > 0)
      return("\x25B2");
   if(r.bias < 0)
      return("\x25BC");
   return("\x2500");
  }

//+------------------------------------------------------------------+
color BiasColor(const PairRow &r)
  {
   if(!r.ok || r.pp <= 0.0 || (InpPivotStop && r.extHit))
      return(InpDimColor);                   // grey too once R3 / S3 was hit: no new signals today
   if(InpEmaFilter && r.emaSide != 0 && r.emaSide != r.bias)
      return(InpDimColor);                   // and while price is on the other side of the EMA: no signals now
   if(r.bias > 0)
      return(InpBuyOldColor);
   if(r.bias < 0)
      return(InpSellOldColor);
   return(InpDimColor);
  }

//+------------------------------------------------------------------+
string BiasTip(const PairRow &r)
  {
   if(!r.ok)
      return("Daily bias: pair not found");
   if(r.pp <= 0.0)
      return("Daily bias: daily bars loading");
   string s = StringFormat("Daily bias: %s (%s PP %s), DailyPivots' rule. R3 %s, S3 %s",
                           r.bias > 0 ? "BULLISH" : (r.bias < 0 ? "BEARISH" : "NEUTRAL"),
                           r.bias > 0 ? "above" : (r.bias < 0 ? "below" : "at"), DoubleToString(r.pp, r.digits),
                           DoubleToString(r.r3, r.digits), DoubleToString(r.s3, r.digits));
   if(InpPivotStop && r.extHit)
      s += ": hit today, so no new signals on this pair until tomorrow";
   s += ".";
   if(InpEmaFilter)
     {
      if(r.emaSide == 0)
         s += " " + EmaName() + (r.emaOk ? ": price at it." : ": loading.");
      else
        {
         s += StringFormat(" %s %s: price %s it", EmaName(), DoubleToString(r.emaNow, r.digits),
                           r.emaSide > 0 ? "above" : "below");
         s += (r.emaSide == r.bias) ? "." : StringFormat(", so no %s now.", r.bias > 0 ? "BUYs" : "SELLs");
        }
     }
   return(s);
  }

//+------------------------------------------------------------------+
// "Eligible: 6/28 pairs, on both lists  |  CSM ready  |  FMM ready"
// (1.39, BandReversalScanner 1.01's layout; "Alerts: CSM and FMM lists
// (built in)  |  ..." in 1.37-1.38, the count in the header in 1.38)
string ListsLine()
  {
   if(InpListSource == SRC_ALL)
      return("Alerts: all pairs" + (InpTlOnly ? " + TL" : "") + " (CSM / FMM lists ignored)");
   int    e = EligibleCount();
   string s = "Eligible: " + (e < 0 ? "?" : IntegerToString(e)) + "/" + IntegerToString(g_nRows)
              + (g_hasIndex ? " symbols, " : " pairs, ")      // 1.42: with index rows
              + RuleShort() + (InpTlOnly ? " + TL" : "")
              + "  |  CSM " + StateText(CsmState())
              + "  |  FMM " + StateText(FmmState());
   if(g_hasIndex && ImmState() != LIST_LIVE)                  // 1.42: only while it isn't ready
      s += "  |  IMM " + StateText(ImmState());
   if(ListsPaused())
      s += "  |  PAUSED";
   return(s);
  }

//+------------------------------------------------------------------+
// the list mode in a few words, for the lists line (1.39)
string RuleShort()
  {
   switch(InpListSource)
     {
      case SRC_CSM:    return("on the CSM list");
      case SRC_FMM:    return("on the FMM list");
      case SRC_EITHER: return("on either list");
      case SRC_BOTH:   return("on both lists");
     }
   return("all pairs");
  }

//+------------------------------------------------------------------+
// pairs found at this broker that the list mode lets alert now, at least
// one way (the bright names; 1.38, as BandReversalScanner 1.01); -1 while
// a list the mode uses isn't built. All found pairs with All pairs.
int EligibleCount()
  {
   if(MissingText() != "")
      return(-1);
   int n = 0;
   for(int p = 0; p < g_nRows; p++)
      if(EligibleDir(p, 1) || EligibleDir(p, -1))
         n++;
   return(n);
  }

//+------------------------------------------------------------------+
// "Eligible now (6 of 28): AUDCAD (BUY only), EURJPY (SELL only), ..." for
// the lists tooltip (1.39, BandReversalScanner 1.01's text)
string EligibleText()
  {
   int e = EligibleCount();
   if(e < 0)
      return("Eligible: not known until the lists are ready. ");
   string names = "";
   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].ok)
         continue;
      bool buy = EligibleDir(p, 1), sell = EligibleDir(p, -1);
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
   if(InpListSource == SRC_ALL)
      return("Every pair alerts. Set \"Alert only for pairs listed by\" to use CurrencyStrengthMatrix's or FxMomentumMatrix_H1's list." + tl);
   return(EligibleText() + "A BUY alerts only when the " + ModeText() + " has the pair as a buy / uptrend, a SELL as a sell / downtrend." + tl + " "
          "Pairs it rules out have grey names. "
          "Symbols that already hit R3/S3 today or are on the wrong side of " + EmaName() + " are excluded from Eligible. "
          "The scanner builds both lists itself (1.36) with CurrencyStrengthMatrix's and FxMomentumMatrix_H1's own code "
          "and default settings, so neither has to run. "
          "ready = its H1 / H4 (CSM) or M15 / H1 (FMM) bars have loaded and the list is rebuilt every scan. "
          "loading = those bars are still loading: its alerts wait. "
          "off = still loading after a minute. "
          "PAUSED = no list to go by, so no alerts." + IndexListText() + CheckText());
  }

//+------------------------------------------------------------------+
// the index rows' rule, for the lists tooltip (1.42)
string IndexListText()
  {
   if(!g_hasIndex)
      return("");
   return(StringFormat(" Indices (after the pairs): IndexMomentumMatrix's momentum and TODAY instead, both built in with its own code "
                       "and defaults. A BUY alerts at VALUE %+.1f or more (M15 + H1) with TODAY UP (price above the high of the cash "
                       "session's first %d minutes and above the session VWAP), a SELL at %+.1f or less with TODAY DOWN (below both). "
                       "So an index alerts only in its cash session, and not in its first %d minutes",
                       SesFmm::InpMinValue, ICT_RangeMin(), -SesFmm::InpMinValue, ICT_RangeMin())
          + (InpIndexCashOnly ? "." : " (TODAY runs in cash hours only).")
          + (g_hasOil ? " Oil (XTIUSD, XBRUSD, 1.50) the same way, its session 08:00 London to 14:30 New York." : "")
          + " IMM " + StateText(ImmState()) + ".");
  }

//+------------------------------------------------------------------+
// the C column on an index row (1.43): IMM's TODAY, as its TODAY column
// says it: up / down arrow, a dot when mixed, ? while its opening range
// forms or M1 bars load, - while the cash session is closed
string TodayMark(const int p)
  {
   switch(g_rows[p].ct.state)
     {
      case ICT_OK:   return(g_rows[p].ct.dir > 0 ? "\x25B2" : (g_rows[p].ct.dir < 0 ? "\x25BC" : "\x00B7"));
      case ICT_WAIT: return("?");
     }
   return("-");
  }

//+------------------------------------------------------------------+
color TodayColor(const int p)
  {
   if(g_rows[p].today > 0)
      return(InpBuyOldColor);
   if(g_rows[p].today < 0)
      return(InpSellOldColor);
   return(InpDimColor);
  }

//+------------------------------------------------------------------+
// the C column's tooltip on an index row (1.43): IndexCashTrend's own
string TodayTip(const int p)
  {
   return("IndexMomentumMatrix's TODAY (built in). " + ICT_Tip(g_rows[p].ct, g_rows[p].name, g_rows[p].sym)
          + " A BUY needs UP, a SELL DOWN, with IMM's momentum (F) the same way.");
  }

//+------------------------------------------------------------------+
// "momentum up, TODAY mixed": an index's two readings now (1.43)
string ImmTodayNow(const int p)
  {
   string m = !g_immLive ? "loading" : (g_rows[p].imm > 0 ? "up" : (g_rows[p].imm < 0 ? "down" : "flat"));
   string t;
   switch(g_rows[p].ct.state)
     {
      case ICT_OK:   t = g_rows[p].ct.dir > 0 ? "UP" : (g_rows[p].ct.dir < 0 ? "DOWN" : "mixed"); break;
      case ICT_WAIT: t = "waiting"; break;
      case ICT_SHUT: t = "closed"; break;
      default:       t = "none";
     }
   return("momentum " + m + ", TODAY " + t);
  }

//+------------------------------------------------------------------+
// the F column's tooltip on an index row (1.42)
string ImmTip(const int p)
  {
   string src = "IndexMomentumMatrix (M15 + H1, built in)";
   int    st  = ImmState();
   if(st == LIST_WAIT)
      return(src + ": its data is loading (off after a minute)");
   if(st == LIST_OFF || !g_fmmM[p].primOk)
      return(src + ": not available, its data hasn't loaded");
   string v = StringFormat("VALUE %+.2f", g_fmmM[p].value);
   if(g_rows[p].imm > 0)
      return(src + ": up, " + v);
   if(g_rows[p].imm < 0)
      return(src + ": down, " + v);
   return(src + ": flat, " + v + StringFormat(" (needs %.1f either way)", SesFmm::InpMinValue));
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
      return(st == LIST_WAIT ? InpDimColor : InpTouchColor);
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
   string why = "";
   if((Allowed(p, 1) || Allowed(p, -1)) && !(EligibleDir(p, 1) || EligibleDir(p, -1)))
     {
      if(InpPivotStop && g_rows[p].extHit)
         why = ", ineligible: R3/S3 hit today";
      else if(InpEmaFilter && g_rows[p].emaOk && g_rows[p].emaNow > 0.0)
         why = ", ineligible: wrong side of " + EmaName();
     }
   return(g_rows[p].name + (g_rows[p].sym != g_rows[p].name ? " (" + g_rows[p].sym + ")" : "")
          + (g_rows[p].isIndex ? (IsOilRow(p) ? ", oil, read as IndexMomentumMatrix's indices: "   // 1.50
                                              : ", one of IndexMomentumMatrix's indices: ") + CashText(p) : "")   // 1.42
          + (IsMxnRow(p) && InpAlertWindow ? ", alerts from " + MxnStartText() + ", not before" : "")   // 1.54
          + why
          + ". Click a timeframe cell to open that chart.");
  }

//+------------------------------------------------------------------+
string CellText(const Cell &c)
  {
   switch(c.state)
     {
      case CELL_LOADING: return("\x00B7\x00B7");
      case CELL_NA:      return("n/a");
      case CELL_OFF:     return("");         // 1.44
      case CELL_SIGNAL:  return((c.sigDir > 0 ? "BUY" : "SELL") + TlMark(c) + (c.sigAge > 0 ? " " + IntegerToString(c.sigAge) : ""));
      case CELL_TOUCH:   return(c.trend > 0 ? "\x25B2 touch" : "\x25BC touch");
     }
   // with the daily bias the direction is the same on every timeframe: it's in the D column
   if(InpDirFrom == DIR_BIAS)
      return("\x00B7");
   if(c.trend > 0)
      return("\x25B2");
   if(c.trend < 0)
      return("\x25BC");
   return("\x2500");
  }

//+------------------------------------------------------------------+
// grey when the list mode wouldn't alert in that direction
color CellColor(const int p, const Cell &c)
  {
   switch(c.state)
     {
      case CELL_LOADING:
      case CELL_NA:
      case CELL_OFF:
         return(InpDimColor);
      case CELL_SIGNAL:
         if(!Notifies(p, c) || !EligibleDir(p, c.sigDir))
            return(InpDimColor);
         if(c.sigDir > 0)
            return(c.sigAge == 0 ? InpBuyColor : InpBuyOldColor);
         return(c.sigAge == 0 ? InpSellColor : InpSellOldColor);
      case CELL_TOUCH:
         return(EligibleDir(p, c.trend) ? InpTouchColor : InpDimColor);
     }
   if(InpDirFrom == DIR_BIAS || c.trend == 0 || !EligibleDir(p, c.trend))
      return(InpDimColor);
   return(c.trend > 0 ? InpUpColor : InpDownColor);
  }

//+------------------------------------------------------------------+
string CellTip(const int p, const int t)
  {
   int    k   = p * g_nTf + t;
   string pre = g_rows[p].name + " " + TfName(g_tfs[t]) + ": ";
   string sma = StringFormat("SMA%d ", InpMAPeriod);
   if(g_cells[k].state == CELL_NA)
      return(pre + "not found at this broker");
   if(g_cells[k].state == CELL_OFF)            // 1.44
      return(pre + "not scanned: M3 is on for the indices only (\"Scan M3 on the indices only\"). "
             "\"Scan M3\" scans the pairs on M3 too. Click to open " + g_rows[p].name + " on the next timeframe.");
   if(g_cells[k].state == CELL_LOADING)
      return(pre + "history loading");

   string slope = (g_cells[k].slope > 0) ? "rising" : (g_cells[k].slope < 0 ? "falling" : "flat");
   string now   = sma + slope + " (" + DoubleToString(g_cells[k].sma, g_rows[p].digits) + ")"
                  + StringFormat(", stoch %.0f", g_cells[k].sto);
   string click = ". " + ClickText(p, t);
   if(g_cells[k].state == CELL_SIGNAL)
     {
      int    dir = g_cells[k].sigDir;
      int    age = g_cells[k].sigAge;
      string s   = pre + (dir > 0 ? "bullish " : "bearish ") + TriggerText(g_cells[k].sigKind, g_cells[k].sigMid)
                   + " on " + CandleTime(g_cells[k].sigTime) + " after a " + sma + "touch" + TolText() + ", "
                   + DirText(dir, g_cells[k].sigPP > 0.0 ? DoubleToString(g_cells[k].sigPP, g_rows[p].digits) : "");
      if(InpStochFilter)
        {
         s += StringFormat(", stoch %s %.0f (%.0f)", dir > 0 ? "down to" : "up to", g_cells[k].sigSto,
                           dir > 0 ? InpStochLow : InpStochHigh);
         if(InpStochSigSide)
            s += StringFormat(" and %.0f on the signal candle (%s %.0f)", g_cells[k].sigStoBar,
                              dir > 0 ? "below" : "above", InpStochMid);
        }
      s += StringFormat(", closed at %.0f%% of its range", g_cells[k].sigClose);
      if(InpEmaFilter)
         s += StringFormat(" and %s the %s (%s)", dir > 0 ? "above" : "below", EmaName(),
                           DoubleToString(g_cells[k].sigEma, g_rows[p].digits));
      if(InpTrendR2Filter)
         s += StringFormat(", trend R2 %.2f", g_cells[k].sigR2);
      if(InpFilterSwingRoom)
         s += StringFormat(", room %.2fR", g_cells[k].sigRoom);
      if(InpMaxTriggerFilter)
         s += StringFormat(", bar %.2fx ATR", g_cells[k].sigRngAtr);
      if(InpFilterOuterBand)
         s += StringFormat(", outer BB %.2f SD", g_cells[k].sigOuterZ);
      if(InpEmaFilter && InpFilterEmaClear)
         s += StringFormat(", EMA %.1f ATR", g_cells[k].sigEmaDist);
      s += ", " + (age == 0 ? "the last closed candle" : IntegerToString(age) + " candle" + (age == 1 ? "" : "s") + " ago")
           + ". " + TlTip(g_cells[k], g_rows[p].digits) + " Now " + now + ".";
      if(g_rows[p].isIndex)                     // 1.42
        {
         if(InpListSource != SRC_ALL)
            s += Allowed(p, dir) ? " IMM's momentum and TODAY point this way."
                 : " IMM's momentum and TODAY don't both point this way (" + ImmTodayNow(p) + "): no alert.";   // 1.43
         if(InpIndexCashOnly && g_rows[p].ss.hasSess)
            s += " Alerts in its " + CashText(p) + ".";
        }
      else if(InpListSource != SRC_ALL)
         s += Allowed(p, dir) ? " On the " + ModeText() + "." : " Not on the " + ModeText() + ": no alert.";
      if(InpTlOnly && g_cells[k].tlState == TL_NONE)
         s += " Alerts are set to trendline breaks only: no alert.";
      return(s + " " + ClickText(p, t));
     }
   if(g_cells[k].state == CELL_TOUCH)
      return(pre + now + ", price reached the SMA" + TolText()
             + (InpStochFilter ? StringFormat(" and the stoch reached %.0f", g_cells[k].trend > 0 ? InpStochLow : InpStochHigh)
                                 + (InpStochSigSide ? StringFormat(" and is %s %.0f now", g_cells[k].trend > 0 ? "below" : "above",
                                                                   InpStochMid) : "") : "")
             + (InpEmaFilter ? ", price " + (g_cells[k].trend > 0 ? "above" : "below") + " the " + EmaName() : "")
             + (InpTrendR2Filter ? StringFormat(", trend R2 %.2f", g_cells[k].r2) : "")
             + ": a " + (g_cells[k].trend > 0 ? "bullish" : "bearish")
             + (InpOutsideTrigger ? " engulfing or outside bar" : " engulfing") + " closing on this candle would signal" + click);
   if(g_cells[k].trend == 0)
      return(pre + "no direction (" + DirRuleText() + "). Now " + now + click);
   if(InpPivotStop && g_rows[p].extHit)
      return(pre + "R3 / S3 already hit today: no new signals until tomorrow. Now " + now + click);
   if(InpEmaFilter && g_cells[k].trend != 0 && g_rows[p].emaSide != 0 && g_rows[p].emaSide != g_cells[k].trend)
      return(pre + "direction " + (g_cells[k].trend > 0 ? "BUY" : "SELL") + ", but price is "
             + (g_rows[p].emaSide > 0 ? "above" : "below") + " the " + EmaName() + ": no "
             + (g_cells[k].trend > 0 ? "BUYs" : "SELLs") + " now. Now " + now + click);
   if(InpTrendR2Filter && g_cells[k].r2 < InpTrendR2Min - 1e-9)
      return(pre + "direction " + (g_cells[k].trend > 0 ? "BUY" : "SELL")
             + StringFormat(", but choppy (trend R2 %.2f, need %.2f): no %s now. Now ",
                            g_cells[k].r2, InpTrendR2Min, g_cells[k].trend > 0 ? "BUYs" : "SELLs")
             + now + click);
   if(InpEmaFilter && InpFilterEmaClear && g_rows[p].emaOk && g_cells[k].emaDist < InpEmaClearAtr - 1e-9)
      return(pre + "direction " + (g_cells[k].trend > 0 ? "BUY" : "SELL")
             + StringFormat(", but too close to %s (%.1f ATR, need %.1f): no %s now. Now ",
                            EmaName(), g_cells[k].emaDist, InpEmaClearAtr, g_cells[k].trend > 0 ? "BUYs" : "SELLs")
             + now + click);
   if(InpFilterOuterBand && g_cells[k].outerZ < InpOuterBandDev - 1e-9)
      return(pre + "direction " + (g_cells[k].trend > 0 ? "BUY" : "SELL")
             + StringFormat(", but no outer-band push yet (%.2f SD, need %.1f): no %s now. Now ",
                            g_cells[k].outerZ, InpOuterBandDev, g_cells[k].trend > 0 ? "BUYs" : "SELLs")
             + now + click);
   return(pre + "direction " + (g_cells[k].trend > 0 ? "BUY" : "SELL") + ", no setup. Now " + now + click);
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
