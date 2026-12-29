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
//|     PIVOT furthest daily Fibonacci pivot hit today in the row's  |
//|           direction (R1-R3 up, S1-S3 down): PivotHit in          |
//|           Include/DailyPivotHit.mqh, as CurrencyStrengthMatrix   |
//|           and FxMomentumMatrix ("--" on rows with no clear move).|
//|     TODAY cash hours only: UP when price is above the high of the|
//|           session's first 30 minutes and above the session VWAP |
//|           (tick volume, M1), DOWN when below both, a dash when  |
//|           mixed. Include/IndexCashTrend.mqh, shared with        |
//|           IndexMomentumPanel.                                    |
//|     CASH  dot while the cash session is open (exchange hours     |
//|           with DST). Information only: VALUE and MOVE run around |
//|           the clock.                                             |
//|   The VALUE and MOVE math lives in Include/IndexMomentumCore.mqh,|
//|   the index names, aliases, cash sessions and DST in             |
//|   Include/IndexSessions.mqh; both are shared with                |
//|   IndexMomentumPanel. If CSM's momentum or move-state math       |
//|   changes, port it into IndexMomentumCore.mqh.                   |
//|   All work runs on a timer, so the values don't depend on the    |
//|   chart it is attached to (Fixed mode). Object prefix IMM_.      |
//|   Design notes: docs/IndexMomentumMatrix.md.                     |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "2.13"
#property description "CurrencyStrengthMatrix for equity indices: momentum value and move state (EARLY / RUN / PULL / EXT / RANGE) per index, around the clock. Insight only."
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_type1   DRAW_NONE
#property indicator_label1  "IMM momentum"

#define PREFIX        "IMM_"
#define MAX_ROWS      20
#define LOAD_TIMEOUT  60        // s; after this, show the rows that did load (CSM's CS_LOAD_TIMEOUT)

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
// named InpSymbols until 2.11: the new name makes charts that saved the 8 load the 6 (2.12: JP225, AUS200 left out)
input string InpIndexList    = "US500,NAS100,US30,US2000,GER40,UK100"; // Indices, comma-separated (NAME=BROKERSYMBOL forces a name)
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

input group "Cash sessions (CASH dot and TODAY)"
// Exchange local time, converted to server time with each zone's DST.
// Zones: NY, LON, EU, TKY, HKG, SYD. "SRV" or no zone = server time as
// typed (no DST handling). Indices without an entry use the built-in
// session (table below), or the whole server day if unknown.
input string InpSessions = "US500=NY 09:30-16:00;NAS100=NY 09:30-16:00;US30=NY 09:30-16:00;US2000=NY 09:30-16:00;GER40=EU 09:00-17:30;UK100=LON 08:00-16:30"; // Cash sessions: NAME=ZONE HH:MM-HH:MM; ...

input group "Today (cash hours): opening range + VWAP"
input int    InpRangeMinutes = 30;          // Opening range: first N minutes of the cash session

#include <DashGrid.mqh>            // 2.13: 3x2 single-chart dashboard dock layout

input group "Display"
input ENUM_DASH_SLOT   InpDashSlot    = DASH_OFF;            // Dashboard slot (0 = standalone)
input ENUM_BASE_CORNER InpPanelCorner = CORNER_RIGHT_UPPER; // Panel corner (2.11: top-right)
input int    InpX            = 10;          // Distance from the left / right edge (px)
input int    InpY            = 22;          // Distance from the top / bottom edge (px)
input int    InpFontSize     = 9;           // Font size
input int    InpRowHeight    = 0;           // Row height in px (0 = from the font)
input ENUM_IMM_SCHEME InpScheme = IMM_DARK; // Colours
input ENUM_IMM_SORT InpSortMode = IMM_SORT_VALUE; // Row order
input double InpBarFull      = 2.0;         // Bar and colour full at this value (+/-)
input ENUM_TIMEFRAMES InpOpenTF = PERIOD_M5; // Click an index: chart timeframe
input string InpOpenTemplate = "regular index template (clean)"; // Click an index: template for new charts ("" = none)
input int    InpRefreshSec   = 5;           // Refresh every N seconds

input group "Debug"
input bool   InpDebugLog     = false;       // Experts log: one line per index per new primary bar

#include <IndexMomentumCore.mqh>   // momentum and move state, shared with IndexMomentumPanel
#include <IndexSessions.mqh>       // index names, aliases, cash sessions and DST, shared too
#include <IndexCashTrend.mqh>      // cash-hours trend side (TODAY), shared with IndexMomentumPanel
#include <DailyPivotHit.mqh>       // today's pivot level, shared with CSM's rule and FxMomentumMatrix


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
   IXS_Session ss;        // cash session (IndexSessions.mqh)
   IMC_State m;           // momentum and move state (IndexMomentumCore.mqh)
   ICT_State ct;          // cash-hours trend side, TODAY (IndexCashTrend.mqh)
   int      pivDir;        // direction the pivots were taken in: +1 R levels, -1 S levels
   int      pivLevel;      // furthest R (up) / S (down) level hit today: 1..3, 0 = none, -1 = D1 data loading
   double   pivPP;         // today's pivot point
   double   pivLv[3];      // R1..R3 (up) or S1..S3 (down)
   double   pivExt;        // today's high (up) or low (down)
   datetime dbgBar;        // last primary bar written to the debug log
  };

struct ImmTheme
  {
   color bg, text, muted, dim, pos, neg, neutral, warn, accent, early, run, pull, range, piv2;
  };

