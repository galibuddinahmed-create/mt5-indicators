//+------------------------------------------------------------------+
//|                                           FxMomentumMatrix.mqh    |
//|   FX Momentum Matrix: IndexMomentumMatrix for FX pairs. Body of   |
//|   FxMomentumMatrix_H1.mq5 and (since 1.08) FxMomentumMatrix_HTF   |
//|   .mq5, which hold the inputs. (1.00-1.05 also had an M30         |
//|   version, removed in 1.06.)                                      |
//|                                                                   |
//|   Per pair: VALUE (momentum) and MOVE (move state) from           |
//|   Include/IndexMomentumCore.mqh, the same math as IMM: each pair's|
//|   own move, + up and - down, no z-score (CurrencyStrengthMatrix   |
//|   is the currency-strength view). The panel splits the pairs:     |
//|     UPTRENDS       VALUE >= +InpMinValue, strongest first         |
//|     DOWNTRENDS     VALUE <= -InpMinValue, strongest down first    |
//|     NO CLEAR MOVE  the rest, as a count; the tooltip lists them   |
//|   PIVOT is the furthest daily Fibonacci pivot hit today in the    |
//|   row's direction (R1-R3 up, S1-S3 down): PivotHit in             |
//|   Include/DailyPivotHit.mqh (CSM's PairPivotHit, DailyPivots'     |
//|   levels), shared with FxMomentumPanel. Only with FMM_PIVOT true  |
//|   (the H1 version; the HTF version has no PIVOT since 1.10).      |
//|   Insight only: no signals, alerts or trades.                     |
//|   Since 1.07 the sections are published as terminal global        |
//|   variables <PREFIX>L_<PAIR> (+1 UPTRENDS, -1 DOWNTRENDS, 0 not   |
//|   listed) and <PREFIX>L_TIME, read by SmaEngulfScanner.           |
//|                                                                   |
//|   The including file defines FMM_VERSION ("H1" / "HTF"), PREFIX   |
//|   ("FMMH1_" / "FMMHTF_"), FMM_TEST_NOTE (what the version's test  |
//|   showed, for the title tooltip), FMM_PIVOT (true = PIVOT column),|
//|   ENUM_FMM_SCHEME, InpTFMode (IMM_TF_FIXED) and these             |
//|   inputs: InpSymbols, InpExtraPairs (1.12: the SGD pairs and gold |
//|   after the list; 1.15: XAGUSD too; 1.16: USDMXN, EURMXN),        |
//|   InpSymbolSuffix, the                                            |
//|   momentum and move-                                              |
//|   state inputs IndexMomentumCore.mqh reads, InpCorner, InpX, InpY,|
//|   InpFontSize, InpRowHeight, InpScheme, InpBarFull, InpOpenTF,    |
//|   InpOpenTemplate, InpRefreshSec, InpDebugLog. It includes        |
//|   IndexMomentumCore.mqh, IndexSessions.mqh (string helpers and    |
//|   the server's GMT offset) and DailyPivotHit.mqh before this file;|
//|   naming all four in the .mq5 lets deploy.ps1 see that it uses    |
//|   them.                                                           |
//|   Design notes: docs/FxMomentumMatrix.md.                         |
//+------------------------------------------------------------------+
#define MAX_ROWS      48        // 40 until 1.12; the 28 + 14 extra pairs were 42 in 1.13, + 10 38 in 1.14, + 11 39 in 1.15, + 13 41 since 1.16
#define MAX_DISP      52        // list items: every pair, two section titles, "none" for an empty section
#define LOAD_TIMEOUT  60        // s; after this, show the rows that did load (IMM's)
#define CLOSE_SECONDS 5         // recalc every second in the first N seconds of each minute (1.11)
#define MIN_VISIBLE   4         // a scrolling list never shows fewer items than this

//--- list items under the column headers
#define ITEM_ROW  0             // a pair
#define ITEM_NONE 1             // "none" in an empty section
#define ITEM_UPT  2             // UPTRENDS title
#define ITEM_DNT  3             // DOWNTRENDS title

//--- sections
#define SEC_UP    0
#define SEC_DOWN  1
#define SEC_FLAT  2             // |VALUE| below InpMinValue
#define SEC_NONE  3             // not found at this broker, or no data yet

//--- one pair
struct FxRow
  {
   string    name;          // as typed in the pair list, upper case (shown on the panel)
   string    forced;        // broker symbol forced with NAME=SYMBOL
   string    sym;           // broker symbol in use
   string    tried;         // names tried when it wasn't found
   bool      ok;            // found at this broker
   IMC_State m;             // momentum and move state (IndexMomentumCore.mqh)
   datetime  dbgBar;        // last primary bar written to the debug log
   int       pivDir;        // direction the pivots were taken in: +1 R levels, -1 S levels
   int       pivLevel;      // furthest R (up) / S (down) level hit today: 1..3, 0 = none, -1 = D1 data loading
   double    pivPP;         // today's pivot point
   double    pivLv[3];      // R1..R3 (up) or S1..S3 (down)
   double    pivExt;        // today's high (up) or low (down)
  };

struct FmmTheme
  {
   color bg, text, muted, dim, pos, neg, neutral, warn, accent, early, run, pull, range, piv2;
  };

