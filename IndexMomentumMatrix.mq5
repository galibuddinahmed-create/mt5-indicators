//+------------------------------------------------------------------+
//|                                        IndexMomentumMatrix.mq5   |
//|   CurrencyStrengthMatrix for equity indices: which indices are   |
//|   moving, which way, and whether each move is fresh, running,    |
//|   pulling back or stretched. Insight only: no prediction, and it |
//|   never places trades.                                           |
//|                                                                  |
//|   One row per index, strongest up at the top, strongest down at  |
//|   the bottom:                                                    |
//|     VALUE momentum: 14-bar log return / (ATR(14) / price x       |
//|           sqrt(14)), EMA(3) across bars, 0.65 M15 + 0.35 H1 by   |
//|           default (CSM uses H1 + H4; 2.00-2.01 did too): 14 bars |
//|           = 3.5 h on M15 and 14 h on H1, an intraday view.       |
//|           Ported from Include/CurrencyStrengthCore.mqh           |
//|           (PairReturnSeries, StrengthOnTF) without the z-score:  |
//|           an index isn't priced against the other indices, so    |
//|           + is up and - is down.                                 |
//|     MOVE  EARLY / RUN / PULL / EXT / RANGE: CSM's PairMoveState  |
//|           on the primary timeframe, in the value's direction,    |
//|           plus IMM-only rules: no state or arrow below |VALUE|   |
//|           0.5 (CSM only labels pairs with a strength gap >= 1.0),|
//|           EARLY / RUN need ADX's +DI / -DI to point the same way |
//|           (else PULL), and EARLY up to 3 / EXT above 6 ATR from  |
//|           EMA50 (CSM: 1.5 / 3). IMM's value is absolute, so a    |
//|           row that passes the gate is already ~2-4 ATR from the  |
//|           EMA: CSM's 3 ATR made almost every label EXT. Tested   |
//|           on Fusion's real M15 data, see the docs.               |
//|     ADX   ADX(14). STR = distance from EMA50 in ATRs.            |
//|     CASH  dot while the cash session is open (exchange hours     |
//|           with DST). Information only: everything else runs      |
//|           around the clock.                                      |
//|   If CSM's momentum or move-state math changes, port it here.    |
//|   All work runs on a timer, so the values don't depend on the    |
//|   chart it is attached to (Fixed mode). Object prefix IMM_.      |
//|   Design notes: docs/IndexMomentumMatrix.md.                     |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "2.03"
#property description "CurrencyStrengthMatrix for equity indices: momentum value and move state (EARLY / RUN / PULL / EXT / RANGE) per index, around the clock. Insight only."
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_type1   DRAW_NONE
#property indicator_label1  "IMM momentum"

#define PREFIX        "IMM_"
#define MAX_ROWS      20
#define QUOTE_STALE   900       // s without a quote inside the window = not trading (holiday)
#define LOAD_TIMEOUT  60        // s; after this, show the rows that did load (CSM's CS_LOAD_TIMEOUT)
#define EMA_WARMUP    4         // EMA warm-up length, in multiples of the smoothing period (CSM's CS_EMA_WARMUP)
#define STRETCH_PULL  (-0.3)    // PULL below this stretch, as in CSM

//--- move states
#define MV_WAIT   0
#define MV_RANGE  1
#define MV_EXT    2
#define MV_PULL   3
#define MV_EARLY  4
#define MV_RUN    5
#define MV_FLAT   6             // |VALUE| below InpMinValue: no direction, no state

//--- session time zones
#define Z_SRV  0
#define Z_NY   1
#define Z_LON  2
#define Z_EU   3
#define Z_TKY  4
#define Z_HKG  5
#define Z_SYD  6
#define ZONE_COUNT 7
string g_zoneName[ZONE_COUNT] = {"SRV", "NY", "LON", "EU", "TKY", "HKG", "SYD"};

enum ENUM_IMM_TF_MODE
  {
   IMM_TF_FIXED = 0,         // Fixed: Primary (+ Confirmation) timeframe settings
   IMM_TF_CHART = 1          // Chart timeframe (follows the chart)
  };
enum ENUM_IMM_SORT
  {
   IMM_SORT_VALUE = 0,       // Strongest up first, strongest down last
   IMM_SORT_FIXED = 1        // Order of the symbol list
  };
enum ENUM_IMM_SCHEME
  {
   IMM_DARK  = 0,            // Dark
   IMM_LIGHT = 1             // Light
  };

input group "Indices"
input string InpSymbols      = "US500,NAS100,US30,US2000,GER40,UK100,EU50,FRA40,E35,JP225,HK50,AUS200"; // Indices, comma-separated (NAME=BROKERSYMBOL forces a name)
input string InpSymbolSuffix = "";          // Broker suffix, e.g. .cash (common ones are found anyway)

input group "Momentum (same math as CurrencyStrengthMatrix)"
input ENUM_IMM_TF_MODE InpTFMode     = IMM_TF_FIXED; // Momentum timeframe
input int             InpROCPeriod     = 14;          // Return lookback (bars)
input ENUM_TIMEFRAMES InpTimeframe     = PERIOD_M15;  // Primary timeframe (Fixed mode; also the move state's)
input bool            InpUseMTF        = true;        // Blend a confirmation timeframe (Fixed mode)
input ENUM_TIMEFRAMES InpConfirmTF     = PERIOD_H1;   // Confirmation timeframe (Fixed mode)
input double          InpPrimaryWeight = 0.65;        // Weight on primary TF (0..1)
input int             InpATRPeriod     = 14;          // ATR period for normalization
input int             InpSmoothPeriod  = 3;           // EMA smoothing on momentum (bars)

input group "Move state (CurrencyStrengthMatrix rules, IMM thresholds)"
input double InpMinValue     = 0.5;         // MOVE and arrow only from this |VALUE| (CSM: min strength gap)
input int    InpADXPeriod    = 14;          // ADX period (trend strength)
input double InpADXTrend     = 23.0;        // ADX >= this = trending
input int    InpADXSlope     = 3;           // Bars to gauge ADX rising
input int    InpExtEMA       = 50;          // EMA period (extension anchor)
input double InpStretchEarly = 3.0;         // <= ATR-stretch = early/room (CSM: 1.5)
input double InpStretchMax   = 6.0;         // > ATR-stretch = extended (CSM: 3.0)

input group "Cash sessions (CASH dot only)"
// Exchange local time, converted to server time with each zone's DST.
// Zones: NY, LON, EU, TKY, HKG, SYD. "SRV" or no zone = server time as
// typed (no DST handling). Indices without an entry use the built-in
// session (table below), or the whole server day if unknown.
input string InpSessions = "US500=NY 09:30-16:00;NAS100=NY 09:30-16:00;US30=NY 09:30-16:00;US2000=NY 09:30-16:00;GER40=EU 09:00-17:30;UK100=LON 08:00-16:30;EU50=EU 09:00-17:30;FRA40=EU 09:00-17:30;E35=EU 09:00-17:30;JP225=TKY 09:00-15:30;HK50=HKG 09:30-16:00;AUS200=SYD 10:00-16:00"; // Cash sessions: NAME=ZONE HH:MM-HH:MM; ...

input group "Display"
input ENUM_BASE_CORNER InpCorner = CORNER_LEFT_UPPER; // Panel corner
input int    InpX            = 10;          // Distance from the left / right edge (px)
input int    InpY            = 22;          // Distance from the top / bottom edge (px)
input int    InpFontSize     = 9;           // Font size
input int    InpRowHeight    = 0;           // Row height in px (0 = from the font)
input ENUM_IMM_SCHEME InpScheme = IMM_DARK; // Colours
input ENUM_IMM_SORT InpSortMode = IMM_SORT_VALUE; // Row order
input double InpBarFull      = 2.0;         // Bar and colour full at this value (+/-)
input ENUM_TIMEFRAMES InpOpenTF = PERIOD_M5; // Click an index: chart timeframe
input string InpOpenTemplate = "";          // Click an index: template for new charts ("" = none)
input int    InpRefreshSec   = 5;           // Refresh every N seconds

input group "Debug"
input bool   InpDebugLog     = false;       // Experts log: one line per index per new primary bar

//--- built-in indices: canonical name, other broker names, cash session.
//    A name typed in the symbol list can be the canonical name or any alias.
#define KNOWN_COUNT 16
string g_kName[KNOWN_COUNT] =
  {
   "US500", "NAS100", "US30", "US2000", "GER40", "UK100", "EU50", "FRA40",
   "JP225", "AUS200", "HK50", "CHINAH", "CA60", "E35", "NETH25", "SWI20"
  };