IdxRow   g_rows[];
int      g_n         = 0;
int      g_order[];
double   g_buf[];
double   g_chartVal  = EMPTY_VALUE;
bool     g_loading   = true;
bool     g_everLoaded = false;
int      g_found     = 0;       // indices found at this broker
int      g_ready     = 0;       // ... with momentum on every timeframe in use
int      g_tick      = 0;
datetime g_initTime  = 0;
string   g_lastDrawSig = "";
ImmTheme g_th;
string   g_bkName[];            // broker symbols, for the name scan at start-up
string   g_bkUpper[];
string   g_tipValue, g_tipMove, g_tipAdx, g_tipStr, g_tipPiv, g_tipToday, g_tipCash;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, PREFIX);
   if(InpDashSlot != DASH_OFF)
      DashInitChart(InpDashSlot);
   else
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   SetIndexBuffer(0, g_buf, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_NONE);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   IndicatorSetString(INDICATOR_SHORTNAME, "IndexMomentumMatrix");

   IMC_Setup();                                 // timeframes and periods (IndexMomentumCore.mqh)
   g_initTime = TimeLocal();
   g_loading  = true;
   g_everLoaded = false;
   g_lastDrawSig = "";
   g_tick = (InpDashSlot != DASH_OFF) ? (InpDashSlot % 5) : 0;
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
      IMC_Release(g_rows[i].m);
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
   // 1-second resize watchdog in dock mode so all 6 tiles stay aligned
   if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
      DrawPanel();
   // every second while data loads in standalone (every 3 s when docked), then every InpRefreshSec
   bool loadDue = g_loading && (InpDashSlot == DASH_OFF || g_tick >= 2);
   if(++g_tick >= MathMax(1, InpRefreshSec) || loadDue)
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
      g_lastDrawSig = "";
      DrawPanel();
      return;
     }
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      g_lastMx = (int)lparam;
      g_lastMy = (int)dparam;
      return;
     }
   if(id == CHARTEVENT_MOUSE_WHEEL && InpDashSlot != DASH_OFF && g_scrollOn)
     {
      int mx = 0, my = 0;
      DashWheelXY(lparam, g_lastMx, g_lastMy, mx, my);
      if(DashHitTile(mx, my, g_dtx, g_dty, g_dtw, g_dth))
        {
         int f = MathMax(0, MathMin(g_n - g_visible, g_first + ((dparam > 0) ? -2 : 2)));
         if(f != g_first)
           {
            g_first = f;
            g_lastDrawSig = "";
            DrawPanel();
           }
        }
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(InpDashSlot != DASH_OFF)
        {
         if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
            DrawPanel();
         return;
        }
      if(InpPanelCorner != CORNER_LEFT_UPPER)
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
   int ordIdx = g_first + k;
   if(k < 0 || ordIdx < 0 || ordIdx >= ArraySize(g_order) || ordIdx >= g_n)
      return;
   int i = g_order[ordIdx];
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
      UpdateSession(g_rows[i].ss, g_rows[i].sym);
      ICT_Update(g_rows[i].ct, g_rows[i].sym, g_rows[i].ss);
      IMC_CalcMomentum(g_rows[i].m, g_rows[i].sym);
      IMC_CalcMove(g_rows[i].m, g_rows[i].sym);
      if(g_rows[i].m.primOk && (!g_useMTF || g_rows[i].m.confOk))
         g_ready++;
      // today's pivot level in VALUE's direction (FxMomentumMatrix's rule)
      g_rows[i].pivDir = (g_rows[i].m.value >= 0.0) ? 1 : -1;
      if(!g_rows[i].m.primOk ||
         !PivotHit(g_rows[i].sym, g_rows[i].pivDir, g_rows[i].pivLevel, g_rows[i].pivPP, g_rows[i].pivLv, g_rows[i].pivExt))
         g_rows[i].pivLevel = -1;
     }
   bool complete = (g_ready >= g_found);
   bool timedOut = (TimeLocal() - g_initTime >= LOAD_TIMEOUT);
   if(!g_everLoaded)
     {
      g_loading = (g_found > 0 && (g_ready == 0 || (!complete && !timedOut)));
      if(!g_loading)
         g_everLoaded = true;
     }
   else
      g_loading = false;

   if(InpDebugLog && !g_loading)
      for(int i = 0; i < g_n; i++)
        {
         if(!g_rows[i].ok || !g_rows[i].m.primOk)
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
int SymDigits(const string sym)
  {
   return((int)SymbolInfoInteger(sym, SYMBOL_DIGITS));
  }

//+------------------------------------------------------------------+
//| Symbols                                                           |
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
   r.ok = false;
   IXS_ResetSession(r.ss);
   IMC_Reset(r.m);
   ICT_Reset(r.ct);
   r.pivDir = 1; r.pivLevel = -1; r.pivPP = 0.0; r.pivExt = 0.0;
   ArrayInitialize(r.pivLv, 0.0);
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
//| InpIndexList -> rows (InpSymbols until 2.11).                    |
//+------------------------------------------------------------------+
void ParseSymbols()
  {
   string names[], forced[];
   int n = 0;
   string parts[];
   int np = StringSplit(InpIndexList, ',', parts);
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
//| Indicator handles per index (IMC_CreateHandles).                  |
//+------------------------------------------------------------------+
void CreateHandles()
  {
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
         continue;
      if(!IMC_CreateHandles(g_rows[i].m, g_rows[i].sym))
         PrintFormat("IMM: indicator handles for %s could not all be created (error %d)", g_rows[i].sym, GetLastError());
      double tmp[];
      CopyClose(g_rows[i].sym, PERIOD_D1, 0, 2, tmp);   // start the D1 download for the pivots
     }
  }

//+------------------------------------------------------------------+
//| Sessions (CASH dot and TODAY)                                     |
//+------------------------------------------------------------------+
//| Built-in session first, then InpSessions entries override it.     |
//+------------------------------------------------------------------+
void ParseSessions()
  {
   for(int i = 0; i < g_n; i++)
      if(g_rows[i].known >= 0)
         ParseSessSpec(g_kSess[g_rows[i].known], g_rows[i].ss);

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
      if(!ParseSessSpec(StringSubstr(t, eq + 1), g_rows[i].ss))
         PrintFormat("IMM: session \"%s\" for %s can't be read: use e.g. EU 09:00-17:30 (zones NY LON EU TKY HKG SYD SRV)",
                     Trim(StringSubstr(t, eq + 1)), g_rows[i].name);
     }

   for(int i = 0; i < g_n; i++)
      if(!g_rows[i].ss.hasSess)
        {
         g_rows[i].ss.zone     = Z_SRV;
         g_rows[i].ss.openMin  = 0;
         g_rows[i].ss.closeMin = 1440;
         PrintFormat("IMM: no cash session known for %s: using the whole server day. Add %s=ZONE HH:MM-HH:MM to the sessions input.",
                     g_rows[i].name, g_rows[i].name);
        }
  }