FxRow    g_rows[];
int      g_n         = 0;
int      g_up[];                // row indices of each section, in display order
int      g_dn[];
int      g_nUp       = 0;
int      g_nDn       = 0;
int      g_nFlat     = 0;
int      g_nNone     = 0;
int      g_disp[];              // display slot -> row index, -1 = a title or "none"
int      g_nDisp     = 0;
int      g_itemKind[];          // the list: ITEM_* per item
int      g_itemRow[];           // ... row index of an ITEM_ROW, else -1
int      g_itemRank[];          // ... rank within its section
int      g_nItems    = 0;
int      g_first     = 0;       // first item shown when the list scrolls
int      g_visible   = 0;       // items shown
bool     g_scrollOn  = false;   // the panel would run past the chart's bottom: the list scrolls
int      g_thumbY    = 0;
int      g_px1 = 0, g_py1 = 0, g_px2 = 0, g_py2 = 0;   // panel box, for the mouse
bool     g_hover     = false;   // mouse over a scrolling panel (chart scrolling paused)
long     g_origMouseScroll, g_origKeyboard, g_origMouseMove, g_origWheel;
bool     g_origSaved = false;
int      g_lastMx = 0, g_lastMy = 0, g_lastCW = 0, g_lastCH = 0;
bool     g_loading   = true;
bool     g_everLoaded = false;
int      g_found     = 0;       // pairs found at this broker
int      g_ready     = 0;       // ... with momentum on every timeframe in use
int      g_tick      = 0;
datetime g_initTime  = 0;
string   g_lastDrawSig = "";
FmmTheme g_th;
string   g_bkName[];            // broker symbols, for the name scan at start-up
string   g_bkUpper[];
string   g_tipValue, g_tipMove, g_tipAdx, g_tipStr, g_tipUp, g_tipDn, g_tipPiv;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, PREFIX);
   IndicatorSetString(INDICATOR_SHORTNAME, "FxMomentumMatrix " + FMM_VERSION);

   // mouse events for wheel scrolling (TrendPatternScanner's way); chart
   // scrolling is paused only while the mouse is over a scrolling panel
   if(InpDashSlot != DASH_OFF)
     {
      g_origSaved = false;
      DashInitChart(InpDashSlot);
     }
   else
     {
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
      g_origMouseScroll = ChartGetInteger(0, CHART_MOUSE_SCROLL);
      g_origKeyboard    = ChartGetInteger(0, CHART_KEYBOARD_CONTROL);
      g_origMouseMove   = ChartGetInteger(0, CHART_EVENT_MOUSE_MOVE);
      g_origWheel       = ChartGetInteger(0, CHART_EVENT_MOUSE_WHEEL);
      g_origSaved       = true;
      ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, true);
      ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, true);
     }

   IMC_Setup();                                 // timeframes and periods (IndexMomentumCore.mqh)
   g_initTime = TimeLocal();
   g_loading  = true;
   g_everLoaded = false;
   g_lastDrawSig = "";
   g_tick = (InpDashSlot != DASH_OFF) ? (InpDashSlot % 5) : 0;
   ArrayResize(g_disp, MAX_DISP);
   SetTheme();
   BuildTips();

   g_now = TimeTradeServer();
   UpdateServerOffset();
   LoadBrokerSymbols();
   ParseSymbols();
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
   if(g_origSaved)
     {
      ChartSetInteger(0, CHART_MOUSE_SCROLL, g_origMouseScroll);
      ChartSetInteger(0, CHART_KEYBOARD_CONTROL, g_origKeyboard);
      ChartSetInteger(0, CHART_EVENT_MOUSE_MOVE, g_origMouseMove);
      ChartSetInteger(0, CHART_EVENT_MOUSE_WHEEL, g_origWheel);
     }
   GlobalVariablesDeleteAll(PREFIX + "L_");
   ObjectsDeleteAll(0, PREFIX);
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
void OnTimer()
  {
   // 1-second resize watchdog in dock mode so all 6 tiles stay aligned
   if(DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
      DrawPanel();
   // every second while data loads in standalone (every 3 s when docked);
   // in dock mode keep the staggered refresh cadence so the shared chart thread stays smooth
   bool closePoll = (InpDashSlot == DASH_OFF) && CloseSeconds();
   bool loadDue   = g_loading && (InpDashSlot == DASH_OFF || g_tick >= 2);
   if(++g_tick >= MathMax(1, InpRefreshSec) || loadDue || closePoll)
      Recalc();
  }

//+------------------------------------------------------------------+
//| The first CLOSE_SECONDS of a minute, server time, when candles     |
//| close (1.11).                                                     |
//+------------------------------------------------------------------+
bool CloseSeconds()
  {
   MqlDateTime t;
   TimeToStruct(TimeTradeServer(), t);
   return(t.sec < CLOSE_SECONDS);
  }
//+------------------------------------------------------------------+
//| Row objects are named <PREFIX>r<display slot>_<cell>; the         |
//| scrollbar's <PREFIX>sb_up / sb_dn / sb_tr / sb_th.                |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_MOUSE_MOVE)
     {
      g_lastMx = (int)lparam;
      g_lastMy = (int)dparam;
      if(InpDashSlot == DASH_OFF)
        {
         bool over = g_scrollOn && InPanel(g_lastMx, g_lastMy);
         if(over != g_hover)
           {
            g_hover = over;
            ChartSetInteger(0, CHART_MOUSE_SCROLL, over ? false : (bool)g_origMouseScroll);
            ChartSetInteger(0, CHART_KEYBOARD_CONTROL, over ? false : (bool)g_origKeyboard);
           }
        }
      return;
     }
   if(id == CHARTEVENT_MOUSE_WHEEL)
     {
      int x = 0, y = 0;
      DashWheelXY(lparam, g_lastMx, g_lastMy, x, y);
      if(g_scrollOn && InPanel(x, y))
         ScrollBy((dparam > 0) ? -3 : 3);
      return;
     }
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == PREFIX + "bg")
     {
      g_lastDrawSig = "";
      DrawPanel();
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(InpDashSlot != DASH_OFF)
        {
         if(!DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
            return;
        }
      DrawPanel();                // keep it in its corner and fitted to the chart's height
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return;

   if(sparam == PREFIX + "sb_up" || sparam == PREFIX + "sb_dn")
     {
      ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
      ScrollBy((sparam == PREFIX + "sb_up") ? -1 : 1);
      return;
     }
   if(sparam == PREFIX + "sb_tr")
     {
      int page = MathMax(1, g_visible - 1);
      ScrollBy(((int)dparam < g_thumbY) ? -page : page);
      return;
     }

   string head = PREFIX + "r";
   if(StringFind(sparam, head) != 0)
      return;
   int us = StringFind(sparam, "_", StringLen(head));
   if(us <= StringLen(head))
      return;
   int k = (int)StringToInteger(StringSubstr(sparam, StringLen(head), us - StringLen(head)));
   if(k < 0 || k >= g_nDisp)
      return;
   int i = g_disp[k];
   if(i >= 0 && g_rows[i].ok)
      OpenChart(g_rows[i].sym);
  }
//+------------------------------------------------------------------+
//| Nothing is shown until every pair found has momentum on every     |
//| timeframe in use, or LOAD_TIMEOUT has passed (as IMM and CSM).    |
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
      IMC_CalcMomentum(g_rows[i].m, g_rows[i].sym);
      IMC_CalcMove(g_rows[i].m, g_rows[i].sym);
      if(g_rows[i].m.primOk && (!g_useMTF || g_rows[i].m.confOk))
         g_ready++;
      if(FMM_PIVOT)
        {
         g_rows[i].pivDir = (g_rows[i].m.value >= 0.0) ? 1 : -1;
         if(!g_rows[i].m.primOk ||
            !PivotHit(g_rows[i].sym, g_rows[i].pivDir, g_rows[i].pivLevel, g_rows[i].pivPP, g_rows[i].pivLv, g_rows[i].pivExt))
            g_rows[i].pivLevel = -1;
        }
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

   BuildSections();
   PublishList();
   DrawPanel();
  }
