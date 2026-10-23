//+------------------------------------------------------------------+
//|                                             SmaEngulfScanner.mq5 |
//|  One panel for the 28 FX pairs: per pair and timeframe, the SMA  |
//|  trend (its slope), whether price has pulled back to the SMA,    |
//|  and whether an engulfing candle followed in the trend direction |
//|  (BUY in an uptrend, SELL in a downtrend). Alerts when such an   |
//|  engulfing closes.                                               |
//|                                                                  |
//|  Stochastic filter (1.01): StochDivergence's blue Sto Main line  |
//|  (5,3,3) below 20 for a BUY / above 80 for a SELL on the         |
//|  engulfing candle or the 2 before it, recomputed here.           |
//|  Engulfing rule: a port of CandleSetups 3.10 (separate repo,     |
//|  galibuddinahmed-create/CandleSetups), same input names and      |
//|  defaults except EB_SkipIfOutside (off here).                    |
//|  List mode: alerts only for pairs that CurrencyStrengthMatrix's  |
//|  POTENTIAL TRADES and / or FxMomentumMatrix_H1's UPTRENDS /      |
//|  DOWNTRENDS list in that direction, read from the terminal       |
//|  global variables they publish (CSM_L_*, FMMH1_L_*).             |
//|  Design notes: docs/SmaEngulfScanner.md.                         |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.01"
#property description "The 28 FX pairs on the timeframes you pick: SMA 20 trend, pullbacks to the SMA, and engulfing candles"
#property description "after a pullback in the trend direction (CandleSetups' engulfing rule), with StochDivergence's blue"
#property description "line below 20 (BUY) / above 80 (SELL). Alerts on a new one, optionally"
#property description "only for pairs CurrencyStrengthMatrix or FxMomentumMatrix_H1 list. Click a cell to open that chart."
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
input string InpSymbolSuffix = "";            // Broker suffix, e.g. .a (common ones are found anyway)
input ENUM_PAIR_SOURCE InpPairSource = SRC_EITHER; // Alert only for pairs listed by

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

input group "SMA setup"
input int   InpMAPeriod       = 20;        // SMA period (on close)
input int   InpSlopeBars      = 5;         // Trend: SMA higher / lower than N candles ago
input int   InpTouchBars      = 3;         // Touch: the engulfing candle or the N-1 before it reached the SMA
input bool  InpCloseTrendSide = true;      // Engulfing must close on the trend side of the SMA
input int   InpShowBars       = 5;         // Keep BUY / SELL in the grid for N candles (1-10)

input group "Stochastic filter (StochDivergence's blue Sto Main line)"
input bool   InpStochFilter  = true;       // BUY only after the line was below the low level, SELL above the high level
input int    InpStochK       = 5;          // %K period (StochDivergence's KPeriod)
input int    InpStochSlowing = 3;          // Slowing (StochDivergence's Slowing)
input double InpStochHigh    = 80.0;       // SELL: the line above this
input double InpStochLow     = 20.0;       // BUY: the line below this
input int    InpStochBars    = 3;          // ... on the engulfing candle or the N-1 before it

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

input group "Outside bars (used only with EB_SkipIfOutside)"
input EOutsideRule OutsideRule   = OB_RULE_TUNED;
input double OB_CloseWithinXpct  = 40.0;
input double OB_MinBodyPct       = 0.0;
input double OB_MaxBodyPct       = 100.0;

input group "Scanning & alerts"
input int   InpRescanSeconds   = 5;        // Rescan every N seconds
input bool  InpAlerts          = true;     // Popup alert on a new BUY / SELL
input bool  InpPush            = false;    // Push notification on a new BUY / SELL
input bool  InpPrintToLog      = true;     // Print the signals to the Experts log when they change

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
input color InpTouchColor   = C'245,166,35'; // touch (at the SMA, no engulfing yet)
input color InpUpColor      = C'70,140,95';  // Uptrend arrow
input color InpDownColor    = C'170,85,85';  // Downtrend arrow
input color InpDimColor     = C'105,105,120'; // No trend, not on the lists, loading
input color InpTrackColor   = C'40,42,55'; // Scrollbar track
input color InpThumbColor   = C'110,110,140'; // Scrollbar thumb
input string InpTemplate    = "regular currency pair ltf fx (clean)"; // Template for charts opened from the panel ("" = none)

#include <IndexSessions.mqh>       // Trim, Upper, SuffixOk (broker names, as FxMomentumMatrix)