//+------------------------------------------------------------------+
void LogSetup()
  {
   PrintFormat("IMM: momentum on %s%s, %d-bar log return / ATR(%d), EMA(%d) over bars; move state on %s",
               IMC_TFLabel(), g_chartTF ? " (chart timeframe)" : "", g_roc, g_atrN, g_smooth, IMC_TFName(g_tfPrim));
   PrintFormat("IMM: TODAY in cash hours from the first %d minutes' range and the session VWAP (M1, tick volume)",
               ICT_RangeMin());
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
      SessionOn(g_rows[i].ss, today, o, c);
      PrintFormat("IMM: %s -> %s, cash session %s = server %s-%s on %s",
                  g_rows[i].name, g_rows[i].sym, SessText(g_rows[i].ss),
                  TimeToString(o, TIME_MINUTES), TimeToString(c, TIME_MINUTES),
                  TimeToString(today, TIME_DATE));
     }
  }

//+------------------------------------------------------------------+
//| InpDebugLog: enough to check the unsmoothed value by hand:        |
//| ln(close / close N bars ago) / ((ATR / close) * sqrt(N)).         |
//+------------------------------------------------------------------+
void DebugLine(const IdxRow &r)
  {
   int dg = SymDigits(r.sym);
   string conf = (g_useMTF && r.m.confOk) ? StringFormat(", %s %+.2f", IMC_TFName(g_tfConf), r.m.vConf) : "";
   PrintFormat("IMM dbg %s (%s) %s: close %s, %d bars ago %s, ln return %+.3f%%, ATR(%d) %s = %.3f%% of price -> raw %+.2f | smoothed %s %+.2f%s -> VALUE %+.2f | ADX %.1f%s, +DI %.1f, -DI %.1f, EMA%d %s, stretch %+.2f ATR -> %s",
               r.name, r.sym, IMC_TFName(g_tfPrim),
               DoubleToString(r.m.c0, dg), g_roc, DoubleToString(r.m.cN, dg),
               (r.m.cN > 0.0 && r.m.c0 > 0.0) ? 100.0 * MathLog(r.m.c0 / r.m.cN) : 0.0,
               g_atrN, DoubleToString(r.m.atr0, dg), (r.m.c0 > 0.0) ? 100.0 * r.m.atr0 / r.m.c0 : 0.0,
               r.m.rawPrim, IMC_TFName(g_tfPrim), r.m.vPrim, conf, r.m.value,
               r.m.adx, r.m.adxRising ? " rising" : "", r.m.pdi, r.m.ndi, InpExtEMA, DoubleToString(r.m.ema, dg),
               r.m.stretch, (r.m.move == MV_FLAT) ? "flat" : IMC_MoveName(r.m.move));
  }
//+------------------------------------------------------------------+
void UpdateChartValue()
  {
   g_chartVal = EMPTY_VALUE;
   if(!g_loading)
      for(int i = 0; i < g_n; i++)
         if(g_rows[i].ok && g_rows[i].sym == _Symbol && g_rows[i].m.primOk)
           {
            g_chartVal = g_rows[i].m.value;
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
   if(g_rows[a].m.primOk != g_rows[b].m.primOk)
      return(g_rows[a].m.primOk);
   if(!g_rows[a].m.primOk)
      return(false);
   return(g_rows[a].m.value > g_rows[b].m.value);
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
   return(IMC_TFName(tf));
  }

//+------------------------------------------------------------------+
//| Panel                                                             |
//+------------------------------------------------------------------+
#define FONT_MONO "Consolas"
#define FONT_BOLD "Consolas Bold"

//--- columns, in characters of the main font from the left text edge
//    (labels anchored left or right as noted); a row is 70 characters
//    (64 until 2.07; NOISE in 2.08, TODAY since 2.09)
#define C_RANK    2.0      // right edge
#define C_NAME    3.0      // left
#define C_VALUE  16.0      // right
#define C_TRACK0 17.5      // bar track, left edge
#define C_TRACK1 33.0      // bar track, right edge (39.0 before PIVOT, 2.07)
#define C_ARROW  34.5      // left
#define C_MOVE   36.0      // left
#define C_ADX    45.0      // right
#define C_STR    51.5      // right
#define C_PIV    53.5      // left
#define C_TODAY  59.5      // left
#define C_CASH   65.5      // left
#define W_CHARS  70.0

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
      g_th.piv2    = C'165,125,0';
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
      g_th.piv2    = C'230,200,90';                  // CSM's CLR_PIV2
     }
  }