//+------------------------------------------------------------------+
//| The sections for other indicators (SmaEngulfScanner): a temporary |
//| global variable per pair, <PREFIX>L_<PAIR> = +1 under UPTRENDS,   |
//| -1 under DOWNTRENDS (RANGE rows included), 0 otherwise, then      |
//| <PREFIX>L_TIME = local time. Not updated while loading, so the    |
//| heartbeat goes stale.                                             |
//+------------------------------------------------------------------+
void PublishList()
  {
   if(g_loading)
      return;
   for(int i = 0; i < g_n; i++)
     {
      int s = SectionOf(i);
      string gv = PREFIX + "L_" + g_rows[i].name;
      if(!GlobalVariableCheck(gv))
         GlobalVariableTemp(gv);
      GlobalVariableSet(gv, (s == SEC_UP) ? 1.0 : ((s == SEC_DOWN) ? -1.0 : 0.0));
     }
   string hb = PREFIX + "L_TIME";
   if(!GlobalVariableCheck(hb))
      GlobalVariableTemp(hb);
   GlobalVariableSet(hb, (double)TimeLocal());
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
//| Broker symbol = base + some suffix (".a", "-ECN", "m" ...; IMM's  |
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
//| Find the broker's name for one pair: the forced name, else the    |
//| name with the suffix input, bare, then with any suffix the broker |
//| uses. Only the name found is selected in Market Watch.            |
//+------------------------------------------------------------------+
bool ResolveRow(FxRow &r)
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
      PrintFormat("FMM %s: %s found as %s but it can't be added to Market Watch (error %d)",
                  FMM_VERSION, r.name, sym, GetLastError());
      return(false);
     }
   r.sym = sym;
   return(true);
  }
//+------------------------------------------------------------------+
void InitRow(FxRow &r)
  {
   r.name = ""; r.forced = ""; r.sym = ""; r.tried = "";
   r.ok = false;
   IMC_Reset(r.m);
   r.dbgBar = 0;
   r.pivDir = 1; r.pivLevel = -1; r.pivPP = 0.0; r.pivExt = 0.0;
   ArrayInitialize(r.pivLv, 0.0);
  }
//+------------------------------------------------------------------+
//| InpSymbols -> rows; then, with InpExtraPairs (1.12), the SGD      |
//| pairs and gold (1.13 also the ZAR and MXN pairs; 1.15 XAGUSD;     |
//| 1.16 USDMXN and EURMXN again) this                                |
//| broker has (FMM_EXTRA; any it lacks are left out, not shown as    |
//| "without data"). FMM_EXTRA = CurrencyStrengthExtra's g_pairsX,    |
//| and SmaEngulfScanner's SES_EXTRA is a copy: change all three.     |
//+------------------------------------------------------------------+
#define FMM_EXTRA "AUDSGD,CHFSGD,EURSGD,GBPSGD,NZDSGD,SGDJPY,USDSGD,XAUUSD,XAUEUR,XAUAUD,XAGUSD,USDMXN,EURMXN"

void ParseSymbols()
  {
   string names[], forced[];
   bool   extra[];
   int n = 0;
   string list = InpSymbols, own[];
   int nUser = StringSplit(list, ',', own);      // entries from InpSymbols come first
   if(InpExtraPairs)
      list += "," + FMM_EXTRA;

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
      extra[n]  = (k >= nUser);                  // from FMM_EXTRA
      n++;
     }
   if(n > MAX_ROWS)
     {
      PrintFormat("FMM %s: %d pairs listed, only the first %d are used", FMM_VERSION, n, MAX_ROWS);
      n = MAX_ROWS;
     }

   string lacks = "";
   g_n = 0;
   ArrayResize(g_rows, n);
   for(int i = 0; i < n; i++)
     {
      InitRow(g_rows[g_n]);
      g_rows[g_n].name   = names[i];
      g_rows[g_n].forced = forced[i];
      g_rows[g_n].ok     = ResolveRow(g_rows[g_n]);
      if(!g_rows[g_n].ok && extra[i])
        {
         lacks += " " + names[i];
         continue;
        }
      g_n++;
     }
   ArrayResize(g_rows, g_n);
   if(lacks != "")
      PrintFormat("FMM %s: extra pairs not at this broker, left out:%s", FMM_VERSION, lacks);
  }
//+------------------------------------------------------------------+
//| Indicator handles per pair (IMC_CreateHandles).                   |
//+------------------------------------------------------------------+
void CreateHandles()
  {
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
         continue;
      if(!IMC_CreateHandles(g_rows[i].m, g_rows[i].sym))
         PrintFormat("FMM %s: indicator handles for %s could not all be created (error %d)",
                     FMM_VERSION, g_rows[i].sym, GetLastError());
      double tmp[];
      if(FMM_PIVOT)
         CopyClose(g_rows[i].sym, PERIOD_D1, 0, 2, tmp);   // start the D1 download for the pivots
     }
  }
//+------------------------------------------------------------------+
//| One line for the settings, then only the pairs worth a mention:   |
//| a different broker name, or not found.                            |
//+------------------------------------------------------------------+
void LogSetup()
  {
   PrintFormat("FMM %s: momentum on %s, %d-bar log return / ATR(%d), EMA(%d) over bars; move state on %s: "
               "gate |VALUE| %.2f, ADX >= %.0f, EARLY <= %.1f / EXT > %.1f ATR from EMA%d. Server time %s",
               FMM_VERSION, IMC_TFLabel(), g_roc, g_atrN, g_smooth, IMC_TFName(g_tfPrim),
               InpMinValue, InpADXTrend, InpStretchEarly, InpStretchMax, InpExtEMA, GmtText());
   int found = 0;
   for(int i = 0; i < g_n; i++)
     {
      if(!g_rows[i].ok)
        {
         PrintFormat("FMM %s: %s not found at this broker (tried %s). Add %s=BROKERSYMBOL to the pair list.",
                     FMM_VERSION, g_rows[i].name, g_rows[i].tried, g_rows[i].name);
         continue;
        }
      found++;
      if(g_rows[i].sym != g_rows[i].name)
         PrintFormat("FMM %s: %s -> %s", FMM_VERSION, g_rows[i].name, g_rows[i].sym);
     }
   PrintFormat("FMM %s: %d of %d pairs found", FMM_VERSION, found, g_n);
  }

//+------------------------------------------------------------------+
//| InpDebugLog: enough to check the unsmoothed value by hand:        |
//| ln(close / close N bars ago) / ((ATR / close) * sqrt(N)).         |
//+------------------------------------------------------------------+
void DebugLine(const FxRow &r)
  {
   int dg = SymDigits(r.sym);
   string conf = (g_useMTF && r.m.confOk) ? StringFormat(", %s %+.2f", IMC_TFName(g_tfConf), r.m.vConf) : "";
   PrintFormat("FMM %s dbg %s (%s) %s: close %s, %d bars ago %s, ln return %+.3f%%, ATR(%d) %s = %.3f%% of price -> raw %+.2f | smoothed %s %+.2f%s -> VALUE %+.2f | ADX %.1f%s, +DI %.1f, -DI %.1f, EMA%d %s, stretch %+.2f ATR -> %s",
               FMM_VERSION, r.name, r.sym, IMC_TFName(g_tfPrim),
               DoubleToString(r.m.c0, dg), g_roc, DoubleToString(r.m.cN, dg),
               (r.m.cN > 0.0 && r.m.c0 > 0.0) ? 100.0 * MathLog(r.m.c0 / r.m.cN) : 0.0,
               g_atrN, DoubleToString(r.m.atr0, dg), (r.m.c0 > 0.0) ? 100.0 * r.m.atr0 / r.m.c0 : 0.0,
               r.m.rawPrim, IMC_TFName(g_tfPrim), r.m.vPrim, conf, r.m.value,
               r.m.adx, r.m.adxRising ? " rising" : "", r.m.pdi, r.m.ndi, InpExtEMA, DoubleToString(r.m.ema, dg),
               r.m.stretch, (r.m.move == MV_FLAT) ? "flat" : IMC_MoveName(r.m.move));
  }