//--- constants
#define PREFIX        "SES_"
#define GV_PREFIX     "SES_A_"
#define GV_SCROLL     "SES_S_"
#define GV_CSM        "CSM_L_"     // published by CurrencyStrengthMatrix 2.92+
#define GV_FMM        "FMMH1_L_"   // published by FxMomentumMatrix_H1 1.07+
#define LIST_STALE    30           // s: a list whose heartbeat is older is not used
#define PAUSE_GRACE   60           // s after loading before "alerts paused" may pop up
#define FONT_NAME     "Consolas"
#define MAX_PAIRS     40
#define MAX_RETRIES   12
#define MAX_SHOW      10

//--- cell states
#define CELL_LOADING  0            // history not loaded yet
#define CELL_NA       1            // pair not found at this broker
#define CELL_TREND    2            // only the trend arrow
#define CELL_TOUCH    3            // trend on, price at the SMA, no engulfing yet
#define CELL_SIGNAL   4            // engulfing after a touch, in the trend

//--- grid columns, in characters from the panel's text edge
#define COL_CSM       8
#define COL_FMM       10
#define COL_TF0       13
#define TF_PITCH      8
#define CELL_CHARS    7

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
   int               trend;     // SMA slope on the last closed candle: +1 up, -1 down, 0 flat
   double            sma;       // SMA on the last closed candle
   double            sto;       // stochastic main line on the last closed candle
   int               sigDir;    // CELL_SIGNAL: +1 BUY, -1 SELL
   int               sigAge;    // candles closed since the signal candle
   datetime          sigTime;   // signal candle's open time
   bool              sigOutside;// the engulfing candle is also an outside bar
   double            sigSto;    // the stochastic's low (BUY) / high (SELL) in the signal's window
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
datetime        g_initTime     = 0;
bool            g_firstScan    = true;
bool            g_csmLive      = false;
bool            g_fmmLive      = false;
bool            g_pauseShown   = false;
string          g_lastLog      = "";
string          g_newMsgs[];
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
      Print("SmaEngulfScanner: turn on at least one timeframe.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpMAPeriod < 2 || InpSlopeBars < 1 || InpTouchBars < 1 || InpShowBars < 1 || InpShowBars > MAX_SHOW)
     {
      PrintFormat("SmaEngulfScanner: SMA period >= 2, slope and touch candles >= 1, and BUY / SELL kept for 1 to %d candles.",
                  MAX_SHOW);
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(InpStochK < 1 || InpStochSlowing < 1 || InpStochBars < 1
      || InpStochLow < 0.0 || InpStochHigh > 100.0 || InpStochLow >= InpStochHigh)
     {
      Print("SmaEngulfScanner: stochastic %K, slowing and candles >= 1, and 0 <= low level < high level <= 100.");
      return(INIT_PARAMETERS_INCORRECT);
     }

   // templates save chart objects: drop a stale panel copy
   ObjectsDeleteAll(0, PREFIX);
   IndicatorSetString(INDICATOR_SHORTNAME, "SmaEngulfScanner");

   LoadBrokerSymbols();
   ParseSymbols();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);

   ArrayResize(g_cells, g_nRows * g_nTf);
   for(int p = 0; p < g_nRows; p++)
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         g_cells[k].state      = g_rows[p].ok ? CELL_LOADING : CELL_NA;
         g_cells[k].trend      = 0;
         g_cells[k].sma        = 0.0;
         g_cells[k].sto        = 0.0;
         g_cells[k].sigDir     = 0;
         g_cells[k].sigAge     = 0;
         g_cells[k].sigTime    = 0;
         g_cells[k].sigOutside = false;
         g_cells[k].sigSto     = 0.0;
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

   g_initTime = TimeLocal();
   ReadLists();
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

   // retry quickly while history for some pairs is still downloading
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
   OpenChart(g_rows[p].sym, g_tfs[t]);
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

   long chart = ChartOpen(sym, tf);
   if(chart == 0)
     {
      PrintFormat("SmaEngulfScanner: could not open %s %s chart (error %d)", sym, TfName(tf), GetLastError());
      return;
     }

   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = TemplatePath();
   if(tpl != "" && !ChartApplyTemplate(chart, tpl))
      PrintFormat("SmaEngulfScanner: could not apply template %s to %s %s (error %d)", tpl, sym, TfName(tf), GetLastError());
  }