string g_kAlias[KNOWN_COUNT] =
  {
   "SPX500,SP500,USA500,SPX",                              // US500
   "US100,USTEC,NDX100,NQ100,NASDAQ100,USTECH,NDX",        // NAS100
   "DJ30,WS30,DJI30,USA30,DOW30,DJI",                      // US30
   "RUSSELL2000,RUS2000,US2K,RTY,USSC2000",                // US2000
   "DE40,DAX40,GER30,DE30,DAX,GERMANY40",                  // GER40
   "FTSE100,GB100,UKX,FTSE",                               // UK100
   "EUSTX50,STOXX50,ESTX50,EUROSTOXX50,STOXX50E,EUR50",    // EU50
   "F40,CAC40,FR40,FRANCE40,CAC",                          // FRA40
   "JPN225,NIKKEI225,JAP225,NIK225,NI225",                 // JP225
   "ASX200,AU200,XJO,AUSTRALIA200",                        // AUS200
   "HK33,HSI,HKG50,HSI50,HONGKONG50",                      // HK50
   "HSCEI,CHINAHSHAR,CHINAHSH",                            // CHINAH
   "CAN60,TSX60,CANADA60",                                 // CA60
   "ESP35,SPA35,IBEX35,ES35",                              // E35
   "NL25,AEX25,AEX,NED25",                                 // NETH25
   "SMI20,CH20,SUI20,SMI,SWISS20"                          // SWI20
  };
string g_kSess[KNOWN_COUNT] =
  {
   "NY 09:30-16:00",  "NY 09:30-16:00",  "NY 09:30-16:00",  "NY 09:30-16:00",
   "EU 09:00-17:30",  "LON 08:00-16:30", "EU 09:00-17:30",  "EU 09:00-17:30",
   "TKY 09:00-15:30", "SYD 10:00-16:00", "HKG 09:30-16:00", "HKG 09:30-16:00",
   "NY 09:30-16:00",  "EU 09:00-17:30",  "EU 09:00-17:30",  "EU 09:00-17:30"
  };

//--- one index
struct IdxRow
  {
   string   name;          // as typed in the symbol list, upper case (shown on the panel)
   string   key;           // canonical name if built in, else the typed name
   int      known;         // index in the built-in table, -1 = not listed
   string   forced;        // broker symbol forced with NAME=SYMBOL
   string   sym;           // broker symbol in use
   string   tried;         // names tried when it wasn't found
   bool     ok;            // found at this broker
   int      zone;          // Z_*
   int      openMin;       // cash session in zone-local minutes after midnight
   int      closeMin;
   bool     hasSess;
   datetime sOpen;         // current or most recent cash session, server time
   datetime sClose;
   bool     isOpen;        // inside the window and quoting
   int      hAtrP;         // ATR on the primary / confirmation timeframe
   int      hAtrC;
   int      hAdx;          // ADX and EMA on the primary timeframe (move state)
   int      hEma;
   bool     primOk;        // momentum computed on the primary / confirmation timeframe
   bool     confOk;
   double   vPrim;
   double   vConf;
   double   value;         // blended momentum (valid when primOk)
   double   rawPrim;       // debug: unsmoothed primary value on the forming bar
   double   c0, cN, atr0;  // debug: its close, the close g_roc bars back, its ATR
   int      move;          // MV_*
   double   adx;
   bool     adxRising;
   double   pdi;           // ADX's +DI / -DI
   double   ndi;
   bool     diPull;        // PULL because the DI lines point against the move
   double   ema;
   double   stretch;       // distance from the EMA in ATRs, in the value's direction
   datetime dbgBar;        // last primary bar written to the debug log
  };

struct ImmTheme
  {
   color bg, text, muted, dim, pos, neg, neutral, warn, accent, early, run, pull, range;
  };

IdxRow   g_rows[];
int      g_n         = 0;
int      g_order[];
double   g_buf[];
double   g_chartVal  = EMPTY_VALUE;
datetime g_now       = 0;
int      g_srvOff    = 0;       // server minus GMT, seconds
bool     g_srvNyRule = false;   // server follows GMT+2 / GMT+3 with U.S. DST
bool     g_loading   = true;
int      g_found     = 0;       // indices found at this broker
int      g_ready     = 0;       // ... with momentum on every timeframe in use
int      g_tick      = 0;
datetime g_initTime  = 0;
ENUM_TIMEFRAMES g_tfPrim = PERIOD_M15;
ENUM_TIMEFRAMES g_tfConf = PERIOD_H1;
bool     g_useMTF    = true;
bool     g_chartTF   = false;
int      g_roc       = 14;
int      g_atrN      = 14;
int      g_smooth    = 3;
int      g_adxSlope  = 3;
double   g_w         = 0.65;
ImmTheme g_th;
string   g_bkName[];            // broker symbols, for the name scan at start-up
string   g_bkUpper[];
string   g_tipValue, g_tipMove, g_tipAdx, g_tipStr, g_tipCash;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, PREFIX);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   SetIndexBuffer(0, g_buf, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_NONE);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   IndicatorSetString(INDICATOR_SHORTNAME, "IndexMomentumMatrix");

   // timeframes, as CurrencyStrengthCore's CS_Init: the inputs (Fixed)
   // or the chart's own timeframe with no blend (Chart)
   g_chartTF  = (InpTFMode == IMM_TF_CHART);
   g_tfPrim   = g_chartTF ? (ENUM_TIMEFRAMES)_Period : TfOrChart(InpTimeframe);
   g_tfConf   = TfOrChart(InpConfirmTF);
   g_useMTF   = g_chartTF ? false : InpUseMTF;
   g_roc      = (InpROCPeriod < 2) ? 2 : InpROCPeriod;
   g_atrN     = (InpATRPeriod < 1) ? 1 : InpATRPeriod;
   g_smooth   = (InpSmoothPeriod < 1) ? 1 : InpSmoothPeriod;
   g_adxSlope = (InpADXSlope < 1) ? 1 : InpADXSlope;
   g_w        = (InpPrimaryWeight < 0.0) ? 0.0 : (InpPrimaryWeight > 1.0) ? 1.0 : InpPrimaryWeight;
   g_initTime = TimeLocal();
   g_loading  = true;
   SetTheme();
   BuildTips();

   g_now = TimeTradeServer();
   UpdateServerOffset();
   LoadBrokerSymbols();
   ParseSymbols();
   ParseSessions();
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);
   CreateHandles();
   LogSetup();

   EventSetTimer(1);
   Recalc();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   for(int i = 0; i < g_n; i++)
     {
      if(g_rows[i].hAtrP != INVALID_HANDLE) IndicatorRelease(g_rows[i].hAtrP);
      if(g_rows[i].hAtrC != INVALID_HANDLE) IndicatorRelease(g_rows[i].hAtrC);
      if(g_rows[i].hAdx  != INVALID_HANDLE) IndicatorRelease(g_rows[i].hAdx);
      if(g_rows[i].hEma  != INVALID_HANDLE) IndicatorRelease(g_rows[i].hEma);
     }
   ObjectsDeleteAll(0, PREFIX);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
//| Buffer 0 = momentum value of the chart's own index (for a future  |
//| bridge EA via iCustom). History before the indicator loaded is    |
//| empty; later bars keep the value they had while current.          |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[],
                const double &high[], const double &low[],
                const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
  {
   if(rates_total <= 0)
      return(0);
   int from = (prev_calculated > 0) ? prev_calculated - 1 : 0;
   for(int k = from; k < rates_total; k++)
      g_buf[k] = (prev_calculated == 0 && k < rates_total - 1) ? EMPTY_VALUE : g_chartVal;
   return(rates_total);
  }
//+------------------------------------------------------------------+
void OnTimer()
  {
   // every second while data loads, then every InpRefreshSec seconds
   if(++g_tick >= MathMax(1, InpRefreshSec) || g_loading)
      Recalc();
  }
//+------------------------------------------------------------------+
//| Row objects are named IMM_r<display row>_<cell>.                  |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == PREFIX + "bg")
     {
      DrawPanel();
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(InpCorner != CORNER_LEFT_UPPER)
         DrawPanel();             // keep it pinned to its corner
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   string head = PREFIX + "r";
   if(StringFind(sparam, head) != 0)
      return;
   int us = StringFind(sparam, "_", StringLen(head));
   if(us <= StringLen(head))
      return;
   int k = (int)StringToInteger(StringSubstr(sparam, StringLen(head), us - StringLen(head)));
   if(k < 0 || k >= ArraySize(g_order) || k >= g_n)
      return;
   int i = g_order[k];
   if(g_rows[i].ok)
      OpenChart(g_rows[i].sym);
  }
//+------------------------------------------------------------------+
//| Nothing is shown until every index found has momentum on every    |
//| timeframe in use, or LOAD_TIMEOUT has passed (as CSM), so a half- |
//| loaded first pass never shows.                                    |
//+------------------------------------------------------------------+
void Recalc()
  {
   g_tick = 0;
   g_now  = TimeTradeServer();
   UpdateServerOffset();

   g_found = 0;
   g_ready = 0;
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
         continue;
      g_found++;
      UpdateSession(g_rows[i]);
      CalcMomentum(g_rows[i]);
      CalcMove(g_rows[i]);
      if(g_rows[i].primOk && (!g_useMTF || g_rows[i].confOk))
         g_ready++;
     }
   bool complete = (g_ready >= g_found);
   bool timedOut = (TimeLocal() - g_initTime >= LOAD_TIMEOUT);
   g_loading = (g_found > 0 && (g_ready == 0 || (!complete && !timedOut)));

   if(InpDebugLog && !g_loading)
      for(int i = 0; i < g_n; i++)
        {
         if(!g_rows[i].ok || !g_rows[i].primOk)
            continue;
         datetime t = iTime(g_rows[i].sym, g_tfPrim, 0);
         if(t > 0 && t != g_rows[i].dbgBar)
           {
            g_rows[i].dbgBar = t;
            DebugLine(g_rows[i]);
           }
        }

   UpdateChartValue();
   BuildOrder();
   DrawPanel();
  }