//+------------------------------------------------------------------+
//| Sections: up (strongest first), down (strongest down first), and  |
//| counts of the flat rows and the rows without data. The gate is    |
//| IndexMomentumCore's MV_FLAT rule, so a row in a section always    |
//| has an arrow and a state.                                         |
//+------------------------------------------------------------------+
int SectionOf(const int i)
  {
   if(!g_rows[i].ok || !g_rows[i].m.primOk)
      return(SEC_NONE);
   double v = g_rows[i].m.value;
   if(MathAbs(v) < InpMinValue)
      return(SEC_FLAT);
   return((v >= 0.0) ? SEC_UP : SEC_DOWN);
  }
//+------------------------------------------------------------------+
void SortByValue(int &arr[], const int n, const bool desc)
  {
   for(int a = 1; a < n; a++)
     {
      int key = arr[a];
      int j = a - 1;
      while(j >= 0 && (desc ? g_rows[key].m.value > g_rows[arr[j]].m.value
                            : g_rows[key].m.value < g_rows[arr[j]].m.value))
        {
         arr[j + 1] = arr[j];
         j--;
        }
      arr[j + 1] = key;
     }
  }
//+------------------------------------------------------------------+
void BuildSections()
  {
   ArrayResize(g_up, g_n);
   ArrayResize(g_dn, g_n);
   g_nUp = 0; g_nDn = 0; g_nFlat = 0; g_nNone = 0;
   for(int i = 0; i < g_n; i++)
     {
      int s = SectionOf(i);
      if(s == SEC_UP)
        {
         g_up[g_nUp] = i;
         g_nUp++;
        }
      else if(s == SEC_DOWN)
        {
         g_dn[g_nDn] = i;
         g_nDn++;
        }
      else if(s == SEC_FLAT)
         g_nFlat++;
      else
         g_nNone++;
     }
   SortByValue(g_up, g_nUp, true);
   SortByValue(g_dn, g_nDn, false);
   BuildItems();
  }

//+------------------------------------------------------------------+
//| Open the pair's chart (bring an open one to the front).           |
//| Same as IndexMomentumMatrix and CurrencyStrengthMatrix.           |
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
      PrintFormat("FMM %s: could not open %s chart (error %d)", FMM_VERSION, sym, GetLastError());
      return;
     }
   // new charts only: an already open chart keeps whatever is drawn on it
   string tpl = OpenTemplatePath();
   if(tpl != "" && !ChartApplyTemplate(c, tpl))
      PrintFormat("FMM %s: could not apply template %s to %s (error %d)", FMM_VERSION, tpl, sym, GetLastError());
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
//    (labels anchored left or right as noted); a row is 56 characters,
//    50 without PIVOT
#define C_RANK    2.0      // right edge
#define C_NAME    3.0      // left
#define C_VALUE  16.0      // right
#define C_TRACK0 17.5      // bar track, left edge
#define C_TRACK1 31.0      // bar track, right edge
#define C_ARROW  32.5      // left
#define C_MOVE   34.0      // left
#define C_ADX    43.0      // right
#define C_STR    49.5      // right
#define C_PIV    51.5      // left
#define W_CHARS  (FMM_PIVOT ? 56.0 : 50.0)

void SetTheme()
  {
   if(InpScheme == FMM_LIGHT)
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
      // move-state colours as in CurrencyStrengthMatrix and IMM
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
                : IMC_TFName(g_tfPrim);
   g_tipValue = StringFormat("Momentum: %d-bar log return / (ATR(%d) / price x sqrt %d), EMA(%d) over bars, %s. "
                             "+ = up, - = down: each pair's own move. IndexMomentumMatrix's math. Bar full at %.1f.",
                             g_roc, g_atrN, g_roc, g_smooth, tfs, InpBarFull);
   g_tipMove  = IMC_StateLegend();
   g_tipAdx   = StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, IMC_TFName(g_tfPrim), InpADXTrend);
   g_tipStr   = StringFormat("Distance from EMA%d on %s in ATRs, in the move's direction", InpExtEMA, IMC_TFName(g_tfPrim));
   g_tipUp    = StringFormat("Pairs with VALUE >= +%.2f, strongest first. Dimmed: RANGE (ADX < %.0f, no trend). "
                             "Click a pair to open its %s chart.", InpMinValue, InpADXTrend, OpenTFName());
   g_tipDn    = StringFormat("Pairs with VALUE <= -%.2f, strongest down first. Dimmed: RANGE (ADX < %.0f, no trend). "
                             "Click a pair to open its %s chart.", InpMinValue, InpADXTrend, OpenTFName());
   g_tipPiv   = "Furthest daily Fibonacci pivot reached today in the row's direction: R1 / R2 / R3 "
                "for UPTRENDS (today's high), S1 / S2 / S3 for DOWNTRENDS (today's low). "
                "\x2014 = not even R1 / S1 yet. Same levels as DailyPivots and CurrencyStrengthMatrix: "
                "yesterday's PP +/- 0.382 / 0.618 / 1.000 x yesterday's range. Hover a row for the prices.";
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
double g_cStr = C_STR, g_cPiv = C_PIV, g_wChars = W_CHARS;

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
   return(StringFormat("%s = %s at this broker. Click to open its %s chart.",
                       g_rows[i].name, g_rows[i].sym, OpenTFName()));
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
//| Footer tooltips: the flat pairs, strongest up first, and the ones |
//| without data.                                                     |
//+------------------------------------------------------------------+
string FlatTip()
  {
   int flat[];
   int n = 0;
   ArrayResize(flat, g_n);
   for(int i = 0; i < g_n; i++)
      if(SectionOf(i) == SEC_FLAT)
        {
         flat[n] = i;
         n++;
        }
   SortByValue(flat, n, true);
   string s = StringFormat("|VALUE| below %.2f: no clear move, so no direction or state.", InpMinValue);
   for(int k = 0; k < n; k++)
      s += StringFormat("%s %s %+.2f", (k == 0) ? "" : ",", g_rows[flat[k]].name, g_rows[flat[k]].m.value);
   return(s);
  }