//+------------------------------------------------------------------+
// template for charts opened from the panel, relative to the terminal's
// MQL5 folder (where MT5 keeps Profiles\Templates); "" when none is set
string TemplatePath()
  {
   string name = Trim(InpTemplate);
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
//| InpSymbols -> rows.                                               |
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
      PrintFormat("SmaEngulfScanner: %d pairs listed, only the first %d are used", n, MAX_PAIRS);
      n = MAX_PAIRS;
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
         PrintFormat("SmaEngulfScanner: %s not found at this broker (tried %s)", g_rows[i].name, g_rows[i].tried);
     }
  }

//+------------------------------------------------------------------+
//| Lists published by CurrencyStrengthMatrix and FxMomentumMatrix_H1 |
//| as terminal global variables: <prefix><PAIR> = +1 / -1 / 0 and    |
//| the heartbeat <prefix>TIME = local time of the last update.       |
//+------------------------------------------------------------------+
void ReadLists()
  {
   g_csmLive = ListLive(GV_CSM);
   g_fmmLive = ListLive(GV_FMM);
   for(int p = 0; p < g_nRows; p++)
     {
      g_rows[p].csm = g_csmLive ? ListValue(GV_CSM, g_rows[p].name) : 0;
      g_rows[p].fmm = g_fmmLive ? ListValue(GV_FMM, g_rows[p].name) : 0;
     }
  }

//+------------------------------------------------------------------+
bool ListLive(const string prefix)
  {
   string gv = prefix + "TIME";
   if(!GlobalVariableCheck(gv))
      return(false);
   long age = (long)(TimeLocal() - (datetime)GlobalVariableGet(gv));
   return(age <= LIST_STALE);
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
   return(InpPairSource == SRC_CSM || InpPairSource == SRC_EITHER || InpPairSource == SRC_BOTH);
  }

//+------------------------------------------------------------------+
bool UsesFmm()
  {
   return(InpPairSource == SRC_FMM || InpPairSource == SRC_EITHER || InpPairSource == SRC_BOTH);
  }

//+------------------------------------------------------------------+
// a BUY (dir +1) / SELL (dir -1) on this pair may alert
bool Allowed(const int p, const int dir)
  {
   bool c = g_csmLive && g_rows[p].csm == dir;
   bool f = g_fmmLive && g_rows[p].fmm == dir;
   switch(InpPairSource)
     {
      case SRC_CSM:    return(c);
      case SRC_FMM:    return(f);
      case SRC_EITHER: return(c || f);
      case SRC_BOTH:   return(c && f);
      default:         return(true);
     }
  }

//+------------------------------------------------------------------+
// every list the mode needs is live (Either: at least one)
bool ListsUsable()
  {
   switch(InpPairSource)
     {
      case SRC_CSM:    return(g_csmLive);
      case SRC_FMM:    return(g_fmmLive);
      case SRC_EITHER: return(g_csmLive || g_fmmLive);
      case SRC_BOTH:   return(g_csmLive && g_fmmLive);
      default:         return(true);
     }
  }

//+------------------------------------------------------------------+
string ModeText()
  {
   switch(InpPairSource)
     {
      case SRC_CSM:    return("CSM list");
      case SRC_FMM:    return("FMM list");
      case SRC_EITHER: return("CSM or FMM list");
      case SRC_BOTH:   return("CSM and FMM lists");
      default:         return("all pairs");
     }
  }

//+------------------------------------------------------------------+
// the lists the mode needs that aren't live, e.g. "FxMomentumMatrix_H1"
string MissingText()
  {
   string s = "";
   if(UsesCsm() && !g_csmLive)
      s = "CurrencyStrengthMatrix";
   if(UsesFmm() && !g_fmmLive)
      s += (s == "" ? "" : " and ") + "FxMomentumMatrix_H1";
   return(s);
  }

//+------------------------------------------------------------------+
// one popup when list mode has no usable list left, one when it's back
void CheckPause()
  {
   if(InpPairSource == SRC_ALL || !InpAlerts)
      return;
   bool usable = ListsUsable();
   if(!usable && !g_pauseShown && TimeLocal() - g_initTime >= PAUSE_GRACE)
     {
      g_pauseShown = true;
      Alert("SMA engulf: alerts paused, no list from ", MissingText(),
            " (not running, still loading, or its list is turned off)");
     }
   else if(usable && g_pauseShown)
     {
      g_pauseShown = false;
      Alert("SMA engulf: alerts resumed (", ModeText(), ")");
     }
  }