//+------------------------------------------------------------------+
//| String helpers                                                    |
//+------------------------------------------------------------------+
string Trim(string s)
  {
   StringTrimLeft(s);
   StringTrimRight(s);
   return(s);
  }
//+------------------------------------------------------------------+
string Upper(string s)
  {
   StringToUpper(s);
   return(s);
  }
//+------------------------------------------------------------------+
string HHMM(const int minutes)
  {
   return(StringFormat("%02d:%02d", minutes / 60, minutes % 60));
  }
//+------------------------------------------------------------------+
//| "2h10" / "28m"                                                    |
//+------------------------------------------------------------------+
string MinsText(const int mins)
  {
   if(mins >= 60)
      return(StringFormat("%dh%02d", mins / 60, mins % 60));
   return(StringFormat("%dm", mins));
  }
//+------------------------------------------------------------------+
string DayTime(const datetime t)
  {
   string days[7] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   MqlDateTime d;
   TimeToStruct(t, d);
   return(days[d.day_of_week] + " " + TimeToString(t, TIME_MINUTES));
  }
//+------------------------------------------------------------------+
string GmtText()
  {
   int m  = g_srvOff / 60;
   int am = (m < 0) ? -m : m;
   string s = StringFormat("GMT%s%d", (m < 0) ? "-" : "+", am / 60);
   if(am % 60 != 0)
      s += StringFormat(":%02d", am % 60);
   return(s);
  }
//+------------------------------------------------------------------+
int SymDigits(const string sym)
  {
   return((int)SymbolInfoInteger(sym, SYMBOL_DIGITS));
  }
//+------------------------------------------------------------------+
ENUM_TIMEFRAMES TfOrChart(const ENUM_TIMEFRAMES tf)
  {
   return((tf == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : tf);
  }
//+------------------------------------------------------------------+
string TFName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));
  }
//+------------------------------------------------------------------+
//| "M15+H1" / "M5" - short label of the timeframes in use.           |
//+------------------------------------------------------------------+
string TFLabel()
  {
   string s = TFName(g_tfPrim);
   if(g_useMTF)
      s += "+" + TFName(g_tfConf);
   return(s);
  }

//+------------------------------------------------------------------+
//| Symbols                                                           |
//+------------------------------------------------------------------+
int KnownIndex(const string name)
  {
   string u = Upper(Trim(name));
   for(int k = 0; k < KNOWN_COUNT; k++)
     {
      if(g_kName[k] == u)
         return(k);
      string a[];
      int na = StringSplit(g_kAlias[k], ',', a);
      for(int j = 0; j < na; j++)
         if(a[j] == u)
            return(k);
     }
   return(-1);
  }
//+------------------------------------------------------------------+
string KeyOf(const string name)
  {
   int k = KnownIndex(name);
   return((k >= 0) ? g_kName[k] : Upper(Trim(name)));
  }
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
//| What may follow a base name: "", ".cash", "-ECN", "_i", "#", "m"  |
//| ... but not more letters or digits ("US30" must not match US3000).|
//+------------------------------------------------------------------+
bool SuffixOk(const string rest)
  {
   if(rest == "")
      return(true);
   ushort ch = StringGetCharacter(rest, 0);
   if(ch == '.' || ch == '-' || ch == '_' || ch == '#')
      return(true);
   return(rest == "CASH" || rest == "M" || rest == "C" || rest == "I" ||
          rest == "R" || rest == "PRO" || rest == "ECN");
  }
//+------------------------------------------------------------------+
//| Broker symbol = base + some suffix, any case. Cash CFDs win over  |
//| futures; then the shortest suffix.                                |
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
      int score = (rest == "") ? 0 : (StringFind(rest, "CASH") >= 0) ? 1 : 2;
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
//| Find the broker's name for one index: the forced name, else the   |
//| typed name and the built-in aliases, each with the suffix input,  |
//| bare, then with any suffix the broker uses. Only the name found   |
//| is selected in Market Watch.                                      |
//+------------------------------------------------------------------+
bool ResolveRow(IdxRow &r)
  {
   string cands[];
   int nc = 0;
   if(r.forced != "")
      AddCand(cands, nc, r.forced);
   else
     {
      AddCand(cands, nc, r.name);
      if(r.known >= 0)
        {
         AddCand(cands, nc, g_kName[r.known]);
         string a[];
         int na = StringSplit(g_kAlias[r.known], ',', a);
         for(int j = 0; j < na; j++)
            AddCand(cands, nc, a[j]);
        }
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
   if(sym == "")
      return(false);
   if(!SymbolSelect(sym, true))
     {
      PrintFormat("IMM: %s found as %s but it can't be added to Market Watch (error %d)",
                  r.name, sym, GetLastError());
      return(false);
     }
   r.sym = sym;
   return(true);
  }
//+------------------------------------------------------------------+
void InitRow(IdxRow &r)
  {
   r.name = ""; r.key = ""; r.known = -1; r.forced = ""; r.sym = ""; r.tried = "";
   r.ok = false; r.zone = Z_SRV; r.openMin = 0; r.closeMin = 1440; r.hasSess = false;
   r.sOpen = 0; r.sClose = 0; r.isOpen = false;
   r.hAtrP = INVALID_HANDLE; r.hAtrC = INVALID_HANDLE;
   r.hAdx  = INVALID_HANDLE; r.hEma  = INVALID_HANDLE;
   r.primOk = false; r.confOk = false;
   r.vPrim = 0.0; r.vConf = 0.0; r.value = 0.0;
   r.rawPrim = 0.0; r.c0 = 0.0; r.cN = 0.0; r.atr0 = 0.0;
   r.move = MV_WAIT; r.adx = 0.0; r.adxRising = false; r.ema = 0.0; r.stretch = 0.0;
   r.pdi = 0.0; r.ndi = 0.0; r.diPull = false;
   r.dbgBar = 0;
  }
//+------------------------------------------------------------------+
int FindName(const string &names[], const int n, const string name)
  {
   string key = KeyOf(name);
   for(int k = 0; k < n; k++)
      if(names[k] == Upper(name) || KeyOf(names[k]) == key)
         return(k);
   return(-1);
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
      if(nm == "" || FindName(names, n, nm) >= 0)
         continue;                               // empty or listed twice
      ArrayResize(names, n + 1);
      ArrayResize(forced, n + 1);
      names[n]  = Upper(nm);
      forced[n] = fz;
      n++;
     }
   if(n > MAX_ROWS)
     {
      PrintFormat("IMM: %d indices listed, only the first %d are used", n, MAX_ROWS);
      n = MAX_ROWS;
     }

   g_n = n;
   ArrayResize(g_rows, n);
   for(int i = 0; i < n; i++)
     {
      InitRow(g_rows[i]);
      g_rows[i].name   = names[i];
      g_rows[i].forced = forced[i];
      g_rows[i].known  = KnownIndex(names[i]);
      g_rows[i].key    = KeyOf(names[i]);
      g_rows[i].ok     = ResolveRow(g_rows[i]);
     }
  }
//+------------------------------------------------------------------+
int FindRow(const string name)
  {
   string u = Upper(Trim(name));
   string key = KeyOf(u);
   for(int i = 0; i < g_n; i++)
      if(g_rows[i].name == u || g_rows[i].key == key)
         return(i);
   return(-1);
  }
//+------------------------------------------------------------------+
//| ATR on both timeframes, ADX and EMA on the primary one, as CSM.   |
//| Touching the series starts the history download.                  |
//+------------------------------------------------------------------+
void CreateHandles()
  {
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
         continue;
      string s = g_rows[i].sym;
      double tmp[];
      CopyClose(s, g_tfPrim, 0, g_roc + 2, tmp);
      if(g_useMTF)
         CopyClose(s, g_tfConf, 0, g_roc + 2, tmp);

      g_rows[i].hAtrP = iATR(s, g_tfPrim, g_atrN);
      if(g_useMTF)
         g_rows[i].hAtrC = iATR(s, g_tfConf, g_atrN);
      g_rows[i].hAdx = iADX(s, g_tfPrim, InpADXPeriod);
      g_rows[i].hEma = iMA(s, g_tfPrim, InpExtEMA, 0, MODE_EMA, PRICE_CLOSE);
      if(g_rows[i].hAtrP == INVALID_HANDLE || (g_useMTF && g_rows[i].hAtrC == INVALID_HANDLE) ||
         g_rows[i].hAdx == INVALID_HANDLE || g_rows[i].hEma == INVALID_HANDLE)
         PrintFormat("IMM: indicator handles for %s could not all be created (error %d)", s, GetLastError());
     }
  }