//+------------------------------------------------------------------+
string NoneTip()
  {
   string gone = "", wait = "";
   for(int i = 0; i < g_n; i++)
     {
      if(SectionOf(i) != SEC_NONE)
         continue;
      if(!g_rows[i].ok)
         gone += ((gone == "") ? "" : ", ") + g_rows[i].name;
      else
         wait += ((wait == "") ? "" : ", ") + g_rows[i].name;
     }
   string s = "";
   if(gone != "")
      s += "Not at this broker: " + gone + ". Add NAME=BROKERSYMBOL to the pair list (the Experts log lists the names tried). ";
   if(wait != "")
      s += "No data yet: " + wait + ".";
   return(s);
  }
//+------------------------------------------------------------------+
//| PIVOT cell, as CurrencyStrengthMatrix's: R1-R3 / S1-S3 hit today, |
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
//| Layout, top to bottom: header, column headers, the list, the NO   |
//| CLEAR MOVE footer. The list is the UPTRENDS title, its rows, the  |
//| DOWNTRENDS title and its rows; an empty section shows a dim       |
//| "none" row so both titles always show. When the panel would run   |
//| past the chart's bottom edge, it stops there and the list scrolls |
//| (mouse wheel over the panel, or the arrows), as in                |
//| TrendPatternScanner.                                              |
//+------------------------------------------------------------------+
void MakeHeaderPill(const string bgName, const string lblName,
                    const int x, const int y, const int w, const int h,
                    const color bg, const color bd, const string text, const color tc,
                    const string tip)
  {
   bool bgNew = (ObjectFind(0, bgName) < 0);
   MakeRect(bgName, x, y, MathMax(4, w), MathMax(4, h), bg, bd, 1);
   ObjectSetString(0, bgName, OBJPROP_TOOLTIP, tip == "" ? "\n" : tip);
   if(bgNew && ObjectFind(0, lblName) >= 0)
      ObjectDelete(0, lblName);
   MakeLabel(lblName, x + w / 2, y + MathMax(0, (h - g_lhs) / 2), text, tc, g_fsS, FONT_BOLD, ANCHOR_UPPER, tip);
  }