//+------------------------------------------------------------------+
void BuildTips()
  {
   string tfs = g_useMTF
                ? StringFormat("%.0f%% %s + %.0f%% %s", g_w * 100.0, IMC_TFName(g_tfPrim),
                               (1.0 - g_w) * 100.0, IMC_TFName(g_tfConf))
                : IMC_TFName(g_tfPrim) + (g_chartTF ? " (the chart's timeframe)" : "");
   g_tipValue = StringFormat("Momentum: %d-bar log return / (ATR(%d) / price x sqrt %d), EMA(%d) over bars, %s. "
                             "+ = up, - = down: each index's own move, not ranked against the others. "
                             "Same math as CurrencyStrengthMatrix, without its z-score. Bar full at +/-%.1f.",
                             g_roc, g_atrN, g_roc, g_smooth, tfs, InpBarFull);
   g_tipMove  = IMC_StateLegend();
   g_tipAdx   = StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, IMC_TFName(g_tfPrim), InpADXTrend);
   g_tipStr   = StringFormat("Distance from EMA%d on %s in ATRs, in the move's direction", InpExtEMA, IMC_TFName(g_tfPrim));
   g_tipPiv   = StringFormat("Furthest daily Fibonacci pivot reached today in the row's direction: R1 / R2 / R3 "
                             "for indices moving up (today's high), S1 / S2 / S3 for indices moving down (today's low). "
                             "\x2014 = not even R1 / S1 yet; -- = no clear move (|VALUE| below %.1f) or daily data loading. "
                             "Same levels as DailyPivots, CurrencyStrengthMatrix and FxMomentumMatrix: "
                             "yesterday's PP +/- 0.382 / 0.618 / 1.000 x yesterday's range. Hover a row for the prices.",
                             InpMinValue);
   g_tipToday = ICT_Legend() + " \x00B7 = cash session closed. Hover a row for its range and VWAP.";
   g_tipCash  = "\x25CF = the cash session is open now (exchange hours, DST handled). "
                "Information only: VALUE and MOVE run around the clock; TODAY runs in cash hours.";
  }
//+------------------------------------------------------------------+
//--- font metrics, measured each draw so the layout fits any font
//    size and any Windows display scaling (as CurrencyStrengthMatrix)
double g_cw  = 8.0;   // char advance, main font (px)
int    g_lh  = 15;    // line height, main font (px)
int    g_lhs = 12;    // line height, small font (px)
int    g_fs  = 9;     // active main font size (pt)
int    g_fsS = 8;     // small font size (pt)
double g_cRank = C_RANK, g_cName = C_NAME, g_cValue = C_VALUE;
double g_cTrack0 = C_TRACK0, g_cTrack1 = C_TRACK1;
double g_cArrow = C_ARROW, g_cMove = C_MOVE, g_cAdx = C_ADX;
double g_cStr = C_STR, g_cPiv = C_PIV, g_cToday = C_TODAY, g_cCash = C_CASH, g_wChars = W_CHARS;
int    g_first = 0, g_visible = 0;
bool   g_scrollOn = false;
int    g_dtx = 0, g_dty = 0, g_dtw = 0, g_dth = 0;
int    g_lastMx = 0, g_lastMy = 0, g_lastCW = 0, g_lastCH = 0;

void MeasureFont(const int fs = 0)
  {
   g_fs  = (fs > 0) ? fs : InpFontSize;
   g_fsS = (g_fs <= 7) ? MathMax(6, g_fs - 1) : MathMax(7, g_fs - 2);
   uint w = 0, h = 0;
   TextSetFont(FONT_MONO, -g_fs * 10);
   if(TextGetSize("0000000000", w, h) && w > 0)
     {
      g_cw = w / 10.0;
      g_lh = (int)h;
     }
   else
     {
      double px = g_fs * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;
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
   bool isNew = (ObjectFind(0, name) < 0);
   long zo = (InpDashSlot != DASH_OFF) ? 2 : 10;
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
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ZORDER)    != zo)       ObjectSetInteger(0, name, OBJPROP_ZORDER, zo);
   if(isNew || ObjectGetString(0, name, OBJPROP_FONT)       != font)     ObjectSetString(0, name, OBJPROP_FONT, font);
   if(isNew || ObjectGetString(0, name, OBJPROP_TEXT)       != text)     ObjectSetString(0, name, OBJPROP_TEXT, text);
   if(isNew || ObjectGetString(0, name, OBJPROP_TOOLTIP)    != tipVal)   ObjectSetString(0, name, OBJPROP_TOOLTIP, tipVal);
  }
//+------------------------------------------------------------------+
void MakeRect(const string name, const int x, const int y,
              const int w, const int h, const color bg,
              const color border = clrNONE, const int zDock = 1)
  {
   bool isNew = (ObjectFind(0, name) < 0);
   int rw = MathMax(1, w), rh = MathMax(1, h);
   color bd = (border == clrNONE) ? bg : border;
   long zo = (InpDashSlot != DASH_OFF) ? zDock : 10;
   if(isNew)
     {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetString(0, name, OBJPROP_TOOLTIP, "\n");
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)  ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)  ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_XSIZE)     != rw) ObjectSetInteger(0, name, OBJPROP_XSIZE, rw);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_YSIZE)     != rh) ObjectSetInteger(0, name, OBJPROP_YSIZE, rh);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_BGCOLOR)   != bg) ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_COLOR)     != bd) ObjectSetInteger(0, name, OBJPROP_COLOR, bd);
   if(isNew || ObjectGetInteger(0, name, OBJPROP_ZORDER)    != zo) ObjectSetInteger(0, name, OBJPROP_ZORDER, zo);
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
                           SessText(g_rows[i].ss));
   if(g_rows[i].ss.sOpen > 0)
      s += StringFormat(" = server %s-%s", TimeToString(g_rows[i].ss.sOpen, TIME_MINUTES),
                        TimeToString(g_rows[i].ss.sClose, TIME_MINUTES));
   s += StringFormat(". Click to open its %s chart.", OpenTFName());
   return(s);
  }