//+------------------------------------------------------------------+
//| Sessions (CASH dot only)                                          |
//+------------------------------------------------------------------+
int ZoneFromName(const string z)
  {
   string u = Upper(Trim(z));
   for(int k = 0; k < ZONE_COUNT; k++)
      if(g_zoneName[k] == u)
         return(k);
   return(-1);
  }
//+------------------------------------------------------------------+
int ParseHHMM(const string text)
  {
   string s = Trim(text);
   int colon = StringFind(s, ":");
   if(colon <= 0)
      return(-1);
   int h = (int)StringToInteger(StringSubstr(s, 0, colon));
   int m = (int)StringToInteger(StringSubstr(s, colon + 1));
   if(h < 0 || h > 24 || m < 0 || m > 59 || (h == 24 && m > 0))
      return(-1);
   return(h * 60 + m);
  }
//+------------------------------------------------------------------+
//| "EU 09:00-17:30", "SRV 10:00-18:30" or "10:00-18:30" (= server).  |
//+------------------------------------------------------------------+
bool ParseSessSpec(const string spec, IdxRow &r)
  {
   string s = Trim(spec);
   int zone = Z_SRV;
   int sp = StringFind(s, " ");
   if(sp > 0)
     {
      zone = ZoneFromName(StringSubstr(s, 0, sp));
      if(zone < 0)
         return(false);
      s = Trim(StringSubstr(s, sp + 1));
     }
   int dash = StringFind(s, "-");
   if(dash <= 0)
      return(false);
   int o = ParseHHMM(StringSubstr(s, 0, dash));
   int c = ParseHHMM(StringSubstr(s, dash + 1));
   if(o < 0 || c < 0 || o == c || o >= 1440)
      return(false);
   r.zone    = zone;
   r.openMin = o;
   r.closeMin = c;
   r.hasSess = true;
   return(true);
  }
//+------------------------------------------------------------------+
//| Built-in session first, then InpSessions entries override it.     |
//+------------------------------------------------------------------+
void ParseSessions()
  {
   for(int i = 0; i < g_n; i++)
      if(g_rows[i].known >= 0)
         ParseSessSpec(g_kSess[g_rows[i].known], g_rows[i]);

   string ents[];
   int ne = StringSplit(InpSessions, ';', ents);
   for(int k = 0; k < ne; k++)
     {
      string t = Trim(ents[k]);
      if(t == "")
         continue;
      int eq = StringFind(t, "=");
      if(eq <= 0)
        {
         PrintFormat("IMM: session entry \"%s\" ignored: use NAME=ZONE HH:MM-HH:MM", t);
         continue;
        }
      int i = FindRow(StringSubstr(t, 0, eq));
      if(i < 0)
         continue;                               // index not in the symbol list
      if(!ParseSessSpec(StringSubstr(t, eq + 1), g_rows[i]))
         PrintFormat("IMM: session \"%s\" for %s can't be read: use e.g. EU 09:00-17:30 (zones NY LON EU TKY HKG SYD SRV)",
                     Trim(StringSubstr(t, eq + 1)), g_rows[i].name);
     }

   for(int i = 0; i < g_n; i++)
      if(!g_rows[i].hasSess)
        {
         g_rows[i].zone     = Z_SRV;
         g_rows[i].openMin  = 0;
         g_rows[i].closeMin = 1440;
         PrintFormat("IMM: no cash session known for %s: using the whole server day. Add %s=ZONE HH:MM-HH:MM to the sessions input.",
                     g_rows[i].name, g_rows[i].name);
        }
  }
//+------------------------------------------------------------------+
string SessText(const IdxRow &r)
  {
   return(StringFormat("%s %s-%s", g_zoneName[r.zone], HHMM(r.openMin), HHMM(r.closeMin)));
  }
//+------------------------------------------------------------------+
void LogSetup()
  {
   PrintFormat("IMM: momentum on %s%s, %d-bar log return / ATR(%d), EMA(%d) over bars; move state on %s",
               TFLabel(), g_chartTF ? " (chart timeframe)" : "", g_roc, g_atrN, g_smooth, TFName(g_tfPrim));
   PrintFormat("IMM: server time %s%s", GmtText(),
               g_srvNyRule ? " (New York close: GMT+2 in U.S. winter, GMT+3 in U.S. summer)"
                           : " (assumed fixed for past dates)");
   datetime today = DayStart(g_now);
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
        {
         PrintFormat("IMM: %s not found at this broker (tried %s). Add %s=BROKERSYMBOL to the symbol list.",
                     g_rows[i].name, g_rows[i].tried, g_rows[i].name);
         continue;
        }
      datetime o, c;
      SessionOn(g_rows[i], today, o, c);
      PrintFormat("IMM: %s -> %s, cash session %s = server %s-%s on %s",
                  g_rows[i].name, g_rows[i].sym, SessText(g_rows[i]),
                  TimeToString(o, TIME_MINUTES), TimeToString(c, TIME_MINUTES),
                  TimeToString(today, TIME_DATE));
     }
  }

//+------------------------------------------------------------------+
//| Time zones. DST changes happen at weekends, so they are decided   |
//| by date alone; sessions only run on weekdays.                     |
//+------------------------------------------------------------------+
datetime DayStart(const datetime t)
  {
   return((datetime)(((long)t / 86400) * 86400));
  }
//+------------------------------------------------------------------+
int DayOfWeek(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.day_of_week);
  }
//+------------------------------------------------------------------+
bool IsWeekday(const datetime t)
  {
   int dow = DayOfWeek(t);
   return(dow >= 1 && dow <= 5);
  }
//+------------------------------------------------------------------+
datetime MakeDate(const int y, const int m, const int d)
  {
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y;
   s.mon  = m;
   s.day  = d;
   return(StructToTime(s));
  }
//+------------------------------------------------------------------+
datetime NthSunday(const int y, const int m, const int nth)
  {
   datetime first = MakeDate(y, m, 1);
   int add = (7 - DayOfWeek(first)) % 7 + 7 * (nth - 1);
   return(first + add * 86400);
  }
//+------------------------------------------------------------------+
datetime LastSunday(const int y, const int m)
  {
   datetime last = ((m == 12) ? MakeDate(y + 1, 1, 1) : MakeDate(y, m + 1, 1)) - 86400;
   return(last - DayOfWeek(last) * 86400);
  }
//+------------------------------------------------------------------+
int YearOf(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.year);
  }
//+------------------------------------------------------------------+
bool UsDst(const datetime day)      // 2nd Sunday of March to 1st Sunday of November
  {
   int y = YearOf(day);
   return(day >= NthSunday(y, 3, 2) && day < NthSunday(y, 11, 1));
  }
//+------------------------------------------------------------------+
bool EuDst(const datetime day)      // last Sunday of March to last Sunday of October
  {
   int y = YearOf(day);
   return(day >= LastSunday(y, 3) && day < LastSunday(y, 10));
  }
//+------------------------------------------------------------------+
bool AuDst(const datetime day)      // 1st Sunday of October to 1st Sunday of April
  {
   int y = YearOf(day);
   return(day < NthSunday(y, 4, 1) || day >= NthSunday(y, 10, 1));
  }
//+------------------------------------------------------------------+
//| Server minus GMT. The live value is exact; for past dates a       |
//| New York close server (GMT+2 / GMT+3) follows U.S. DST.           |
//+------------------------------------------------------------------+
void UpdateServerOffset()
  {
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   g_srvOff = (int)(MathRound(off / 1800.0) * 1800);
   g_srvNyRule = (g_srvOff == (UsDst(DayStart(TimeGMT())) ? 3 : 2) * 3600);
  }
//+------------------------------------------------------------------+
int ServerOffsetAt(const datetime day)
  {
   if(g_srvNyRule)
      return((UsDst(day) ? 3 : 2) * 3600);
   return(g_srvOff);
  }
//+------------------------------------------------------------------+
//| Exchange-local time minus GMT on that local date.                 |
//+------------------------------------------------------------------+
int ZoneOffsetSec(const int zone, const datetime day)
  {
   switch(zone)
     {
      case Z_NY:  return((UsDst(day) ? -4 : -5) * 3600);
      case Z_LON: return((EuDst(day) ? 1 : 0) * 3600);
      case Z_EU:  return((EuDst(day) ? 2 : 1) * 3600);
      case Z_TKY: return(9 * 3600);
      case Z_HKG: return(8 * 3600);
      case Z_SYD: return((AuDst(day) ? 11 : 10) * 3600);
     }
   return(ServerOffsetAt(day));               // SRV: already server time
  }
//+------------------------------------------------------------------+
//| Cash session held on exchange-local date `day`, in server time.   |
//+------------------------------------------------------------------+
void SessionOn(const IdxRow &r, const datetime day, datetime &o, datetime &c)
  {
   long shift = (long)ServerOffsetAt(day) - (long)ZoneOffsetSec(r.zone, day);
   int closeMin = (r.closeMin <= r.openMin) ? r.closeMin + 1440 : r.closeMin;
   o = (datetime)((long)day + r.openMin * 60 + shift);
   c = (datetime)((long)day + closeMin * 60 + shift);
  }