//+------------------------------------------------------------------+
//| Scanning                                                         |
//+------------------------------------------------------------------+
void Scan()
  {
   ArrayResize(g_newMsgs, 0);
   g_pending = 0;
   ReadLists();

   int      need = BarsNeeded();
   MqlRates r[];
   ArraySetAsSeries(r, false);

   for(int p = 0; p < g_nRows; p++)
     {
      if(!g_rows[p].ok)
         continue;
      for(int t = 0; t < g_nTf; t++)
        {
         // shift 0 (forming) back to the oldest bar the SMA needs; r[need-1] is the forming candle
         if(CopyRates(g_rows[p].sym, g_tfs[t], 0, need, r) != need)
           {
            g_pending++;     // history not ready yet, retried on the next timer
            continue;
           }

         int k = p * g_nTf + t;
         EvalCell(g_rows[p], r, need, g_cells[k]);
         if(g_cells[k].state == CELL_SIGNAL && g_cells[k].sigAge == 0 && Allowed(p, g_cells[k].sigDir))
            CheckNew(p, t);
        }
     }

   g_lastScan = TimeLocal();
   // stay in silent start-up mode until late-loading history has arrived
   if(g_pending == 0 || g_retries >= MAX_RETRIES)
      g_firstScan = false;

   CheckPause();
   SendAlerts();
   if(InpPrintToLog)
      PrintSignals();
  }

//+------------------------------------------------------------------+
//| Bars per pair / timeframe: the oldest signal candle checked       |
//| (shift InpShowBars) needs the SMA InpSlopeBars and InpTouchBars-1 |
//| candles further back, and each SMA needs InpMAPeriod closes; the  |
//| stochastic InpStochBars-1 candles back, InpStochK + InpStochSlowing|
//| - 1 bars each.                                                    |
//+------------------------------------------------------------------+
int BarsNeeded()
  {
   int sma = InpShowBars + MathMax(InpSlopeBars, InpTouchBars - 1) + InpMAPeriod;
   int sto = InpShowBars + InpStochBars + InpStochK + InpStochSlowing - 2;
   return(MathMax(sma, sto));
  }

//+------------------------------------------------------------------+
//| One pair / timeframe. r[] is non-series: r[n-1] is the forming    |
//| candle (shift 0), r[n-2] the last closed one (shift 1).           |
//+------------------------------------------------------------------+
void EvalCell(const PairRow &pr, const MqlRates &r[], const int n, Cell &c)
  {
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

   int last = n - 2;
   c.state      = CELL_TREND;
   c.trend      = TrendAt(sma, last);
   c.sma        = sma[last];
   c.sto        = sto[last];
   c.sigDir     = 0;
   c.sigAge     = 0;
   c.sigTime    = 0;
   c.sigOutside = false;
   c.sigSto     = 0.0;

   // newest signal among the last InpShowBars closed candles
   for(int s = 1; s <= InpShowBars; s++)
     {
      int    i = n - 1 - s;
      bool   outside = false;
      double stoX = 0.0;
      int    dir = SignalAt(r, sma, sto, i, pr.pip, outside, stoX);
      if(dir != 0)
        {
         c.state      = CELL_SIGNAL;
         c.sigDir     = dir;
         c.sigAge     = s - 1;
         c.sigTime    = r[i].time;
         c.sigOutside = outside;
         c.sigSto     = stoX;
         return;
        }
     }

   // touch: everything but the engulfing is in place (SMA touched, the
   // stochastic beyond its level), so an engulfing closing on the forming
   // candle would count
   double stoNow = 0.0;
   if(c.trend != 0 && StochReached(sto, n - 1, c.trend, stoNow))
      for(int s = 0; s < InpTouchBars; s++)
         if(Touched(r, sma, n - 1 - s, c.trend))
           {
            c.state = CELL_TOUCH;
            break;
           }
  }

//+------------------------------------------------------------------+
//| BUY (+1) / SELL (-1) at bar i: the SMA trend, an engulfing in its |
//| direction, (InpCloseTrendSide) a close on the trend side, the     |
//| stochastic below / above its level and a touch of the SMA, each   |
//| on bar i or the candles before it in its window.                  |
//+------------------------------------------------------------------+
int SignalAt(const MqlRates &r[], const double &sma[], const double &sto[], const int i, const double pip,
             bool &outside, double &stoX)
  {
   outside = false;
   stoX    = 0.0;
   int trend = TrendAt(sma, i);
   if(trend == 0)
      return(0);
   if(EngulfAt(r, i, pip, outside) != trend)
      return(0);
   if(InpCloseTrendSide && (trend > 0 ? r[i].close <= sma[i] : r[i].close >= sma[i]))
      return(0);
   if(!StochReached(sto, i, trend, stoX))
      return(0);
   for(int j = i; j > i - InpTouchBars; j--)
      if(Touched(r, sma, j, trend))
         return(trend);
   return(0);
  }