//+------------------------------------------------------------------+
string ValueTip(const int i)
  {
   if(g_useMTF && g_rows[i].m.confOk)
      return(StringFormat("%s momentum %+.2f = %.2f x %s %+.2f + %.2f x %s %+.2f. %s",
                          g_rows[i].name, g_rows[i].m.value, g_w, IMC_TFName(g_tfPrim), g_rows[i].m.vPrim,
                          1.0 - g_w, IMC_TFName(g_tfConf), g_rows[i].m.vConf, g_tipValue));
   return(StringFormat("%s momentum %+.2f on %s. %s", g_rows[i].name, g_rows[i].m.value,
                       IMC_TFName(g_tfPrim), g_tipValue));
  }
//+------------------------------------------------------------------+
string MoveTip(const int i)
  {
   return(IMC_MoveTip(g_rows[i].m, g_rows[i].name));
  }
//+------------------------------------------------------------------+
string CashTip(const int i)
  {
   if(g_rows[i].ss.isOpen)
      return(StringFormat("Cash session open until %s server (%s left). %s",
                          TimeToString(g_rows[i].ss.sClose, TIME_MINUTES),
                          MinsText((int)(((long)g_rows[i].ss.sClose - (long)g_now + 59) / 60)), g_tipCash));
   datetime no, nc;
   if(NextSession(g_rows[i].ss, g_now, no, nc))
      return(StringFormat("Cash session closed. Next open %s server (in %s). %s", DayTime(no),
                          MinsText((int)(((long)no - (long)g_now + 59) / 60)), g_tipCash));
   return("Cash session closed. " + g_tipCash);
  }
//+------------------------------------------------------------------+
//| PIVOT cell, as FxMomentumMatrix's: R1-R3 / S1-S3 hit today,       |
//| deeper = further from the pivot point.                            |
//+------------------------------------------------------------------+
string PivotText(const int i)
  {
   if(g_rows[i].pivLevel < 0)
      return("--");
   if(g_rows[i].pivLevel == 0)
      return("\x2014");
   return(((g_rows[i].pivDir >= 0) ? "R" : "S") + (string)g_rows[i].pivLevel);
  }
//+------------------------------------------------------------------+
color PivotColor(const int level)
  {
   if(level == 1) return(g_th.pos);
   if(level == 2) return(g_th.piv2);
   if(level == 3) return(g_th.warn);
   return(g_th.dim);
  }
//+------------------------------------------------------------------+
string PivotTip(const int i)
  {
   if(g_rows[i].pivLevel < 0)
      return(g_rows[i].name + " pivots: daily data still loading");
   int    dg   = SymDigits(g_rows[i].sym);
   bool   up   = (g_rows[i].pivDir >= 0);
   string side = up ? "R" : "S";
   return(StringFormat("%s pivots: today's %s %s %s (PP %s, %s1 %s, %s2 %s, %s3 %s)", g_rows[i].name,
                       up ? "high" : "low", DoubleToString(g_rows[i].pivExt, dg),
                       (g_rows[i].pivLevel > 0) ? "hit " + side + (string)g_rows[i].pivLevel
                                                : "has not reached " + side + "1",
                       DoubleToString(g_rows[i].pivPP, dg),
                       side, DoubleToString(g_rows[i].pivLv[0], dg),
                       side, DoubleToString(g_rows[i].pivLv[1], dg),
                       side, DoubleToString(g_rows[i].pivLv[2], dg)));
  }
//+------------------------------------------------------------------+
//| TODAY cell: UP / DOWN in bold green / red when the opening range  |
//| and VWAP agree, a muted dash when mixed, "wait" during the range, |
//| a dim dot while the cash session is closed.                       |
//+------------------------------------------------------------------+
void TodayCell(const int i, string &txt, color &clr, bool &bold, double &dx)
  {
   bold = false;
   dx   = 0.0;
   switch(g_rows[i].ct.state)
     {
      case ICT_OK:
         txt  = ICT_Text(g_rows[i].ct);
         bold = (g_rows[i].ct.dir != 0);
         clr  = (g_rows[i].ct.dir > 0) ? g_th.pos : (g_rows[i].ct.dir < 0) ? g_th.neg : g_th.muted;
         dx   = bold ? 0.0 : 2.0;
         return;
      case ICT_WAIT:
         txt = "wait";
         clr = g_th.dim;
         return;
      case ICT_SHUT:
         txt = "\x00B7";
         clr = g_th.dim;
         dx  = 2.0;                             // under the middle of the header
         return;
     }
   txt = "--";
   clr = g_th.dim;
   dx  = 1.5;
  }
//+------------------------------------------------------------------+
string TodayTip(const int i)
  {
   return(ICT_Tip(g_rows[i].ct, g_rows[i].name, g_rows[i].sym));
  }