//+------------------------------------------------------------------+
//| The most recent session that opened at or before T. Weekdays only.|
//+------------------------------------------------------------------+
bool LastSession(const IdxRow &r, const datetime T, datetime &o, datetime &c)
  {
   datetime day = DayStart(T) + 86400;       // the exchange date can run a day ahead
   for(int k = 0; k < 14; k++, day -= 86400)
     {
      if(!IsWeekday(day))
         continue;
      SessionOn(r, day, o, c);
      if(o <= T)
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
bool NextSession(const IdxRow &r, const datetime T, datetime &o, datetime &c)
  {
   datetime day = DayStart(T) - 86400;
   for(int k = 0; k < 14; k++, day += 86400)
     {
      if(!IsWeekday(day))
         continue;
      SessionOn(r, day, o, c);
      if(o > T)
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
//| Open = inside the window on an exchange weekday and quoting.      |
//+------------------------------------------------------------------+
void UpdateSession(IdxRow &r)
  {
   r.isOpen = false;
   datetime o, c;
   if(!LastSession(r, g_now, o, c))
      return;
   r.sOpen  = o;
   r.sClose = c;
   long lastQuote = SymbolInfoInteger(r.sym, SYMBOL_TIME);
   r.isOpen = (g_now >= o && g_now < c) &&
              (lastQuote <= 0 || (long)g_now - lastQuote < QUOTE_STALE);
  }

//+------------------------------------------------------------------+
//| Momentum. Ported from Include/CurrencyStrengthCore.mqh: per index |
//| instead of per currency, always ATR-normalized, no z-score.       |
//| Like CSM it includes the forming bar (shift 0); the EMA runs      |
//| across bars, so a reload gives the same values.                   |
//+------------------------------------------------------------------+
bool SeriesReady(const string sym, const ENUM_TIMEFRAMES tf, const int bars)
  {
   if(!(bool)SymbolInfoInteger(sym, SYMBOL_SELECT))
      return(false);
   long have = SeriesInfoInteger(sym, tf, SERIES_BARS_COUNT);
   return(have >= MathMax(bars, g_roc + 1));
  }
//+------------------------------------------------------------------+
int SmoothBars()
  {
   return((g_smooth > 1) ? g_smooth * EMA_WARMUP : 1);
  }
//+------------------------------------------------------------------+
//| CSM's PairReturnSeries: log return over g_roc bars /              |
//| ((ATR / price) * sqrt(g_roc)), the move in "expected moves", at   |
//| bar shifts 0..m-1. All or nothing. c0, cN, atr0 are shift 0's     |
//| inputs, for the debug log.                                        |
//+------------------------------------------------------------------+
bool ReturnSeries(const string sym, const ENUM_TIMEFRAMES tf, const int atrHandle,
                  const int m, double &ret[], double &c0, double &cN, double &atr0)
  {
   int need = g_roc + m;
   if(!SeriesReady(sym, tf, need))
      return(false);

   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, need, c) < need)
      return(false);

   double a[];
   ArraySetAsSeries(a, true);
   if(atrHandle == INVALID_HANDLE)
      return(false);
   if(BarsCalculated(atrHandle) < g_atrN + m)
      return(false);
   if(CopyBuffer(atrHandle, 0, 0, m, a) < m)
      return(false);

   ArrayResize(ret, m);
   double sqrtN = MathSqrt((double)g_roc);
   for(int k = 0; k < m; k++)
     {
      double x0 = c[k], xN = c[k + g_roc];
      if(x0 <= 0.0 || xN <= 0.0)
         return(false);
      if(a[k] <= 0.0 || a[k] == EMPTY_VALUE)
         return(false);
      ret[k] = MathLog(x0 / xN) / ((a[k] / x0) * sqrtN);
     }
   c0   = c[0];
   cN   = c[g_roc];
   atr0 = a[0];
   return(true);
  }
//+------------------------------------------------------------------+
//| CSM's StrengthOnTF smoothing: EMA from the oldest bar to the      |
//| current one.                                                      |
//+------------------------------------------------------------------+
double SmoothSeries(const double &ret[], const int m)
  {
   double alpha = (g_smooth > 1) ? 2.0 / (g_smooth + 1.0) : 1.0;
   double out = 0.0;
   for(int k = m - 1; k >= 0; k--)               // oldest bar -> current bar
      out = (k == m - 1) ? ret[k] : out + alpha * (ret[k] - out);
   return(out);
  }
//+------------------------------------------------------------------+
//| Value = w * primary + (1 - w) * confirmation, or the primary      |
//| alone when there is no confirmation value (CSM's blend).          |
//+------------------------------------------------------------------+
void CalcMomentum(IdxRow &r)
  {
   int m = SmoothBars();
   double ret[];
   double c0 = 0.0, cN = 0.0, a0 = 0.0;
   r.primOk = ReturnSeries(r.sym, g_tfPrim, r.hAtrP, m, ret, c0, cN, a0);
   if(r.primOk)
     {
      r.vPrim   = SmoothSeries(ret, m);
      r.rawPrim = ret[0];
      r.c0      = c0;
      r.cN      = cN;
      r.atr0    = a0;
     }

   r.confOk = false;
   if(g_useMTF)
     {
      double rc[];
      double d0 = 0.0, dN = 0.0, b0 = 0.0;
      r.confOk = ReturnSeries(r.sym, g_tfConf, r.hAtrC, m, rc, d0, dN, b0);
      if(r.confOk)
         r.vConf = SmoothSeries(rc, m);
     }

   if(r.primOk)
      r.value = (g_useMTF && r.confOk) ? g_w * r.vPrim + (1.0 - g_w) * r.vConf : r.vPrim;
  }
//+------------------------------------------------------------------+
//| CSM's PairMoveState on the primary timeframe, oriented to the     |
//| value's direction, with two IMM-only rules:                       |
//| - MV_FLAT below |VALUE| InpMinValue. CSM only classifies pairs    |
//|   with a strength gap >= 1.0; without this every flat row would   |
//|   get a direction from noise.                                     |
//| - EARLY / RUN need +DI / -DI to point the same way as the value;  |
//|   otherwise the last bars push against the move: PULL.            |
//| MV_WAIT while the data loads.                                     |
//+------------------------------------------------------------------+
void CalcMove(IdxRow &r)
  {
   r.move   = MV_WAIT;
   r.diPull = false;
   if(!r.primOk)
      return;
   string sym = r.sym;
   ENUM_TIMEFRAMES tf = g_tfPrim;
   if(!SeriesReady(sym, tf, 0))
      return;

   if(r.hAdx == INVALID_HANDLE || BarsCalculated(r.hAdx) < g_adxSlope + 1)
      return;
   double adx[], pdi[], ndi[];
   ArraySetAsSeries(adx, true);
   if(CopyBuffer(r.hAdx, MAIN_LINE, 0, g_adxSlope + 1, adx) < g_adxSlope + 1)
      return;
   if(CopyBuffer(r.hAdx, PLUSDI_LINE, 0, 1, pdi) < 1 || CopyBuffer(r.hAdx, MINUSDI_LINE, 0, 1, ndi) < 1)
      return;

   if(r.hEma == INVALID_HANDLE || BarsCalculated(r.hEma) < 1)
      return;
   double ema[];
   ArraySetAsSeries(ema, true);
   if(CopyBuffer(r.hEma, 0, 0, 1, ema) < 1)
      return;

   if(r.hAtrP == INVALID_HANDLE || BarsCalculated(r.hAtrP) < 1)
      return;
   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(r.hAtrP, 0, 0, 1, atr) < 1 || atr[0] <= 0.0)
      return;

   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, 1, c) < 1)
      return;

   int dir     = (r.value >= 0.0) ? 1 : -1;
   r.adx       = adx[0];
   r.adxRising = (adx[0] > adx[g_adxSlope]);
   r.pdi       = pdi[0];
   r.ndi       = ndi[0];
   r.ema       = ema[0];
   double s    = (c[0] - ema[0]) / atr[0];       // signed stretch in ATR
   r.stretch   = (dir >= 0) ? s : -s;            // oriented to the move
   bool diWith = (dir > 0) ? (r.pdi > r.ndi) : (r.ndi > r.pdi);

   if(MathAbs(r.value) < InpMinValue)
      r.move = MV_FLAT;
   else if(r.adx < InpADXTrend)
      r.move = MV_RANGE;
   else if(r.stretch > InpStretchMax)
      r.move = MV_EXT;
   else if(r.stretch < STRETCH_PULL)
      r.move = MV_PULL;
   else if(!diWith)
     {
      r.move   = MV_PULL;                        // trend labels need the DI lines on its side
      r.diPull = true;
     }
   else if(r.adxRising && r.stretch <= InpStretchEarly)
      r.move = MV_EARLY;
   else
      r.move = MV_RUN;
  }
//+------------------------------------------------------------------+
string MoveName(const int mv)
  {
   switch(mv)
     {
      case MV_EARLY: return("EARLY");
      case MV_RUN:   return("RUN");
      case MV_PULL:  return("PULL");
      case MV_EXT:   return("EXT");
      case MV_RANGE: return("RANGE");
      case MV_FLAT:  return("\x2014");
     }
   return("WAIT");
  }
