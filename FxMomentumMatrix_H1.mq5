//+------------------------------------------------------------------+
//|                                        FxMomentumMatrix_H1.mq5    |
//|   FX Momentum Matrix, M15+H1 version (originally H1+H2, file and  |
//|   FMMH1_ prefix kept so charts and SmaEngulfScanner stay linked): |
//|   IndexMomentumMatrix for the 28 major FX pairs (since 1.12 also  |
//|   SGD / gold, 1.15 XAGUSD, 1.16 USDMXN / EURMXN, 1.17 M15+H1),    |
//|   for picking pairs before M15-M5 entries. Pairs                  |
//|   moving up are listed under UPTRENDS, pairs moving down under    |
//|   DOWNTRENDS, each with its momentum value, move state (EARLY /   |
//|   RUN / PULL / EXT / RANGE) and the furthest daily Fib pivot hit  |
//|   today. Insight only: no signals, alerts or trades.              |
//|                                                                   |
//|   This file holds the inputs. Everything else is in               |
//|   Include/FxMomentumMatrix.mqh, shared with FxMomentumMatrix_HTF  |
//|   since 1.08 (1.00-1.05 shared it with an M30 version, removed in |
//|   1.06); the math is Include/IndexMomentumCore.mqh, shared with   |
//|   IMM. Object prefix FMMH1_. Design notes: docs/FxMomentumMatrix  |
//|   .md.                                                            |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.18"
#property description "FX Momentum Matrix, M15+H1 version: the 28 major pairs (plus the SGD pairs and gold since 1.12, XAGUSD since 1.15, USDMXN and EURMXN since 1.16) split into uptrends and downtrends, with momentum value and move state (EARLY / RUN / PULL / EXT / RANGE). IndexMomentumMatrix's math. Insight only."
#property indicator_chart_window
#property indicator_plots 0

#define FMM_VERSION   "M15"
#define PREFIX        "FMMH1_"
#define FMM_TEST_NOTE "M15 + H1 momentum (IMM's timeframes, since 1.17); on Fusion's 2022-2026 H1 data, price moved slightly against the arrow in the 1-2 h after a row turned EARLY / RUN. Thresholds tested there"
#define FMM_PIVOT     true          // PIVOT column (daily Fib pivot hit today)

enum ENUM_IMM_TF_MODE
  {
   IMM_TF_FIXED = 0,         // Fixed: Primary (+ Confirmation) timeframe settings
   IMM_TF_CHART = 1          // Chart timeframe (follows the chart)
  };
enum ENUM_FMM_SCHEME
  {
   FMM_DARK  = 0,            // Dark
   FMM_LIGHT = 1             // Light
  };

input group "Pairs"
input string InpSymbols      = "EURUSD,GBPUSD,AUDUSD,NZDUSD,USDJPY,USDCAD,USDCHF,EURGBP,EURJPY,EURCHF,EURAUD,EURNZD,EURCAD,GBPJPY,GBPCHF,GBPAUD,GBPNZD,GBPCAD,AUDJPY,AUDNZD,AUDCAD,AUDCHF,NZDJPY,NZDCAD,NZDCHF,CADJPY,CADCHF,CHFJPY"; // Pairs, comma-separated (NAME=BROKERSYMBOL forces a name)
input bool   InpExtraPairs   = true;        // Add the SGD pairs, gold, XAGUSD, USDMXN and EURMXN (those the broker has)
input string InpSymbolSuffix = "";          // Broker suffix, e.g. .a (common ones are found anyway)

input group "Momentum (IndexMomentumMatrix's math)"
input int             InpROCPeriod     = 14;          // Return lookback (bars)
// renamed from InpTimeframe / InpConfirmTF in 1.17 so existing charts switch to M15+H1
input ENUM_TIMEFRAMES InpPrimTF        = PERIOD_M15;  // Primary timeframe (also the move state's)
input bool            InpUseMTF        = true;        // Blend a confirmation timeframe
input ENUM_TIMEFRAMES InpConfTF        = PERIOD_H1;   // Confirmation timeframe
input double          InpPrimaryWeight = 0.65;        // Weight on primary TF (0..1)
input int             InpATRPeriod     = 14;          // ATR period for normalization
input int             InpSmoothPeriod  = 3;           // EMA smoothing on momentum (bars)

input group "Move state (IMM rules; thresholds tested on Fusion FX 2022-2026)"
input double InpMinValue     = 0.5;         // Sections, arrow and MOVE only from this |VALUE|
input int    InpADXPeriod    = 14;          // ADX period (trend strength)
input double InpADXTrend     = 23.0;        // ADX >= this = trending
input int    InpADXSlope     = 3;           // Bars to gauge ADX rising
input int    InpExtEMA       = 50;          // EMA period (extension anchor)
input double InpStretchEarly = 3.0;         // <= ATR-stretch = early/room
input double InpStretchMax   = 5.5;         // > ATR-stretch = extended

#include <DashGrid.mqh>            // 1.18: 3x2 single-chart dashboard dock layout

input group "Display"
input ENUM_DASH_SLOT   InpDashSlot = DASH_OFF;        // Dashboard slot (0 = standalone)
input ENUM_BASE_CORNER InpCorner = CORNER_LEFT_UPPER; // Panel corner
input int    InpX            = 10;          // Distance from the left / right edge (px)
input int    InpY            = 22;          // Distance from the top / bottom edge (px)
input int    InpFontSize     = 9;           // Font size
input int    InpRowHeight    = 0;           // Row height in px (0 = from the font)
input ENUM_FMM_SCHEME InpScheme = FMM_DARK; // Colours
input double InpBarFull      = 2.0;         // Bar and colour full at this |VALUE|
input ENUM_TIMEFRAMES InpOpenTF = PERIOD_M5; // Click a pair: chart timeframe
input string InpOpenTemplate = "regular currency pair ltf fx (clean)"; // Click a pair: template for new charts ("" = none)
input int    InpRefreshSec   = 5;           // Refresh every N seconds

input group "Debug"
input bool   InpDebugLog     = false;       // Experts log: one line per pair per new primary bar

ENUM_IMM_TF_MODE InpTFMode = IMM_TF_FIXED;  // each version has fixed timeframes (read by IndexMomentumCore.mqh)

#define InpTimeframe InpPrimTF
#define InpConfirmTF InpConfTF
#include <IndexMomentumCore.mqh>   // momentum and move state, shared with IMM and IndexMomentumPanel
#include <IndexSessions.mqh>       // Trim, Upper, SuffixOk, server GMT offset
#include <DailyPivotHit.mqh>       // PIVOT, shared with FxMomentumPanel
#include <FxMomentumMatrix.mqh>    // everything else
//+------------------------------------------------------------------+