//+------------------------------------------------------------------+
// the stochastic went below InpStochLow (BUY, dir +1) / above InpStochHigh
// (SELL) on bar i or the InpStochBars-1 before it; extreme = its lowest /
// highest value there. Always true with the filter off.
bool StochReached(const double &sto[], const int i, const int dir, double &extreme)
  {
   extreme = sto[i];
   for(int j = i; j > i - InpStochBars; j--)
      extreme = (dir > 0) ? MathMin(extreme, sto[j]) : MathMax(extreme, sto[j]);
   if(!InpStochFilter)
      return(true);
   return(dir > 0 ? extreme < InpStochLow : extreme > InpStochHigh);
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
// price reached the SMA from the trend side: the low (uptrend) or high
// (downtrend) at or through it
bool Touched(const MqlRates &r[], const double &sma[], const int j, const int dir)
  {
   return(dir > 0 ? r[j].low <= sma[j] : r[j].high >= sma[j]);
  }

//+------------------------------------------------------------------+
//| Engulfing (ported from CandleSetups 3.10's Detect)                |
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
//| Bar i against bar i-1: +1 bullish engulfing, -1 bearish, 0 none.  |
//| outside = the bar is also a higher high and lower low (for the    |
//| tooltip and alert text only).                                     |
//+------------------------------------------------------------------+
int EngulfAt(const MqlRates &r[], const int i, const double pip, bool &outside)
  {
   outside = false;
   if(i < 1)
      return(0);
   double rng = r[i].high - r[i].low;
   if(rng <= 0.0)
      return(0);
   double bp   = BodyPct(r[i]);
   double bTop = MathMax(r[i].open, r[i].close),         bBot = MathMin(r[i].open, r[i].close);
   double pTop = MathMax(r[i - 1].open, r[i - 1].close), pBot = MathMin(r[i - 1].open, r[i - 1].close);
   bool   up   = r[i].close > r[i].open,                 dn   = r[i].close < r[i].open;
   bool   pUp  = r[i - 1].close > r[i - 1].open,         pDn  = r[i - 1].close < r[i - 1].open;
   outside = (r[i].high > r[i - 1].high && r[i].low < r[i - 1].low);

   //--- outside bar, only to skip engulfings on outside bars (EB_SkipIfOutside)
   // equal highs/lows count (the original marks these), but not an identical range
   bool oBull = false, oBear = false;
   if(EB_SkipIfOutside && r[i].high >= r[i - 1].high && r[i].low <= r[i - 1].low
      && (r[i].high > r[i - 1].high || r[i].low < r[i - 1].low))
     {
      bool tuned = InBody(bp, OB_MinBodyPct, OB_MaxBodyPct);
      bool tBull = tuned && CloseTop(r[i], OB_CloseWithinXpct);
      bool tBear = tuned && CloseBot(r[i], OB_CloseWithinXpct);
      oBull = (OutsideRule == OB_RULE_SCANNER) ? up : ((OutsideRule == OB_RULE_TUNED) ? tBull : (up || tBull));
      oBear = (OutsideRule == OB_RULE_SCANNER) ? dn : ((OutsideRule == OB_RULE_TUNED) ? tBear : (dn || tBear));
     }

   //--- engulfing bodies
   // scanner "Close" rule: opposite-colour previous candle, close beyond its open
   // (the open may gap inside its body)
   bool closeBull = up && pDn && r[i].close > r[i - 1].open;
   bool closeBear = dn && pUp && r[i].close < r[i - 1].open;

   // scanner "Strict" rule: body engulfs previous body
   bool bodyBull = up && pDn && r[i].open <= r[i - 1].close && r[i].close >= r[i - 1].open
                   && (r[i].open < r[i - 1].close || r[i].close > r[i - 1].open);
   bool bodyBear = dn && pUp && r[i].open >= r[i - 1].close && r[i].close <= r[i - 1].open
                   && (r[i].open > r[i - 1].close || r[i].close < r[i - 1].open);

   // tuned rule (CandleSetups' "Original"): driven by the EB_ settings
   bool   tunedBull = false, tunedBear = false;
   double tol = EB_TolerancePips * pip;
   double bs  = bTop - bBot, ps = pTop - pBot;
   if(InBody(bp, EB_MinBodyPct, EB_MaxBodyPct) && bs > 0.0 && bTop >= pTop - tol && bBot <= pBot + tol
      && bs >= ps * EB_SizeRatioPct / 100.0)
     {
      tunedBull = up && CloseTop(r[i], EB_CloseWithinXpct) && (!EB_MustBreak || r[i].close > r[i - 1].high)
                  && (!EB_PrevOppColor || pDn);
      tunedBear = dn && CloseBot(r[i], EB_CloseWithinXpct) && (!EB_MustBreak || r[i].close < r[i - 1].low)
                  && (!EB_PrevOppColor || pUp);
     }

   bool eBull = false, eBear = false;
   switch(EngulfRule)
     {
      case EB_RULE_CLOSE: eBull = closeBull; eBear = closeBear; break;
      case EB_RULE_BODY:  eBull = bodyBull;  eBear = bodyBear;  break;
      case EB_RULE_TUNED: eBull = tunedBull; eBear = tunedBear; break;
      default:            eBull = closeBull || tunedBull; eBear = closeBear || tunedBear; break;
     }
   // CandleSetups never doubles an outside bar up with an engulf arrow
   if(EB_SkipIfOutside)
     {
      eBull = eBull && !oBull;
      eBear = eBear && !oBear;
     }
   if(eBull)
      return(1);
   if(eBear)
      return(-1);
   return(0);
  }

//+------------------------------------------------------------------+
//| Alerts: a terminal global variable per symbol/TF remembers the    |
//| last candle alerted, so reloading or switching charts never       |
//| repeats an alert.                                                 |
//+------------------------------------------------------------------+
void CheckNew(const int p, const int t)
  {
   if(!InpAlerts && !InpPush)
      return;
   int             k  = p * g_nTf + t;
   ENUM_TIMEFRAMES tf = g_tfs[t];
   datetime        bt = g_cells[k].sigTime;
   if(!IsFresh(bt, tf))
      return;

   string gv     = GV_PREFIX + g_rows[p].sym + "_" + IntegerToString((int)tf);
   bool   exists = GlobalVariableCheck(gv);
   if(exists && (datetime)GlobalVariableGet(gv) >= bt)
      return;

   GlobalVariableSet(gv, (double)bt);

   // very first run on this terminal: remember silently, don't flood alerts
   if(g_firstScan && !exists)
      return;

   int dir = g_cells[k].sigDir;
   int n   = ArraySize(g_newMsgs);
   ArrayResize(g_newMsgs, n + 1);
   g_newMsgs[n] = StringFormat("%s %s %s | engulfing%s after SMA%d touch, SMA %s%s%s",
                               TfName(tf), g_rows[p].name, dir > 0 ? "BUY" : "SELL",
                               g_cells[k].sigOutside ? " + outside bar" : "",
                               InpMAPeriod, dir > 0 ? "rising" : "falling", StochText(g_cells[k]), ListsAgree(p, dir));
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
   if(InpPairSource == SRC_ALL)
      return("");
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
         Alert("SMA engulf: ", g_newMsgs[i]);

   if(InpPush)
     {
      // one combined push (MT5 limits push rate; max 255 chars)
      string msg = "SMA engulf: ";
      for(int i = 0; i < n; i++)
         msg += (i > 0 ? ", " : "") + g_newMsgs[i];
      if(StringLen(msg) > 255)
         msg = StringSubstr(msg, 0, 252) + "...";
      SendNotification(msg);
     }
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
         string line = StringFormat("%-4s %-8s %-4s %s%s%s%s", TfName(g_tfs[t]), g_rows[p].name, dir > 0 ? "BUY" : "SELL",
                                    CandleTime(g_cells[k].sigTime), StochText(g_cells[k]),
                                    g_cells[k].sigOutside ? "  + outside bar" : "",
                                    Allowed(p, dir) ? "" : "  (not on the lists)");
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
         if(g_cells[k].state == CELL_SIGNAL && Allowed(p, g_cells[k].sigDir))
           {
            if(g_cells[k].sigDir > 0)
               buys++;
            else
               sells++;
           }
        }

   string sto   = InpStochFilter ? StringFormat(" + STO %.0f/%.0f", InpStochLow, InpStochHigh) : "";
   string title = StringFormat("SMA%d ENGULF%s  |  %d pairs x %d TF  |  %d buy  %d sell",
                               InpMAPeriod, sto, g_nRows, g_nTf, buys, sells);
   string lists = ListsLine();
   string info;
   if(g_lastScan == 0)
      info = "Scanning...";
   else
      info = "Scan " + TimeToString(g_lastScan, TIME_MINUTES | TIME_SECONDS)
             + (g_pending > 0 ? StringFormat("  |  loading: %d", g_pending) : "")
             + "  |  click a cell to open";
   string legend = StringFormat("BUY/SELL n: n candles ago  |  touch: at the SMA%d  |  C F: lists", InpMAPeriod);
   string foot   = scroll ? StringFormat("Rows %d-%d of %d  |  mouse wheel or arrows to scroll", first + 1, first + visible, total) : "";
   bool   listsWarn = (UsesCsm() && !g_csmLive) || (UsesFmm() && !g_fmmLive);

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
   CreateLabel(PREFIX + "hdr", x, y, title, InpHeaderColor, InpStochFilter
               ? StringFormat("STO: StochDivergence's blue Sto Main line (%d,%d) below %.0f for a BUY / above %.0f for a SELL "
                              "on the engulfing candle or the %d before it.", InpStochK, InpStochSlowing,
                              InpStochLow, InpStochHigh, InpStochBars - 1)
               : "");
   y += g_lineH;
   CreateLabel(PREFIX + "lists", x, y, lists, listsWarn ? InpTouchColor : InpInfoColor, ListsTip());
   y += g_lineH;
   CreateLabel(PREFIX + "info", x, y, info, InpInfoColor, "");
   y += g_lineH;

   // column headers
   CreateLabel(PREFIX + "h_pair", x, y, "PAIR", InpInfoColor, "Click a timeframe cell to open that chart");
   CreateLabel(PREFIX + "h_c", x + CX(COL_CSM), y, "C", InpInfoColor, "CurrencyStrengthMatrix's POTENTIAL TRADES");
   CreateLabel(PREFIX + "h_f", x + CX(COL_FMM), y, "F", InpInfoColor, "FxMomentumMatrix_H1's UPTRENDS / DOWNTRENDS");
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
      CreateLabel(slot + "c", x + CX(COL_CSM), y, ListMark(g_csmLive, g_rows[p].csm),
                  ListColor(g_csmLive, g_rows[p].csm), ListTip("CurrencyStrengthMatrix's POTENTIAL TRADES", g_csmLive, g_rows[p].csm, "buy", "sell"));
      CreateLabel(slot + "f", x + CX(COL_FMM), y, ListMark(g_fmmLive, g_rows[p].fmm),
                  ListColor(g_fmmLive, g_rows[p].fmm), ListTip("FxMomentumMatrix_H1", g_fmmLive, g_rows[p].fmm, "UPTRENDS", "DOWNTRENDS"));
      for(int t = 0; t < g_nTf; t++)
        {
         int k = p * g_nTf + t;
         CreateLabel(slot + "t" + IntegerToString(t), x + CX(COL_TF0 + t * TF_PITCH), y,
                     StringFormat("%-7s", CellText(g_cells[k])), CellColor(p, g_cells[k]), CellTip(p, t));
        }
      y += g_lineH;
     }

   string legendTip = "BUY / SELL: engulfing in the SMA's direction after price touched the SMA";
   if(InpStochFilter)
      legendTip += " and the stochastic's blue line went below / above its level";
   legendTip += " (n = candles closed since). "
                "touch: everything but the engulfing is in place, an engulfing on this candle would count. "
                "\x25B2 / \x25BC / \x2500: SMA rising / falling / flat. Grey: not on the lists (no alert).";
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
// "Alerts: CSM or FMM list  |  CSM live  |  FMM not running"
string ListsLine()
  {
   if(InpPairSource == SRC_ALL)
      return("Alerts: all pairs (CSM / FMM lists ignored)");
   string s = "Alerts: " + ModeText()
              + "  |  CSM " + (g_csmLive ? "live" : "off")
              + "  |  FMM " + (g_fmmLive ? "live" : "off");
   if(!ListsUsable())
      s += "  |  PAUSED";
   return(s);
  }