//+------------------------------------------------------------------+
//| InpDebugLog: enough to check the unsmoothed value by hand:        |
//| ln(close / close N bars ago) / ((ATR / close) * sqrt(N)).         |
//+------------------------------------------------------------------+
void DebugLine(const IdxRow &r)
  {
   int dg = SymDigits(r.sym);
   string conf = (g_useMTF && r.confOk) ? StringFormat(", %s %+.2f", TFName(g_tfConf), r.vConf) : "";
   PrintFormat("IMM dbg %s (%s) %s: close %s, %d bars ago %s, ln return %+.3f%%, ATR(%d) %s = %.3f%% of price -> raw %+.2f | smoothed %s %+.2f%s -> VALUE %+.2f | ADX %.1f%s, +DI %.1f, -DI %.1f, EMA%d %s, stretch %+.2f ATR -> %s",
               r.name, r.sym, TFName(g_tfPrim),
               DoubleToString(r.c0, dg), g_roc, DoubleToString(r.cN, dg),
               (r.cN > 0.0 && r.c0 > 0.0) ? 100.0 * MathLog(r.c0 / r.cN) : 0.0,
               g_atrN, DoubleToString(r.atr0, dg), (r.c0 > 0.0) ? 100.0 * r.atr0 / r.c0 : 0.0,
               r.rawPrim, TFName(g_tfPrim), r.vPrim, conf, r.value,
               r.adx, r.adxRising ? " rising" : "", r.pdi, r.ndi, InpExtEMA, DoubleToString(r.ema, dg),
               r.stretch, (r.move == MV_FLAT) ? "flat" : MoveName(r.move));
  }
//+------------------------------------------------------------------+
void UpdateChartValue()
  {
   g_chartVal = EMPTY_VALUE;
   if(!g_loading)
      for(int i = 0; i < g_n; i++)
         if(g_rows[i].ok && g_rows[i].sym == _Symbol && g_rows[i].primOk)
           {
            g_chartVal = g_rows[i].value;
            break;
           }
   int sz = ArraySize(g_buf);
   if(sz > 0)
      g_buf[sz - 1] = g_chartVal;
  }

//+------------------------------------------------------------------+
//| Row order: found indices with a value first, strongest up to      |
//| strongest down (CSM's strong-to-weak), or the symbol list order.  |
//+------------------------------------------------------------------+
bool SortsBefore(const int a, const int b)
  {
   if(g_rows[a].ok != g_rows[b].ok)
      return(g_rows[a].ok);
   if(!g_rows[a].ok)
      return(false);
   if(g_rows[a].primOk != g_rows[b].primOk)
      return(g_rows[a].primOk);
   if(!g_rows[a].primOk)
      return(false);
   return(g_rows[a].value > g_rows[b].value);
  }
//+------------------------------------------------------------------+
void BuildOrder()
  {
   ArrayResize(g_order, g_n);
   for(int i = 0; i < g_n; i++)
      g_order[i] = i;
   if(InpSortMode == IMM_SORT_FIXED)
      return;
   for(int a = 1; a < g_n; a++)
     {
      int key = g_order[a];
      int j = a - 1;
      while(j >= 0 && SortsBefore(key, g_order[j]))
        {
         g_order[j + 1] = g_order[j];
         j--;
        }
      g_order[j + 1] = key;
     }
  }

//+------------------------------------------------------------------+
//| Open the index's chart (bring an open one to the front).          |
//| Same as CurrencyStrengthMatrix's OPEN button.                     |
//+------------------------------------------------------------------+
void OpenChart(const string sym)
  {
   ENUM_TIMEFRAMES tf = (InpOpenTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpOpenTF;

   for(long c = ChartFirst(); c >= 0; c = ChartNext(c))
      if(c != ChartID() && ChartSymbol(c) == sym && ChartPeriod(c) == tf)
        {
         ChartSetInteger(c, CHART_BRING_TO_TOP, true);
         return;
        }

   long c = ChartOpen(sym, tf);
   if(c == 0)
     {
      PrintFormat("IMM: could not open %s chart (error %d)", sym, GetLastError());
      return;
     }
   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = OpenTemplatePath();
   if(tpl != "" && !ChartApplyTemplate(c, tpl))
      PrintFormat("IMM: could not apply template %s to %s (error %d)", tpl, sym, GetLastError());
  }
//+------------------------------------------------------------------+
//| Template relative to the terminal's MQL5 folder, "" when none.    |
//+------------------------------------------------------------------+
string OpenTemplatePath()
  {
   string name = Trim(InpOpenTemplate);
   if(name == "")
      return("");
   int n = StringLen(name);
   if(n > 4 && StringCompare(StringSubstr(name, n - 4), ".tpl", false) == 0)
      name = StringSubstr(name, 0, n - 4);
   return("\\Profiles\\Templates\\" + name + ".tpl");
  }
//+------------------------------------------------------------------+
string OpenTFName()
  {
   ENUM_TIMEFRAMES tf = (InpOpenTF == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpOpenTF;
   return(TFName(tf));
  }

//+------------------------------------------------------------------+
//| Panel                                                             |
//+------------------------------------------------------------------+
#define FONT_MONO "Consolas"
#define FONT_BOLD "Consolas Bold"

//--- columns, in characters of the main font from the left text edge
//    (labels anchored left or right as noted); a row is 64 characters
#define C_RANK    2.0      // right edge
#define C_NAME    3.0      // left
#define C_VALUE  16.0      // right
#define C_TRACK0 17.5      // bar track, left edge
#define C_TRACK1 39.0      // bar track, right edge
#define C_ARROW  40.5      // left
#define C_MOVE   42.0      // left
#define C_ADX    51.0      // right
#define C_STR    57.5      // right
#define C_CASH   59.5      // left
#define W_CHARS  64.0

void SetTheme()
  {
   if(InpScheme == IMM_LIGHT)
     {
      g_th.bg      = C'250,250,252';
      g_th.text    = C'28,32,42';
      g_th.muted   = C'96,102,116';
      g_th.dim     = C'168,172,184';
      g_th.pos     = C'0,145,80';
      g_th.neg     = C'205,45,45';
      g_th.neutral = C'118,123,136';
      g_th.warn    = C'205,120,0';
      g_th.accent  = C'35,105,215';
      g_th.early   = C'0,145,80';
      g_th.run     = C'70,135,85';
      g_th.pull    = C'0,135,165';
      g_th.range   = C'118,123,136';
     }
   else
     {
      // move-state colours as in CurrencyStrengthMatrix
      g_th.bg      = C'17,19,26';
      g_th.text    = C'226,229,237';
      g_th.muted   = C'128,134,152';
      g_th.dim     = C'82,86,102';
      g_th.pos     = C'38,208,124';
      g_th.neg     = C'240,84,84';
      g_th.neutral = C'150,155,168';
      g_th.warn    = C'245,166,35';
      g_th.accent  = C'86,156,255';
      g_th.early   = C'38,208,124';
      g_th.run     = C'130,190,140';
      g_th.pull    = C'64,196,220';
      g_th.range   = C'125,130,145';
     }
  }
//+------------------------------------------------------------------+
string StateLegend()
  {
   return(StringFormat("EARLY trend starting, room to run | RUN mid-trend | "
                       "PULL pulled back against trend (price back across EMA%d, or -DI / +DI against the move) | "
                       "EXT > %.1f ATR stretched, revert risk | RANGE ADX < %.0f, no trend | "
                       "\x2014 |VALUE| below %.1f, no clear move", InpExtEMA, InpStretchMax, InpADXTrend, InpMinValue));
  }
//+------------------------------------------------------------------+
void BuildTips()
  {
   string tfs = g_useMTF
                ? StringFormat("%.0f%% %s + %.0f%% %s", g_w * 100.0, TFName(g_tfPrim),
                               (1.0 - g_w) * 100.0, TFName(g_tfConf))
                : TFName(g_tfPrim) + (g_chartTF ? " (the chart's timeframe)" : "");
   g_tipValue = StringFormat("Momentum: %d-bar log return / (ATR(%d) / price x sqrt %d), EMA(%d) over bars, %s. "
                             "+ = up, - = down: each index's own move, not ranked against the others. "
                             "Same math as CurrencyStrengthMatrix, without its z-score. Bar full at +/-%.1f.",
                             g_roc, g_atrN, g_roc, g_smooth, tfs, InpBarFull);
   g_tipMove  = StateLegend();
   g_tipAdx   = StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, TFName(g_tfPrim), InpADXTrend);
   g_tipStr   = StringFormat("Distance from EMA%d on %s in ATRs, in the move's direction", InpExtEMA, TFName(g_tfPrim));
   g_tipCash  = "\x25CF = the cash session is open now (exchange hours, DST handled). "
                "Information only: values and states run around the clock.";
  }
//+------------------------------------------------------------------+
//--- font metrics, measured each draw so the layout fits any font
//    size and any Windows display scaling (as CurrencyStrengthMatrix)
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
     {
      g_cw = w / 10.0;
      g_lh = (int)h;
     }
   else
     {
      double px = InpFontSize * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;
      g_cw = px * 0.55;
      g_lh = (int)MathRound(px * 1.25);
     }
   TextSetFont(FONT_MONO, -g_fsS * 10);
   if(TextGetSize("0", w, h) && h > 0)
      g_lhs = (int)h;
   else
      g_lhs = (int)MathRound(g_lh * 0.8);
  }