//+------------------------------------------------------------------+
void DrawPanel()
  {
   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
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
   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s",
                             chartW, chartH, g_loading ? 1 : 0, g_ready, g_found,
                             g_first, g_nUp, g_nDn, g_nFlat, g_nNone, TimeToString(g_now, TIME_MINUTES));
   if(!g_loading)
     {
      int lim = MathMin(g_nItems, g_first + 24);
      for(int it = g_first; it < lim; it++)
        {
         int ri = g_itemRow[it];
         if(g_itemKind[it] == ITEM_ROW && ri >= 0)
            sig += StringFormat("|%d:%.2f:%d:%.0f:%.1f:%d", ri, g_rows[ri].m.value, g_rows[ri].m.move,
                                g_rows[ri].m.adx, g_rows[ri].m.stretch, g_rows[ri].pivLevel);
         else
            sig += StringFormat("|k%d", g_itemKind[it]);
        }
     }
   if(sig == g_lastDrawSig && ObjectFind(0, PREFIX + "bg") >= 0)
      return;
   g_lastDrawSig = sig;

   if(docked)
     {
      g_lastCW = chartW;
      g_lastCH = chartH;
      g_cRank = 1.8; g_cName = 2.5; g_cValue = 15.0;
      g_cTrack0 = 16.0; g_cTrack1 = 24.5;
      g_cArrow = 25.5; g_cMove = 27.0; g_cAdx = 35.5;
      g_cStr = 41.5; g_cPiv = 43.2;
      g_wChars = FMM_PIVOT ? 47.0 : 42.0;
      int fitFs = DashFitFont(InpFontSize, dtw - 12 - 18, g_wChars, FONT_MONO, 6);
      MeasureFont(fitFs);
     }
   else
     {
      g_cRank = C_RANK; g_cName = C_NAME; g_cValue = C_VALUE;
      g_cTrack0 = C_TRACK0; g_cTrack1 = C_TRACK1;
      g_cArrow = C_ARROW; g_cMove = C_MOVE; g_cAdx = C_ADX;
      g_cStr = C_STR; g_cPiv = C_PIV; g_wChars = W_CHARS;
      MeasureFont(InpFontSize);
     }

   bool tight = (docked && dth < 260);
   int pad    = docked ? 6 : MathMax(8, CX(1.3));
   int vpad   = docked ? (tight ? 3 : 4) : MathMax(5, g_lh / 2);
   int gap    = docked ? 3 : MathMax(4, g_lh / 3);
   int rowH   = (InpRowHeight > 0 && !docked) ? InpRowHeight : g_lh + (docked ? (tight ? 1 : 2) : MathMax(3, g_lh / 4));
   int colH   = g_lhs + (docked ? 3 : 4);
   int subY0  = vpad + g_lh + 1;                 // subtitle offset from the top
   int pillH  = g_lhs + 4;
   int hdrH   = (docked && tight) ? (MathMax(g_lh, pillH) + 2 * vpad) : (subY0 + g_lhs + vpad);
   int sbW    = docked ? MathMin(14, MathMax(10, CX(1.6))) : MathMax(10, CX(1.6));            // scrollbar width
   int sbGap  = docked ? 4 : MathMax(4, CX(0.6));
   int fixedH = hdrH + gap + colH + gap + rowH + (docked ? 4 : pad / 2);   // header, column headers, footer
   int pw     = docked ? dtw : (pad * 2 + CX(g_wChars));
   int ph     = docked ? dth : (g_loading ? hdrH + gap + g_lh + pad : fixedH + g_nItems * rowH);
   bool atRight = (!docked) && (InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER);
   bool atLower = (!docked) && (InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER);

   int x0 = docked ? dtx : (atRight ? chartW - pw - InpX : InpX);
   int y0 = docked ? dty : (atLower ? chartH - ph - InpY : InpY);

   //--- taller than the chart allows: show what fits, the list scrolls
   g_scrollOn = false;
   g_visible  = g_nItems;
   if(!g_loading)
     {
      if(docked)
        {
         int fit = MathMax(2, (dth - fixedH) / rowH);
         if(fit < g_nItems)
           {
            g_visible  = fit;
            g_scrollOn = true;
           }
        }
      else if(chartH > 0)
        {
         int top    = atLower ? InpY : y0;
         int bottom = atLower ? y0 + ph : chartH - InpY;
         if(bottom - top < ph)
           {
            int fit = MathMax(MIN_VISIBLE, (bottom - top - fixedH) / rowH);
            if(fit < g_nItems)
              {
               int newPh  = fixedH + fit * rowH;
               if(atLower)
                  y0 = bottom - newPh;              // keep the bottom edge in place
               ph         = newPh;
               g_visible  = fit;
               g_scrollOn = true;
              }
           }
        }
     }
   g_first = g_scrollOn ? MathMax(0, MathMin(g_first, g_nItems - g_visible)) : 0;
   if(!docked && g_scrollOn)
     {
      pw += sbW + sbGap;
      if(atRight)
         x0 = chartW - pw - InpX;
     }
   if(!docked)
     {
      if(x0 < 0) x0 = 0;
      if(y0 < 0) y0 = 0;
     }
   g_px1 = x0;      g_py1 = y0;
   g_px2 = x0 + pw; g_py2 = y0 + ph;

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
   MakeLabel(PREFIX + "h_title", cx, y0 + vpad, (docked && tight) ? ("FX MOM " + FMM_VERSION) : ("FX MOMENTUM " + FMM_VERSION),
             g_th.text, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER,
             "FxMomentumMatrix " + FMM_VERSION + ": where the momentum is, per FX pair. Insight only: "
             + FMM_TEST_NOTE + " (docs/FxMomentumMatrix.md).");
   bool allReady = (g_found > 0 && g_ready == g_found);

   if(docked)
     {
      // UP / DOWN summary pills on header row 1 right
      int py = y0 + (tight ? (hdrH - pillH) / 2 : vpad);
      string dnTxt = StringFormat("\x25BC %d DN", g_nDn);
      string upTxt = StringFormat("\x25B2 %d UP", g_nUp);
      int dnW = CX(StringLen(dnTxt) + 1.2);
      int upW = CX(StringLen(upTxt) + 1.2);
      int dnX = right - dnW;
      int upX = dnX - 4 - upW;
      MakeHeaderPill(PREFIX + "h_up_b", PREFIX + "h_up_t", upX, py, upW, pillH,
                     Mix(cHead, g_th.pos, 0.18), Mix(cHead, g_th.pos, 0.48), upTxt, g_th.pos, g_tipUp);
      MakeHeaderPill(PREFIX + "h_dn_b", PREFIX + "h_dn_t", dnX, py, dnW, pillH,
                     Mix(cHead, g_th.neg, 0.18), Mix(cHead, g_th.neg, 0.48), dnTxt, g_th.neg, g_tipDn);
      if(tight)
        {
         ObjectDelete(0, PREFIX + "h_sub");
         ObjectDelete(0, PREFIX + "h_cnt");
        }
      else
        {
         MakeLabel(PREFIX + "h_sub", cx, y0 + subY0,
                   StringFormat("%s \x00B7 LR%d \x00B7 ATR%d \x00B7 %s %s", IMC_TFLabel(), g_roc, g_atrN,
                                GmtText(), TimeToString(g_now, TIME_MINUTES)),
                   g_th.muted, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                   StringFormat("Timeframes %s, %d-bar log return in ATR(%d) units. Server time and its offset from GMT.",
                                IMC_TFLabel(), g_roc, g_atrN));
         MakeLabel(PREFIX + "h_cnt", right, y0 + subY0, StringFormat("%d/%d", g_ready, g_found),
                   allReady ? Mix(g_th.pos, g_th.muted, 0.35) : g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                   "Pairs with data / pairs found at this broker");
        }
     }
   else
     {
      ObjectDelete(0, PREFIX + "h_up_b"); ObjectDelete(0, PREFIX + "h_up_t");
      ObjectDelete(0, PREFIX + "h_dn_b"); ObjectDelete(0, PREFIX + "h_dn_t");
      MakeLabel(PREFIX + "h_sub", cx, y0 + subY0,
                StringFormat("%s \x00B7 LR%d \x00B7 ATR%d \x00B7 %s %s", IMC_TFLabel(), g_roc, g_atrN,
                             GmtText(), TimeToString(g_now, TIME_MINUTES)),
                g_th.muted, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
                StringFormat("Timeframes %s, %d-bar log return in ATR(%d) units. Server time and its offset from GMT.",
                             IMC_TFLabel(), g_roc, g_atrN));
      MakeLabel(PREFIX + "h_cnt", right, y0 + subY0, StringFormat("%d/%d", g_ready, g_found),
                allReady ? Mix(g_th.pos, g_th.muted, 0.35) : g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                "Pairs with data / pairs found at this broker");
     }

   int y = y0 + hdrH + gap;

   //--- loading -----------------------------------------------------
   if(g_loading)
     {
      MakeLabel(PREFIX + "load", cx, y, StringFormat("loading data\x2026 %d/%d pairs", g_ready, g_found),
                g_th.muted, g_fs);
      DelPrefix("r");
      DelPrefix("c_");
      DelPrefix("s");
      DelPrefix("f");
      g_nDisp = 0;
      ChartRedraw();
      return;
     }
   ObjectDelete(0, PREFIX + "load");

   //--- column headers (small font, aligned to the main-font grid) --
   color ch = g_th.dim;
   int ty = y + 1;
   MakeLabel(PREFIX + "c_n", cx + CX(g_cRank),  ty, "#",     ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             "Rank within the section");
   MakeLabel(PREFIX + "c_s", cx + CX(g_cName),  ty, "PAIR",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("Click a pair to open its %s chart", OpenTFName()));
   MakeLabel(PREFIX + "c_v", cx + CX(g_cValue), ty, "VALUE", ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipValue);
   MakeLabel(PREFIX + "c_m", cx + CX(g_cArrow), ty, "MOVE",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipMove);
   MakeLabel(PREFIX + "c_x", cx + CX(g_cAdx),   ty, "ADX",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipAdx);
   MakeLabel(PREFIX + "c_r", cx + CX(g_cStr),   ty, "STR",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipStr);
   if(FMM_PIVOT)
      MakeLabel(PREFIX + "c_p", cx + CX(g_cPiv), ty, "PIVOT", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, g_tipPiv);
   y += colH;

   //--- the list: items g_first .. g_first + g_visible - 1, one per
   //    display slot; slot objects are reused, so scrolling only
   //    changes their text and colour --------------------------------
   int  listTop = y;
   int  rowPw   = pw - (g_scrollOn ? sbW + sbGap + (docked ? pad : 0) : 0);   // row backgrounds stop left of the scrollbar
   bool upShown = false, dnShown = false;
   for(int s = 0; s < g_visible; s++)
     {
      int it = g_first + s;
      int ry = listTop + s * rowH;
      g_disp[s] = -1;
      if(g_itemKind[it] == ITEM_UPT || g_itemKind[it] == ITEM_DNT)
        {
         DelPrefix("r" + IntegerToString(s) + "_");
         if(g_itemKind[it] == ITEM_UPT)
           {
            SectionTitle("su", cx, ry, rowH, "UPTRENDS", g_nUp, g_th.pos, g_tipUp);
            upShown = true;
           }
         else
           {
            MakeRect(PREFIX + "sd_ln", x0 + 1, ry, rowPw - 2, 1, cLine, clrNONE, 1);
            SectionTitle("sd", cx, ry, rowH, "DOWNTRENDS", g_nDn, g_th.neg, g_tipDn);
            dnShown = true;
           }
        }
      else if(g_itemKind[it] == ITEM_NONE)
         DrawNone(s, cx, ry, rowH, x0, rowPw, cBg);
      else
        {
         int j = g_itemRank[it];
         DrawRow(s, j, g_itemRow[it], cx, ry, rowH, x0, rowPw, (j % 2 == 1) ? cZebra : cBg, cTrack);
         g_disp[s] = g_itemRow[it];
        }
     }
   if(!upShown)
      DelPrefix("su");
   if(!dnShown)
      DelPrefix("sd");
   g_nDisp = g_visible;
   for(int s = g_visible; s < MAX_DISP; s++)
      DelPrefix("r" + IntegerToString(s) + "_");
   y = listTop + g_visible * rowH;

   //--- scrollbar: up arrow, track with thumb, down arrow ------------
   if(g_scrollOn)
     {
      int sbX    = docked ? (x0 + pw - pad - sbW) : (right + sbGap);
      int listH  = g_visible * rowH;
      int trackY = listTop + sbW;
      int trackH = MathMax(1, listH - 2 * sbW);
      int thumbH = MathMax(8, trackH * g_visible / g_nItems);
      g_thumbY   = trackY + (trackH - thumbH) * g_first / MathMax(1, g_nItems - g_visible);
      MakeRect(PREFIX + "sb_tr", sbX, trackY, sbW, trackH, cTrack, clrNONE, 1);
      MakeRect(PREFIX + "sb_th", sbX + 2, g_thumbY, sbW - 4, thumbH, Mix(cBg, g_th.text, 0.35), clrNONE, 2);
      MakeButton(PREFIX + "sb_up", sbX, listTop, sbW, sbW, "\x25B2", cTrack, g_th.muted, cLine, "Scroll up");
      MakeButton(PREFIX + "sb_dn", sbX, listTop + listH - sbW, sbW, sbW, "\x25BC", cTrack, g_th.muted, cLine, "Scroll down");
     }
   else
      DelPrefix("sb_");

   //--- NO CLEAR MOVE -----------------------------------------------
   int footY = docked ? (y0 + ph - rowH - 3) : (y + gap);
   MakeRect(PREFIX + "f_ln", x0 + 1, footY - 2, pw - 2, 1, cLine, clrNONE, 1);
   ty = footY + (rowH - g_lh) / 2;
   string flatTip = FlatTip();
   MakeLabel(PREFIX + "f_t", cx, ty, docked ? "FLAT" : "NO CLEAR MOVE", g_th.muted, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, flatTip);
   MakeLabel(PREFIX + "f_n", cx + CX(docked ? 5.2 : 14.0), ty, StringFormat("%d pair%s", g_nFlat, (g_nFlat == 1) ? "" : "s"),
             g_th.muted, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, flatTip);
   int fy = ty + (g_lh - g_lhs) / 2;
   if(g_nNone > 0)
      MakeLabel(PREFIX + "f_w", right, fy, StringFormat("%d no data", g_nNone),
                g_th.warn, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, NoneTip());
   else if(g_scrollOn)
      MakeLabel(PREFIX + "f_w", right, fy, ScrollText(), g_th.muted, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
                ScrollTip());
   else
      MakeLabel(PREFIX + "f_w", right, fy, "hover for list",
                g_th.dim, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, flatTip);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