//+------------------------------------------------------------------+
string ListsTip()
  {
   if(InpPairSource == SRC_ALL)
      return("Every pair alerts. Set \"Alert only for pairs listed by\" to use CurrencyStrengthMatrix's or FxMomentumMatrix_H1's list.");
   return("A BUY alerts only when the " + ModeText() + " has the pair as a buy / uptrend, a SELL as a sell / downtrend. "
          "off = the indicator isn't running on this terminal, is still loading, or its list is turned off. "
          "PAUSED = no list to go by, so no alerts.");
  }

//+------------------------------------------------------------------+
string ListMark(const bool live, const int v)
  {
   if(!live)
      return("?");
   if(v > 0)
      return("\x25B2");
   if(v < 0)
      return("\x25BC");
   return("\x00B7");
  }

//+------------------------------------------------------------------+
color ListColor(const bool live, const int v)
  {
   if(!live)
      return(InpTouchColor);
   if(v > 0)
      return(InpBuyOldColor);
   if(v < 0)
      return(InpSellOldColor);
   return(InpDimColor);
  }

//+------------------------------------------------------------------+
string ListTip(const string source, const bool live, const int v, const string up, const string down)
  {
   if(!live)
      return(source + ": not available (not running, still loading, or turned off)");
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
          + ". Click a timeframe cell to open that chart.");
  }