//+------------------------------------------------------------------+
int CX(const double chars)
  {
   return((int)MathRound(chars * g_cw));
  }
//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   if(t < 0.0) t = 0.0;
   if(t > 1.0) t = 1.0;
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound(( ia       & 0xFF) + ((( ib       & 0xFF) - ( ia       & 0xFF)) * t));
   int g  = (int)MathRound(((ia >> 8 ) & 0xFF) + ((((ib >> 8 ) & 0xFF) - ((ia >> 8 ) & 0xFF)) * t));
   int bl = (int)MathRound(((ia >> 16) & 0xFF) + ((((ib >> 16) & 0xFF) - ((ia >> 16) & 0xFF)) * t));
   return((color)(r | (g << 8) | (bl << 16)));
  }
//+------------------------------------------------------------------+
//| Diverging ramp: neutral grey at 0 -> green (+) / red (-), full    |
//| colour at |v| >= full. The ease curve keeps small values readable.|
//+------------------------------------------------------------------+
color ScaleColor(const double v, const double full)
  {
   double norm = (full > 0.0) ? v / full : 0.0;
   if(norm > 1.0) norm = 1.0;
   if(norm < -1.0) norm = -1.0;
   double t = MathPow(MathAbs(norm), 0.7);
   return(Mix(g_th.neutral, (norm >= 0.0) ? g_th.pos : g_th.neg, t));
  }
//+------------------------------------------------------------------+
color MoveColor(const int mv)
  {
   switch(mv)
     {
      case MV_EARLY: return(g_th.early);
      case MV_RUN:   return(g_th.run);
      case MV_PULL:  return(g_th.pull);
      case MV_EXT:   return(g_th.warn);
      case MV_RANGE: return(g_th.range);
     }
   return(g_th.dim);
  }
//+------------------------------------------------------------------+
//| Every property is set on every call, so objects left by another   |
//| instance (template load) are re-styled, not trusted.              |
//+------------------------------------------------------------------+
void MakeLabel(const string name, const int x, const int y,
               const string text, const color clr, const int fontSize,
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
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10);   // win clicks over lines behind the panel
  }
//+------------------------------------------------------------------+
void MakeRect(const string name, const int x, const int y,
              const int w, const int h, const color bg,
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
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 10);
  }
//+------------------------------------------------------------------+
void DelPrefix(const string p)
  {
   ObjectsDeleteAll(0, PREFIX + p);
  }
//+------------------------------------------------------------------+
void DelCells(const string p, const string &cells[])
  {
   for(int k = 0; k < ArraySize(cells); k++)
      ObjectDelete(0, p + cells[k]);
  }
//+------------------------------------------------------------------+
string SymTip(const int i)
  {
   string s = StringFormat("%s = %s at this broker. Cash session %s", g_rows[i].name, g_rows[i].sym,
                           SessText(g_rows[i]));
   if(g_rows[i].sOpen > 0)
      s += StringFormat(" = server %s-%s", TimeToString(g_rows[i].sOpen, TIME_MINUTES),
                        TimeToString(g_rows[i].sClose, TIME_MINUTES));
   s += StringFormat(". Click to open its %s chart.", OpenTFName());
   return(s);
  }
//+------------------------------------------------------------------+
string ValueTip(const int i)
  {
   if(g_useMTF && g_rows[i].confOk)
      return(StringFormat("%s momentum %+.2f = %.2f x %s %+.2f + %.2f x %s %+.2f. %s",
                          g_rows[i].name, g_rows[i].value, g_w, TFName(g_tfPrim), g_rows[i].vPrim,
                          1.0 - g_w, TFName(g_tfConf), g_rows[i].vConf, g_tipValue));
   return(StringFormat("%s momentum %+.2f on %s. %s", g_rows[i].name, g_rows[i].value,
                       TFName(g_tfPrim), g_tipValue));
  }
//+------------------------------------------------------------------+
string MoveTip(const int i)
  {
   int mv = g_rows[i].move;
   bool up = (g_rows[i].value >= 0.0);
   if(mv == MV_FLAT)
      return(StringFormat("%s: |VALUE| %.2f is below %.1f, no clear move, so no direction or state "
                          "(CurrencyStrengthMatrix only labels pairs with a strength gap of at least 1.0). ADX %.0f.",
                          g_rows[i].name, MathAbs(g_rows[i].value), InpMinValue, g_rows[i].adx));
   string why;
   if(mv == MV_EARLY)      why = StringFormat("ADX rising, stretch <= %.1f ATR: move starting", InpStretchEarly);
   else if(mv == MV_RUN)   why = "trending, mid-move";
   else if(mv == MV_PULL && g_rows[i].diPull)
      why = StringFormat("trending, but %s is above %s: the last bars push against the move", up ? "-DI" : "+DI", up ? "+DI" : "-DI");
   else if(mv == MV_PULL)  why = StringFormat("trending, price pulled back across EMA%d", InpExtEMA);
   else if(mv == MV_EXT)   why = StringFormat("stretched > %.1f ATR from EMA%d: revert risk", InpStretchMax, InpExtEMA);
   else if(mv == MV_RANGE) why = StringFormat("ADX < %.0f: no trend", InpADXTrend);
   else                    return(g_rows[i].name + ": ADX / EMA data still loading");
   return(StringFormat("%s %s %s: %s (ADX %.0f%s, +DI %.0f, -DI %.0f, stretch %+.1f ATR)", g_rows[i].name,
                       up ? "up" : "down", MoveName(mv), why, g_rows[i].adx,
                       g_rows[i].adxRising ? " rising" : "", g_rows[i].pdi, g_rows[i].ndi, g_rows[i].stretch));
  }
//+------------------------------------------------------------------+
string CashTip(const int i)
  {
   if(g_rows[i].isOpen)
      return(StringFormat("Cash session open until %s server (%s left). %s",
                          TimeToString(g_rows[i].sClose, TIME_MINUTES),
                          MinsText((int)(((long)g_rows[i].sClose - (long)g_now + 59) / 60)), g_tipCash));
   datetime no, nc;
   if(NextSession(g_rows[i], g_now, no, nc))
      return(StringFormat("Cash session closed. Next open %s server (in %s). %s", DayTime(no),
                          MinsText((int)(((long)no - (long)g_now + 59) / 60)), g_tipCash));
   return("Cash session closed. " + g_tipCash);
  }