//+------------------------------------------------------------------+
void DrawPanel()
  {
   bool docked = (InpDashSlot != DASH_OFF);
   int  tx = 0, ty = 0, tw = 0, th = 0;
   int  chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int  chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(docked)
     {
      if(!DashEffectiveSize(InpDashSlot, g_lastCW, g_lastCH, chartW, chartH))
         return;
      if(!DashTileRect(InpDashSlot, chartW, chartH, tx, ty, tw, th))
         return;
     }

   // Skip redundant redraws when nothing visible changed
   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%s",
                             chartW, chartH, g_loading ? 1 : 0, g_ready, g_found,
                             g_first, TimeToString(g_now, TIME_MINUTES));
   if(!g_loading)
     {
      for(int k = 0; k < g_n; k++)
        {
         int ri = g_order[k];
         sig += StringFormat("|%d:%d:%d:%.2f:%d:%.0f:%.1f:%d:%d:%d:%d",
                             ri, g_rows[ri].ok ? 1 : 0, g_rows[ri].m.primOk ? 1 : 0,
                             g_rows[ri].m.value, g_rows[ri].m.move,
                             g_rows[ri].m.adx, g_rows[ri].m.stretch, g_rows[ri].pivLevel,
                             g_rows[ri].ct.state, g_rows[ri].ct.dir, g_rows[ri].ss.isOpen ? 1 : 0);
        }
     }
   if(sig == g_lastDrawSig && ObjectFind(0, PREFIX + "bg") >= 0)
      return;
   g_lastDrawSig = sig;

   if(docked)
     {
      g_dtx = tx; g_dty = ty; g_dtw = tw; g_dth = th;
      g_lastCW = chartW; g_lastCH = chartH;
      g_cRank = 1.6; g_cName = 2.4; g_cValue = 14.6;
      g_cTrack0 = 15.6; g_cTrack1 = 25.4;
      g_cArrow = 26.4; g_cMove = 27.8; g_cAdx = 36.2;
      g_cStr = 42.2; g_cPiv = 44.2; g_cToday = 49.8; g_cCash = 55.6; g_wChars = 60.0;
      int fitFs = DashFitFont(InpFontSize, tw - 12, g_wChars, FONT_MONO, 6);
      MeasureFont(fitFs);
     }
   else
     {
      g_cRank = C_RANK; g_cName = C_NAME; g_cValue = C_VALUE;
      g_cTrack0 = C_TRACK0; g_cTrack1 = C_TRACK1;
      g_cArrow = C_ARROW; g_cMove = C_MOVE; g_cAdx = C_ADX;
      g_cStr = C_STR; g_cPiv = C_PIV; g_cToday = C_TODAY; g_cCash = C_CASH; g_wChars = W_CHARS;
      MeasureFont(InpFontSize);
     }

   bool tight = (docked && th < 250);
   int pad   = docked ? 6 : MathMax(8, CX(1.3));
   int vpad  = docked ? (tight ? 3 : 4) : MathMax(5, g_lh / 2);
   int gap   = docked ? 3 : MathMax(4, g_lh / 3);
   int colH  = g_lhs + (docked ? 3 : 4);
   int subY0 = vpad + g_lh + 1;                  // subtitle offset from the top
   int hdrH  = (docked && tight) ? (g_lh + 2 * vpad) : (subY0 + g_lhs + vpad);

   int rowH  = (InpRowHeight > 0 && !docked) ? InpRowHeight : g_lh + MathMax(2, g_lh / 4);
   if(docked && !g_loading)
     {
      int avail = MathMax(g_lh + 2, th - (hdrH + gap + colH + 4));
      int fitR  = MathMax(g_lh + 2, MathMin(g_lh + 6, avail / MathMax(1, g_n)));
      rowH      = fitR;
      g_visible = MathMin(g_n, MathMax(1, avail / rowH));
      g_scrollOn = (g_visible < g_n);
      g_first    = g_scrollOn ? MathMax(0, MathMin(g_first, g_n - g_visible)) : 0;
     }
   else
     {
      g_visible  = g_n;
      g_scrollOn = false;
      g_first    = 0;
     }

   int pw = docked ? tw : (pad * 2 + CX(g_wChars));
   int ph = docked ? th : (g_loading ? hdrH + gap + g_lh + pad
                                     : hdrH + gap + colH + g_n * rowH + pad / 2 + 2);

   int x0 = docked ? tx : InpX;
   int y0 = docked ? ty : InpY;
   if(!docked)
     {
      if(InpPanelCorner == CORNER_RIGHT_UPPER || InpPanelCorner == CORNER_RIGHT_LOWER)
         x0 = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS) - pw - InpX;
      if(InpPanelCorner == CORNER_LEFT_LOWER || InpPanelCorner == CORNER_RIGHT_LOWER)
         y0 = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0) - ph - InpY;
      if(x0 < 0) x0 = 0;
      if(y0 < 0) y0 = 0;
     }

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
   MakeRect(PREFIX + "bg", x0, y0, pw, ph, cBg, cBorder, 0);

   //--- header ------------------------------------------------------
   int cx    = x0 + pad;
   int right = docked ? (x0 + pw - pad) : (cx + CX(g_wChars));
   MakeRect(PREFIX + "h_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead, clrNONE, 1);
   MakeRect(PREFIX + "h_acc",   x0 + 1, y0 + 1, 3,      hdrH - 1, g_th.accent, clrNONE, 1);
   MakeLabel(PREFIX + "h_title", cx, y0 + vpad, "INDEX MOMENTUM", g_th.text, g_fs, FONT_BOLD,
             ANCHOR_LEFT_UPPER, "IndexMomentumMatrix: where the momentum is, per equity index. Insight only.");
   bool allReady = (g_found > 0 && g_ready == g_found);
   if(docked && tight)
     {
      string subShort = StringFormat("%s \x00B7 %s %s  %d/%d", IMC_TFLabel(), GmtText(),
                                     TimeToString(g_now, TIME_MINUTES), g_ready, g_found);
      ObjectDelete(0, PREFIX + "h_sub");
      MakeLabel(PREFIX + "h_cnt", right, y0 + vpad + (g_lh - g_lhs) / 2, subShort,
                allReady ? g_th.muted : g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                "Timeframes, server clock and ready indices");
     }
   else
     {
      MakeLabel(PREFIX + "h_sub", cx, y0 + subY0,
                StringFormat("%s%s \x00B7 LR%d \x00B7 ATR%d \x00B7 %s %s", IMC_TFLabel(), g_chartTF ? " chart" : "",
                             g_roc, g_atrN, GmtText(), TimeToString(g_now, TIME_MINUTES)),
                g_th.muted, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                StringFormat("%s %s, %d-bar log return in ATR(%d) units. Server time and its offset from GMT.",
                             g_chartTF ? "Chart timeframe" : "Timeframes", IMC_TFLabel(), g_roc, g_atrN));
      MakeLabel(PREFIX + "h_cnt", right, y0 + subY0, StringFormat("%d/%d", g_ready, g_found),
                allReady ? Mix(g_th.pos, g_th.muted, 0.35) : g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                "Indices with data / indices found at this broker");
     }

   int y = y0 + hdrH + gap;

   //--- loading -----------------------------------------------------
   if(g_loading)
     {
      MakeLabel(PREFIX + "load", cx, y, StringFormat("loading data\x2026 %d/%d indices", g_ready, g_found),
                g_th.muted, g_fs);
      DelPrefix("r");
      DelPrefix("c_");
      ObjectDelete(0, PREFIX + "axis");
      ChartRedraw();
      return;
     }
   ObjectDelete(0, PREFIX + "load");

   //--- column headers (small font, aligned to the main-font grid) ---
   color ch = g_th.dim;
   int trackX = cx + CX(g_cTrack0);
   int trackW = CX(g_cTrack1) - CX(g_cTrack0);
   MakeLabel(PREFIX + "c_n", cx + CX(g_cRank),  y, "#",     ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             (InpSortMode == IMM_SORT_FIXED) ? "Order of the symbol list" : "Strongest up first, strongest down last");
   MakeLabel(PREFIX + "c_s", cx + CX(g_cName),  y, "INDEX", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("Click an index to open its %s chart", OpenTFName()));
   MakeLabel(PREFIX + "c_v", cx + CX(g_cValue), y, "VALUE", ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipValue);
   MakeLabel(PREFIX + "c_d", trackX,            y, docked ? "DN" : "DOWN", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipValue);
   MakeLabel(PREFIX + "c_u", trackX + trackW,   y, "UP",    ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipValue);
   MakeLabel(PREFIX + "c_m", cx + CX(g_cArrow), y, "MOVE",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipMove);
   MakeLabel(PREFIX + "c_x", cx + CX(g_cAdx),   y, "ADX",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipAdx);
   MakeLabel(PREFIX + "c_r", cx + CX(g_cStr),   y, "STR",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipStr);
   MakeLabel(PREFIX + "c_p", cx + CX(g_cPiv),   y, "PIVOT", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipPiv);
   MakeLabel(PREFIX + "c_o", cx + CX(g_cToday), y, "TODAY", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipToday);
   MakeLabel(PREFIX + "c_c", cx + CX(g_cCash),  y, "CASH",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipCash);

   //--- rows --------------------------------------------------------
   int rowsTop = y + colH;
   for(int k = 0; k < g_visible; k++)
     {
      int ordIdx = g_first + k;
      int ry = rowsTop + k * rowH;
      DrawRow(k, g_order[ordIdx], cx, ry, rowH, x0, pw, (k % 2 == 1) ? cZebra : cBg, cTrack, ordIdx + 1);
     }
   if(g_visible > 0)
      MakeRect(PREFIX + "axis", trackX + trackW / 2, rowsTop + 2, 1, g_visible * rowH - 4, cLine, clrNONE, 1);
   else
      ObjectDelete(0, PREFIX + "axis");
   for(int k = g_visible; k < MAX_ROWS; k++)
      DelPrefix("r" + IntegerToString(k) + "_");
   ChartRedraw();
  }