//+------------------------------------------------------------------+
string CellText(const Cell &c)
  {
   switch(c.state)
     {
      case CELL_LOADING: return("\x00B7\x00B7");
      case CELL_NA:      return("n/a");
      case CELL_SIGNAL:  return((c.sigDir > 0 ? "BUY" : "SELL") + (c.sigAge > 0 ? " " + IntegerToString(c.sigAge) : ""));
      case CELL_TOUCH:   return(c.trend > 0 ? "\x25B2 touch" : "\x25BC touch");
     }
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
         return(InpDimColor);
      case CELL_SIGNAL:
         if(!Allowed(p, c.sigDir))
            return(InpDimColor);
         if(c.sigDir > 0)
            return(c.sigAge == 0 ? InpBuyColor : InpBuyOldColor);
         return(c.sigAge == 0 ? InpSellColor : InpSellOldColor);
      case CELL_TOUCH:
         return(Allowed(p, c.trend) ? InpTouchColor : InpDimColor);
     }
   if(c.trend == 0 || !Allowed(p, c.trend))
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
   if(g_cells[k].state == CELL_LOADING)
      return(pre + "history loading");

   string slope = (g_cells[k].trend > 0) ? "rising" : (g_cells[k].trend < 0 ? "falling" : "flat");
   string now   = sma + slope + " (" + DoubleToString(g_cells[k].sma, g_rows[p].digits) + ")"
                  + StringFormat(", stoch %.0f", g_cells[k].sto);
   string click = ". Click to open.";
   if(g_cells[k].state == CELL_SIGNAL)
     {
      int    dir = g_cells[k].sigDir;
      int    age = g_cells[k].sigAge;
      string s   = pre + (dir > 0 ? "bullish" : "bearish") + " engulfing" + (g_cells[k].sigOutside ? " + outside bar" : "")
                   + " on " + CandleTime(g_cells[k].sigTime) + " after a " + sma + "touch";
      if(InpStochFilter)
         s += StringFormat(", stoch %s %.0f (%.0f)", dir > 0 ? "down to" : "up to", g_cells[k].sigSto,
                           dir > 0 ? InpStochLow : InpStochHigh);
      s += ", " + (age == 0 ? "the last closed candle" : IntegerToString(age) + " candle" + (age == 1 ? "" : "s") + " ago")
           + ". Now " + now + ".";
      if(InpPairSource != SRC_ALL)
         s += Allowed(p, dir) ? " On the " + ModeText() + "." : " Not on the " + ModeText() + ": no alert.";
      return(s + click);
     }
   if(g_cells[k].state == CELL_TOUCH)
      return(pre + now + ", price reached the SMA"
             + (InpStochFilter ? StringFormat(" and the stoch went %s %.0f", g_cells[k].trend > 0 ? "below" : "above",
                                              g_cells[k].trend > 0 ? InpStochLow : InpStochHigh) : "")
             + ": a " + (g_cells[k].trend > 0 ? "bullish" : "bearish")
             + " engulfing closing on this candle would signal" + click);
   return(pre + now + click);
  }

//+------------------------------------------------------------------+
// candle open time in server time, e.g. "Fri 23:40"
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