//+------------------------------------------------------------------+
void DrawPanel()
  {
   MeasureFont();
   int pad   = MathMax(8, CX(1.3));
   int vpad  = MathMax(5, g_lh / 2);
   int gap   = MathMax(4, g_lh / 3);
   int rowH  = (InpRowHeight > 0) ? InpRowHeight : g_lh + MathMax(3, g_lh / 4);
   int colH  = g_lhs + 4;
   int subY0 = vpad + g_lh + 1;                  // subtitle offset from the top
   int hdrH  = subY0 + g_lhs + vpad;
   int pw    = pad * 2 + CX(W_CHARS);
   int ph    = g_loading ? hdrH + gap + g_lh + pad
                         : hdrH + gap + colH + g_n * rowH + pad / 2 + 2;

   int x0 = InpX, y0 = InpY;
   if(InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER)
      x0 = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - pw - InpX;
   if(InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER)
      y0 = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0) - ph - InpY;
   if(x0 < 0) x0 = 0;
   if(y0 < 0) y0 = 0;

   color cBg     = g_th.bg;
   color cHead   = Mix(cBg, g_th.text, 0.06);
   color cZebra  = Mix(cBg, g_th.text, 0.03);
   color cTrack  = Mix(cBg, g_th.text, 0.07);
   color cLine   = Mix(cBg, g_th.text, 0.13);
   color cBorder = Mix(cBg, g_th.text, 0.16);

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, PREFIX + "bg") < 0)
      ObjectsDeleteAll(0, PREFIX);
   MakeRect(PREFIX + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- header ------------------------------------------------------
   int cx    = x0 + pad;
   int right = cx + CX(W_CHARS);
   MakeRect(PREFIX + "h_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead);
   MakeRect(PREFIX + "h_acc",   x0 + 1, y0 + 1, 3,      hdrH - 1, g_th.accent);
   MakeLabel(PREFIX + "h_title", cx, y0 + vpad, "INDEX MOMENTUM", g_th.text, InpFontSize, FONT_BOLD,
             ANCHOR_LEFT_UPPER, "IndexMomentumMatrix: where the momentum is, per equity index. Insight only.");
   MakeLabel(PREFIX + "h_sub", cx, y0 + subY0,
             StringFormat("%s%s \x00B7 LR%d \x00B7 ATR%d \x00B7 %s %s", TFLabel(), g_chartTF ? " chart" : "",
                          g_roc, g_atrN, GmtText(), TimeToString(g_now, TIME_MINUTES)),
             g_th.muted, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("%s %s, %d-bar log return in ATR(%d) units. Server time and its offset from GMT.",
                          g_chartTF ? "Chart timeframe" : "Timeframes", TFLabel(), g_roc, g_atrN));
   bool allReady = (g_found > 0 && g_ready == g_found);
   MakeLabel(PREFIX + "h_cnt", right, y0 + subY0, StringFormat("%d/%d", g_ready, g_found),
             allReady ? Mix(g_th.pos, g_th.muted, 0.35) : g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             "Indices with data / indices found at this broker");

   int y = y0 + hdrH + gap;

   //--- loading -----------------------------------------------------
   if(g_loading)
     {
      MakeLabel(PREFIX + "load", cx, y, StringFormat("loading data\x2026 %d/%d indices", g_ready, g_found),
                g_th.muted, InpFontSize);
      DelPrefix("r");
      DelPrefix("c_");
      ObjectDelete(0, PREFIX + "axis");
      ChartRedraw();
      return;
     }
   ObjectDelete(0, PREFIX + "load");

   //--- column headers (small font, aligned to the main-font grid) ---
   color ch = g_th.dim;
   int trackX = cx + CX(C_TRACK0);
   int trackW = CX(C_TRACK1) - CX(C_TRACK0);
   MakeLabel(PREFIX + "c_n", cx + CX(C_RANK),  y, "#",     ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             (InpSortMode == IMM_SORT_FIXED) ? "Order of the symbol list" : "Strongest up first, strongest down last");
   MakeLabel(PREFIX + "c_s", cx + CX(C_NAME),  y, "INDEX", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("Click an index to open its %s chart", OpenTFName()));
   MakeLabel(PREFIX + "c_v", cx + CX(C_VALUE), y, "VALUE", ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipValue);
   MakeLabel(PREFIX + "c_d", trackX,           y, "DOWN",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipValue);
   MakeLabel(PREFIX + "c_u", trackX + trackW,  y, "UP",    ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipValue);
   MakeLabel(PREFIX + "c_m", cx + CX(C_ARROW), y, "MOVE",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipMove);
   MakeLabel(PREFIX + "c_x", cx + CX(C_ADX),   y, "ADX",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipAdx);
   MakeLabel(PREFIX + "c_r", cx + CX(C_STR),   y, "STR",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipStr);
   MakeLabel(PREFIX + "c_c", cx + CX(C_CASH),  y, "CASH",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipCash);

   //--- rows --------------------------------------------------------
   int rowsTop = y + colH;
   for(int k = 0; k < g_n; k++)
     {
      int ry = rowsTop + k * rowH;
      DrawRow(k, g_order[k], cx, ry, rowH, x0, pw, (k % 2 == 1) ? cZebra : cBg, cTrack);
     }
   if(g_n > 0)
      MakeRect(PREFIX + "axis", trackX + trackW / 2, rowsTop + 2, 1, g_n * rowH - 4, cLine);
   else
      ObjectDelete(0, PREFIX + "axis");
   for(int k = g_n; k < MAX_ROWS; k++)
      DelPrefix("r" + IntegerToString(k) + "_");
   ChartRedraw();
  }
//+------------------------------------------------------------------+
void Cell(const string name, const int x, const int y, const string text,
          const color clr, const string tip,
          const ENUM_ANCHOR_POINT anchor = ANCHOR_RIGHT_UPPER,
          const string font = FONT_MONO)
  {
   MakeLabel(name, x, y, text, clr, InpFontSize, font, anchor, tip);
  }
//+------------------------------------------------------------------+
//| Cells: z background (click target), n rank, s name, v value,      |
//| t track, b bar, a arrow, m move, x ADX, r stretch, c cash.        |
//+------------------------------------------------------------------+
void DrawRow(const int k, const int i, const int cx, const int ry, const int rowH,
             const int x0, const int pw, const color rowBg, const color cTrack)
  {
   string p       = PREFIX + "r" + IntegerToString(k) + "_";
   int    ty      = ry + (rowH - g_lh) / 2;
   int    barH    = MathMax(4, (g_lh * 11) / 20);
   int    by      = ry + (rowH - barH) / 2;
   int    trackX  = cx + CX(C_TRACK0);
   int    trackW  = CX(C_TRACK1) - CX(C_TRACK0);
   int    midX    = trackX + trackW / 2;
   int    barHalf = trackW / 2 - 1;

   MakeRect(p + "z", x0 + 1, ry, pw - 2, rowH, rowBg);

   if(!g_rows[i].ok)
     {
      string gone[] = {"t", "b", "a", "m", "x", "r", "c"};
      DelCells(p, gone);
      string why = StringFormat("%s isn't at this broker (tried %s). Add %s=BROKERSYMBOL to the symbol list.",
                                g_rows[i].name, g_rows[i].tried, g_rows[i].name);
      Cell(p + "n", cx + CX(C_RANK), ty, "-", g_th.dim, why);
      Cell(p + "s", cx + CX(C_NAME), ty, g_rows[i].name, g_th.dim, why, ANCHOR_LEFT_UPPER);
      Cell(p + "v", cx + CX(C_VALUE), ty, "N/A", g_th.dim, why);
      return;
     }

   MakeRect(p + "t", trackX, by, trackW, barH, cTrack);
   Cell(p + "s", cx + CX(C_NAME), ty, g_rows[i].name, g_rows[i].primOk ? g_th.text : g_th.muted,
        SymTip(i), ANCHOR_LEFT_UPPER);
   Cell(p + "c", cx + CX(C_CASH) + CX(1.0), ty, g_rows[i].isOpen ? "\x25CF" : "\x00B7",
        g_rows[i].isOpen ? g_th.accent : g_th.dim, CashTip(i), ANCHOR_LEFT_UPPER);

   if(!g_rows[i].primOk)
     {
      string gone[] = {"b", "a"};
      DelCells(p, gone);
      string tip = g_rows[i].name + ": no data yet";
      Cell(p + "n", cx + CX(C_RANK),  ty, "-",    g_th.dim, tip);
      Cell(p + "v", cx + CX(C_VALUE), ty, "--",   g_th.dim, tip);
      Cell(p + "m", cx + CX(C_MOVE),  ty, "WAIT", g_th.dim, tip, ANCHOR_LEFT_UPPER);
      Cell(p + "x", cx + CX(C_ADX),   ty, "--",   g_th.dim, tip);
      Cell(p + "r", cx + CX(C_STR),   ty, "--",   g_th.dim, tip);
      return;
     }

   //--- rank, value and its bar
   double v   = g_rows[i].value;
   color  vc  = ScaleColor(v, InpBarFull);
   string vt  = ValueTip(i);
   Cell(p + "n", cx + CX(C_RANK),  ty, IntegerToString(k + 1), g_th.muted, "");
   Cell(p + "v", cx + CX(C_VALUE), ty, StringFormat("%+.2f", v), vc, vt);
   double frac = (InpBarFull > 0.0) ? MathAbs(v) / InpBarFull : 0.0;
   if(frac > 1.0)
      frac = 1.0;
   int len = (int)MathRound(barHalf * frac);
   if(len < 1 && MathAbs(v) > 0.0001)
      len = 1;
   if(len > 0)
      MakeRect(p + "b", (v >= 0.0) ? midX + 1 : midX - len, by, len, barH, vc);
   else
      ObjectDelete(0, p + "b");

   //--- direction and move state (CSM's right-hand columns); a flat
   //    value gets no arrow, state or stretch: its sign is noise
   int    mv   = g_rows[i].move;
   string mt   = MoveTip(i);
   bool   rdy  = (mv != MV_WAIT);
   bool   flat = (mv == MV_FLAT);
   if(flat)
      ObjectDelete(0, p + "a");
   else
      Cell(p + "a", cx + CX(C_ARROW), ty, (v >= 0.0) ? "\x2191" : "\x2193",
           (mv == MV_RANGE || !rdy) ? g_th.dim : (v >= 0.0) ? g_th.pos : g_th.neg, mt,
           ANCHOR_LEFT_UPPER, FONT_BOLD);
   Cell(p + "m", cx + CX(C_MOVE), ty, MoveName(mv), MoveColor(mv), mt, ANCHOR_LEFT_UPPER,
        (rdy && !flat) ? FONT_BOLD : FONT_MONO);
   Cell(p + "x", cx + CX(C_ADX), ty, rdy ? StringFormat("%.0f", g_rows[i].adx) : "--",
        !rdy ? g_th.dim : (!flat && g_rows[i].adx >= InpADXTrend) ? g_th.text : g_th.muted, mt);
   Cell(p + "r", cx + CX(C_STR), ty, (rdy && !flat) ? StringFormat("%+.1f", g_rows[i].stretch) : "--",
        (!rdy || flat) ? g_th.dim : (g_rows[i].stretch > InpStretchMax) ? g_th.warn
                                  : (g_rows[i].stretch < STRETCH_PULL) ? g_th.pull : g_th.text, mt);
  }
//+------------------------------------------------------------------+