//| Section title: name in the section's colour, then its row count.  |
//+------------------------------------------------------------------+
void SectionTitle(const string id, const int x, const int y, const int rowH,
                  const string text, const int n, const color clr, const string tip)
  {
   int ty = y + (rowH - g_lh) / 2;
   MakeLabel(PREFIX + id, x, ty, text, clr, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(PREFIX + id + "_n", x + CX(StringLen(text) + 1.0), ty, IntegerToString(n), g_th.muted,
             g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
  }
//+------------------------------------------------------------------+
//| The list the panel shows under the column headers: the UPTRENDS   |
//| title, its rows (or "none"), the DOWNTRENDS title, its rows (or   |
//| "none"). Built after the sections, drawn by DrawPanel.            |
//+------------------------------------------------------------------+
void AddItem(const int kind, const int row, const int rank)
  {
   if(g_nItems >= MAX_DISP)
      return;
   g_itemKind[g_nItems] = kind;
   g_itemRow[g_nItems]  = row;
   g_itemRank[g_nItems] = rank;
   g_nItems++;
  }
//+------------------------------------------------------------------+
void BuildItems()
  {
   ArrayResize(g_itemKind, MAX_DISP);
   ArrayResize(g_itemRow,  MAX_DISP);
   ArrayResize(g_itemRank, MAX_DISP);
   g_nItems = 0;
   AddItem(ITEM_UPT, -1, 0);
   if(g_nUp == 0)
      AddItem(ITEM_NONE, -1, 0);
   for(int j = 0; j < g_nUp; j++)
      AddItem(ITEM_ROW, g_up[j], j);
   AddItem(ITEM_DNT, -1, 0);
   if(g_nDn == 0)
      AddItem(ITEM_NONE, -1, 0);
   for(int j = 0; j < g_nDn; j++)
      AddItem(ITEM_ROW, g_dn[j], j);
  }
//+------------------------------------------------------------------+
//| Scrolling (TrendPatternScanner's way): the wheel over the panel   |
//| moves 3 items, the arrows 1, a click on the track a page.         |
//+------------------------------------------------------------------+
void ScrollBy(const int delta)
  {
   int maxFirst = MathMax(0, g_nItems - g_visible);
   int f = MathMax(0, MathMin(maxFirst, g_first + delta));
   if(f == g_first)
      return;
   g_first = f;
   g_lastDrawSig = "";
   DrawPanel();
  }
//+------------------------------------------------------------------+
bool InPanel(const int x, const int y)
  {
   return(x >= g_px1 && x <= g_px2 && y >= g_py1 && y <= g_py2);
  }
//+------------------------------------------------------------------+
//| Pairs above / below the visible part of the list.                 |
//+------------------------------------------------------------------+
void HiddenRows(int &above, int &below)
  {
   above = 0;
   below = 0;
   for(int it = 0; it < g_nItems; it++)
      if(g_itemKind[it] == ITEM_ROW)
        {
         if(it < g_first)
            above++;
         else if(it >= g_first + g_visible)
            below++;
        }
  }
//+------------------------------------------------------------------+
string ScrollText()
  {
   int above, below;
   HiddenRows(above, below);
   return(StringFormat("\x25B2%d \x25BC%d \x00B7 scroll", above, below));
  }
//+------------------------------------------------------------------+
string ScrollTip()
  {
   int above, below;
   HiddenRows(above, below);
   string s = StringFormat("More pairs than fit on the chart: %d above and %d below the visible rows. "
                           "Mouse wheel over the panel, or the arrows, to scroll.", above, below);
   string hid = "";
   for(int it = 0; it < g_nItems; it++)
      if(g_itemKind[it] == ITEM_ROW && (it < g_first || it >= g_first + g_visible))
         hid += StringFormat("%s %s %+.2f", (hid == "") ? " Hidden:" : ",", g_rows[g_itemRow[it]].name,
                             g_rows[g_itemRow[it]].m.value);
   return(s + hid);
  }
//+------------------------------------------------------------------+
//| Scrollbar arrow; every property set on every call, as MakeLabel.  |
//+------------------------------------------------------------------+
void MakeButton(const string name, const int x, const int y, const int w, const int h,
                const string text, const color bg, const color fg, const color border, const string tip)
  {
   int ww = MathMax(1, w), hh = MathMax(1, h);
   int fs = MathMax(6, g_fsS - 1);
   int z  = (InpDashSlot != DASH_OFF) ? 3 : 10;
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetString(0, name, OBJPROP_FONT, "Arial");
     }
   if(ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(ObjectGetInteger(0, name, OBJPROP_XSIZE) != ww)         ObjectSetInteger(0, name, OBJPROP_XSIZE, ww);
   if(ObjectGetInteger(0, name, OBJPROP_YSIZE) != hh)         ObjectSetInteger(0, name, OBJPROP_YSIZE, hh);
   if(ObjectGetString(0, name, OBJPROP_TEXT) != text)         ObjectSetString(0, name, OBJPROP_TEXT, text);
   if(ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != fs)      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fs);
   if(ObjectGetInteger(0, name, OBJPROP_COLOR) != fg)         ObjectSetInteger(0, name, OBJPROP_COLOR, fg);
   if(ObjectGetInteger(0, name, OBJPROP_BGCOLOR) != bg)       ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   if(ObjectGetInteger(0, name, OBJPROP_BORDER_COLOR) != border) ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, border);
   if(ObjectGetInteger(0, name, OBJPROP_STATE) != false)      ObjectSetInteger(0, name, OBJPROP_STATE, false);
   if(ObjectGetString(0, name, OBJPROP_TOOLTIP) != tip)       ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   if(ObjectGetInteger(0, name, OBJPROP_ZORDER) != z)         ObjectSetInteger(0, name, OBJPROP_ZORDER, z);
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
void DrawNone(const int k, const int cx, const int ry, const int rowH,
              const int x0, const int pw, const color rowBg)
  {
   string p = PREFIX + "r" + IntegerToString(k) + "_";
   string gone[] = {"n", "v", "t", "b", "a", "m", "x", "r", "p"};
   DelCells(p, gone);
   MakeRect(p + "z", x0 + 1, ry, pw - 2, rowH, rowBg, clrNONE, 1);
   Cell(p + "s", cx + CX(g_cName), ry + (rowH - g_lh) / 2, "none", g_th.dim, "", ANCHOR_LEFT_UPPER);
  }
//+------------------------------------------------------------------+
//| Cells: z background (click target), n rank, s name, v value,      |
//| t track, b bar, a arrow, m move, x ADX, r stretch, p pivot (with  |
//| FMM_PIVOT only). The bar grows from the left: the section already |
//| says which way. RANGE rows (ADX below the trending level) are     |
//| dimmed.                                                           |
//+------------------------------------------------------------------+
void DrawRow(const int k, const int j, const int i, const int cx, const int ry, const int rowH,
             const int x0, const int pw, const color rowBg, const color cTrack)
  {
   string p      = PREFIX + "r" + IntegerToString(k) + "_";
   int    ty     = ry + (rowH - g_lh) / 2;
   int    barH   = MathMax(4, (g_lh * 11) / 20);
   int    by     = ry + (rowH - barH) / 2;
   int    trackX = cx + CX(g_cTrack0);
   int    trackW = CX(g_cTrack1) - CX(g_cTrack0);

   MakeRect(p + "z", x0 + 1, ry, pw - 2, rowH, rowBg, clrNONE, 1);

   int    mv  = g_rows[i].m.move;
   bool   rdy = (mv != MV_WAIT);
   bool   rng = (mv == MV_RANGE);
   double v   = g_rows[i].m.value;
   color  vc  = ScaleColor(v, InpBarFull);
   if(rng)
      vc = Mix(vc, g_th.bg, 0.45);
   string mt  = IMC_MoveTip(g_rows[i].m, g_rows[i].name);

   //--- rank, name, value and its bar
   Cell(p + "n", cx + CX(g_cRank),  ty, IntegerToString(j + 1), g_th.muted, "");
   Cell(p + "s", cx + CX(g_cName),  ty, g_rows[i].name, rng ? g_th.muted : g_th.text, SymTip(i), ANCHOR_LEFT_UPPER);
   Cell(p + "v", cx + CX(g_cValue), ty, StringFormat("%+.2f", v), vc, ValueTip(i));
   MakeRect(p + "t", trackX, by, trackW, barH, cTrack, clrNONE, 1);
   double frac = (InpBarFull > 0.0) ? MathAbs(v) / InpBarFull : 1.0;
   if(frac > 1.0)
      frac = 1.0;
   int len = (int)MathRound(trackW * frac);
   MakeRect(p + "b", trackX, by, MathMax(1, len), barH, vc, clrNONE, 1);

   //--- direction and move state
   Cell(p + "a", cx + CX(g_cArrow), ty, (v >= 0.0) ? "\x2191" : "\x2193",
        (rng || !rdy) ? g_th.dim : (v >= 0.0) ? g_th.pos : g_th.neg, mt, ANCHOR_LEFT_UPPER, FONT_BOLD);
   Cell(p + "m", cx + CX(g_cMove), ty, IMC_MoveName(mv), MoveColor(mv), mt, ANCHOR_LEFT_UPPER,
        (rdy && !rng) ? FONT_BOLD : FONT_MONO);
   Cell(p + "x", cx + CX(g_cAdx), ty, rdy ? StringFormat("%.0f", g_rows[i].m.adx) : "--",
        !rdy ? g_th.dim : (g_rows[i].m.adx >= InpADXTrend) ? g_th.text : g_th.muted, mt);
   Cell(p + "r", cx + CX(g_cStr), ty, rdy ? StringFormat("%+.1f", g_rows[i].m.stretch) : "--",
        !rdy ? g_th.dim : (g_rows[i].m.stretch > InpStretchMax) ? g_th.warn
                        : (g_rows[i].m.stretch < IMC_STRETCH_PULL) ? g_th.pull
                        : rng ? g_th.muted : g_th.text, mt);

   //--- furthest daily pivot hit today in the row's direction
   if(FMM_PIVOT)
      Cell(p + "p", cx + CX(g_cPiv), ty, PivotText(i), PivotColor(g_rows[i].pivLevel), PivotTip(i),
           ANCHOR_LEFT_UPPER, (g_rows[i].pivLevel > 0) ? FONT_BOLD : FONT_MONO);
  }
//+------------------------------------------------------------------+