//+------------------------------------------------------------------+
void Cell(const string name, const int x, const int y, const string text,
          const color clr, const string tip,
          const ENUM_ANCHOR_POINT anchor = ANCHOR_RIGHT_UPPER,
          const string font = FONT_MONO)
  {
   MakeLabel(name, x, y, text, clr, g_fs, font, anchor, tip);
  }
//+------------------------------------------------------------------+
//| Cells: z background (click target), n rank, s name, v value,      |
//| t track, b bar, a arrow, m move, x ADX, r stretch, p pivot,       |
//| o today, c cash.                                                  |
//+------------------------------------------------------------------+
void DrawRow(const int k, const int i, const int cx, const int ry, const int rowH,
             const int x0, const int pw, const color rowBg, const color cTrack, const int rankNum = 0)
  {
   string p       = PREFIX + "r" + IntegerToString(k) + "_";
   int    ty      = ry + (rowH - g_lh) / 2;
   int    barH    = MathMax(4, (g_lh * 11) / 20);
   int    by      = ry + (rowH - barH) / 2;
   int    trackX  = cx + CX(g_cTrack0);
   int    trackW  = CX(g_cTrack1) - CX(g_cTrack0);
   int    midX    = trackX + trackW / 2;
   int    barHalf = trackW / 2 - 1;

   MakeRect(p + "z", x0 + 1, ry, pw - 2, rowH, rowBg, clrNONE, 1);

   if(!g_rows[i].ok)
     {
      string gone[] = {"t", "b", "a", "m", "x", "r", "p", "o", "c"};
      DelCells(p, gone);
      string why = StringFormat("%s isn't at this broker (tried %s). Add %s=BROKERSYMBOL to the symbol list.",
                                g_rows[i].name, g_rows[i].tried, g_rows[i].name);
      Cell(p + "n", cx + CX(g_cRank), ty, "-", g_th.dim, why);
      Cell(p + "s", cx + CX(g_cName), ty, g_rows[i].name, g_th.dim, why, ANCHOR_LEFT_UPPER);
      Cell(p + "v", cx + CX(g_cValue), ty, "N/A", g_th.dim, why);
      return;
     }

   MakeRect(p + "t", trackX, by, trackW, barH, cTrack, clrNONE, 1);
   Cell(p + "s", cx + CX(g_cName), ty, g_rows[i].name, g_rows[i].m.primOk ? g_th.text : g_th.muted,
        SymTip(i), ANCHOR_LEFT_UPPER);
   Cell(p + "c", cx + CX(g_cCash) + CX(1.0), ty, g_rows[i].ss.isOpen ? "\x25CF" : "\x00B7",
        g_rows[i].ss.isOpen ? g_th.accent : g_th.dim, CashTip(i), ANCHOR_LEFT_UPPER);

   //--- TODAY: cash hours only, independent of the momentum data
   string tt;
   color  tc;
   bool   tb;
   double tdx;
   TodayCell(i, tt, tc, tb, tdx);
   Cell(p + "o", cx + CX(g_cToday + tdx), ty, tt, tc, TodayTip(i), ANCHOR_LEFT_UPPER, tb ? FONT_BOLD : FONT_MONO);

   if(!g_rows[i].m.primOk)
     {
      string gone[] = {"b", "a"};
      DelCells(p, gone);
      string tip = g_rows[i].name + ": no data yet";
      Cell(p + "n", cx + CX(g_cRank),  ty, "-",    g_th.dim, tip);
      Cell(p + "v", cx + CX(g_cValue), ty, "--",   g_th.dim, tip);
      Cell(p + "m", cx + CX(g_cMove),  ty, "WAIT", g_th.dim, tip, ANCHOR_LEFT_UPPER);
      Cell(p + "x", cx + CX(g_cAdx),   ty, "--",   g_th.dim, tip);
      Cell(p + "r", cx + CX(g_cStr),   ty, "--",   g_th.dim, tip);
      Cell(p + "p", cx + CX(g_cPiv),   ty, "--",   g_th.dim, tip, ANCHOR_LEFT_UPPER);
      return;
     }

   //--- rank, value and its bar
   double v   = g_rows[i].m.value;
   color  vc  = ScaleColor(v, InpBarFull);
   string vt  = ValueTip(i);
   Cell(p + "n", cx + CX(g_cRank),  ty, IntegerToString(rankNum > 0 ? rankNum : (k + 1)), g_th.muted, "");
   Cell(p + "v", cx + CX(g_cValue), ty, StringFormat("%+.2f", v), vc, vt);
   double frac = (InpBarFull > 0.0) ? MathAbs(v) / InpBarFull : 0.0;
   if(frac > 1.0)
      frac = 1.0;
   int len = (int)MathRound(barHalf * frac);
   if(len < 1 && MathAbs(v) > 0.0001)
      len = 1;
   if(len > 0)
      MakeRect(p + "b", (v >= 0.0) ? midX + 1 : midX - len, by, len, barH, vc, clrNONE, 1);
   else
      ObjectDelete(0, p + "b");

   //--- direction and move state (CSM's right-hand columns); a flat
   //    value gets no arrow, state or stretch: its sign is noise
   int    mv   = g_rows[i].m.move;
   string mt   = MoveTip(i);
   bool   rdy  = (mv != MV_WAIT);
   bool   flat = (mv == MV_FLAT);
   if(flat)
      ObjectDelete(0, p + "a");
   else
      Cell(p + "a", cx + CX(g_cArrow), ty, (v >= 0.0) ? "\x2191" : "\x2193",
           (mv == MV_RANGE || !rdy) ? g_th.dim : (v >= 0.0) ? g_th.pos : g_th.neg, mt,
           ANCHOR_LEFT_UPPER, FONT_BOLD);
   Cell(p + "m", cx + CX(g_cMove), ty, IMC_MoveName(mv), MoveColor(mv), mt, ANCHOR_LEFT_UPPER,
        (rdy && !flat) ? FONT_BOLD : FONT_MONO);
   Cell(p + "x", cx + CX(g_cAdx), ty, rdy ? StringFormat("%.0f", g_rows[i].m.adx) : "--",
        !rdy ? g_th.dim : (!flat && g_rows[i].m.adx >= InpADXTrend) ? g_th.text : g_th.muted, mt);
   Cell(p + "r", cx + CX(g_cStr), ty, (rdy && !flat) ? StringFormat("%+.1f", g_rows[i].m.stretch) : "--",
        (!rdy || flat) ? g_th.dim : (g_rows[i].m.stretch > InpStretchMax) ? g_th.warn
                                  : (g_rows[i].m.stretch < IMC_STRETCH_PULL) ? g_th.pull : g_th.text, mt);

   //--- furthest daily pivot hit today in the row's direction; none
   //    for a flat row, whose direction is noise
   if(flat)
      Cell(p + "p", cx + CX(g_cPiv), ty, "--", g_th.dim, mt, ANCHOR_LEFT_UPPER);
   else
      Cell(p + "p", cx + CX(g_cPiv), ty, PivotText(i), PivotColor(g_rows[i].pivLevel), PivotTip(i),
           ANCHOR_LEFT_UPPER, (g_rows[i].pivLevel > 0) ? FONT_BOLD : FONT_MONO);
  }
//+------------------------------------------------------------------+
