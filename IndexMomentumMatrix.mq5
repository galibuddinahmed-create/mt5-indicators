//+------------------------------------------------------------------+
//|                                        IndexMomentumMatrix.mq5   |
//|   Equity-index momentum panel: which index has a tradable        |
//|   intraday trend right now, so lower-timeframe pullbacks can be  |
//|   taken in it. Decision support only: it never places trades.    |
//|                                                                  |
//|   One row per index, the U.S. driver (US500) pinned on top:      |
//|     OPEN  time left in the cash session, "shut" when closed      |
//|     SESS  return since the prior cash close / 20-day daily sigma |
//|     T-H1  t-stat of the last 14 closed H1 log returns            |
//|     T-H4  t-stat of the last 14 closed H4 log returns            |
//|     REL   SESS minus the average of the open indices, and rank   |
//|     STR5  5-day return in sigmas minus the basket average        |
//|     VOL   session range so far / average range at the same      |
//|           point of the last 20 sessions                          |
//|     STATE LONG CONT / SHORT CONT / FADE WATCH / -                |
//|                                                                  |
//|   Research basis (details in docs/IndexMomentumMatrix.md):       |
//|   - Gao, Han, Li & Zhou (2018) and Baltussen, Da, Lammers &      |
//|     Martens (2021): the return from the prior close into the     |
//|     session predicts the LAST 30 MINUTES of the session, more    |
//|     so on volatile days. Hence SESS as the main column, VOL and  |
//|     the close-window highlight. That intraday momentum partly    |
//|     reverses over the next days (Baltussen et al.).              |
//|   - Baltussen, van Bekkum & Da (2019): daily to weekly index     |
//|     returns now show negative serial dependence, so STR5 marks   |
//|     fade / reaction candidates, not continuation.                |
//|   - Baz, Granger, Harvey, Le Roux & Rattray (2015): index        |
//|     momentum works in time series, not cross-sectionally, so the |
//|     trend columns are absolute and REL is only a tiebreaker.     |
//|   - Rapach, Strauss & Zhou (2013, monthly data): lagged U.S.     |
//|     returns predict other markets. Used here intraday by         |
//|     extension: the US500 driver row and the "vs US" caution.     |
//|   - Every score is in sigmas, so NAS100 isn't "strongest" just   |
//|     because it moves more. (Barroso & Santa-Clara 2015 showed    |
//|     the benefit of volatility scaling for stock momentum.)       |
//|   CAVEAT: the papers test fixed windows into the close on        |
//|   futures / ETFs. Timing M3-M5 pullbacks earlier in the day with |
//|   these scores is an extrapolation, and every threshold below is |
//|   a starting heuristic, not a research value. All are inputs.    |
//|                                                                  |
//|   Sessions are entered in exchange time and converted to server  |
//|   time with the DST rules of New York, Europe, Tokyo, Hong Kong  |
//|   and Sydney. All work runs on a timer, so the values don't      |
//|   depend on the chart it is attached to. Object prefix IMM_.     |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.02"
#property description "Equity-index momentum panel: session score, H1 / H4 trend, 5-day stretch, volatility regime and a state per index. Decision support only."
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   1
#property indicator_type1   DRAW_NONE
#property indicator_label1  "IMM state"

#define PREFIX       "IMM_"
#define MAX_ROWS     20
#define MAX_STEPS    288        // M5 steps in 24 h (VOL baseline)
#define QUOTE_STALE  900        // s without a quote inside the window = not trading (holiday)
#define CSV_FILE     "IMM_log.csv"
#define LOAD_PATIENCE 60        // s after start: VOL baseline accepts fewer sessions after this

//--- states (also the alert slots)
#define ST_NONE   0
#define ST_LONG   1
#define ST_SHORT  2
#define ST_FADE   3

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

enum ENUM_IMM_SHORTS
  {
   IMM_SHORTS_FULL    = 0,   // Full (SHORT CONT)
   IMM_SHORTS_REDUCED = 1,   // Reduced (label SHORT (1/2))
   IMM_SHORTS_OFF     = 2    // Off (no short states)
  };
enum ENUM_IMM_SORT
  {
   IMM_SORT_SESS  = 0,       // Biggest |SESS| first (open sessions first)
   IMM_SORT_RANK  = 1,       // REL rank (strongest first)
   IMM_SORT_FIXED = 2        // Order of the symbol list
  };
enum ENUM_IMM_SCHEME
  {
   IMM_DARK  = 0,            // Dark
   IMM_LIGHT = 1             // Light
  };

input group "Universe"
input string InpSymbols      = "US500,NAS100,US30,US2000,GER40,UK100,EU50,FRA40,JP225,AUS200"; // Indices, comma-separated (NAME=BROKERSYMBOL forces a name)
input string InpSymbolSuffix = "";          // Broker suffix, e.g. .cash (common ones are found anyway)
input string InpDriverSymbol = "US500";     // U.S. lead row, pinned at the top

input group "Sessions"
// Exchange local time, converted to server time with each zone's DST.
// Zones: NY, LON, EU, TKY, HKG, SYD. "SRV" or no zone = server time as
// typed (no DST handling). Indices without an entry use the built-in
// session (table below), or the whole server day if unknown.
input string InpSessions = "US500=NY 09:30-16:00;NAS100=NY 09:30-16:00;US30=NY 09:30-16:00;US2000=NY 09:30-16:00;GER40=EU 09:00-17:30;UK100=LON 08:00-16:30;EU50=EU 09:00-17:30;FRA40=EU 09:00-17:30;JP225=TKY 09:00-15:30;AUS200=SYD 10:00-16:00"; // Cash sessions: NAME=ZONE HH:MM-HH:MM; ...
input int    InpCloseWindowMin = 30;        // Highlight the last N minutes before the cash close

input group "Scores"
input int    InpVolDays      = 20;          // Days for the daily sigma and the VOL baseline
input int    InpTrendBarsH1  = 14;          // T-H1: closed H1 bars in the t-stat
input int    InpTrendBarsH4  = 14;          // T-H4: closed H4 bars in the t-stat

input group "State rules"
input double InpSessMin      = 0.5;         // CONT: |SESS| at least (daily sigmas)
input double InpTH1Min       = 0.0;         // CONT: T-H1 at least this, in the trade direction (0 = not against)
input double InpTH4Min       = 0.0;         // CONT: T-H4 at least this, in the trade direction (0 = not against)
input double InpStretchZ     = 1.5;         // Stretched when |STR5| >= this (blocks CONT, can trigger FADE)
input double InpFadeTH1Max   = 1.0;         // FADE also when |T-H1| is below this
input double InpHighVol      = 1.2;         // VOL highlighted from this multiple
input ENUM_IMM_SHORTS InpShortsMode = IMM_SHORTS_REDUCED; // Short states

input group "Display"
input ENUM_BASE_CORNER InpCorner = CORNER_LEFT_UPPER; // Panel corner
input int    InpX            = 10;          // Distance from the left / right edge (px)
input int    InpY            = 22;          // Distance from the top / bottom edge (px)
input int    InpFontSize     = 9;           // Font size
input int    InpRowHeight    = 0;           // Row height in px (0 = from the font)
input ENUM_IMM_SCHEME InpScheme = IMM_DARK; // Colours
input ENUM_IMM_SORT InpSortMode = IMM_SORT_SESS; // Row order under the driver
input ENUM_TIMEFRAMES InpOpenTF = PERIOD_M5; // Click an index: chart timeframe
input string InpOpenTemplate = "";          // Click an index: template for new charts ("" = none)
input int    InpRefreshSec   = 5;           // Refresh every N seconds

input group "Alerts"
input bool   InpAlertPopup   = true;        // Popup alert
input bool   InpAlertPush    = false;       // Push notification (MT5 mobile app)
input bool   InpAlertSound   = false;       // Sound
input string InpAlertSoundFile = "alert.wav"; // Sound file
input bool   InpLogCSV       = true;        // Log state changes to MQL5\Files\IMM_log.csv
input bool   InpDebugLog     = false;       // Experts log: one line per index per closed M5 bar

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
   datetime d1Bar, h1Bar, h4Bar, m5Bar;   // last bar each statistic was computed on
   bool     d1Ok, th1Ok, th4Ok, p0Ok, baseOk, sessOk, volOk, relOk, str5Ok;
   double   sigma;         // stdev of daily log returns
   double   ret5;          // 5-day log return in sigmas (before demeaning)
   double   th1, th4;      // trend t-stats
   double   p0;            // prior cash close
   datetime p0Time;
   double   sess, vol, rel, str5;
   int      rank;          // REL rank, 1 = strongest
   int      baseSteps;     // M5 steps in the session
   double   base[MAX_STEPS];   // average range from the open, per M5 step
   int      state;         // live state (display)
   int      barState;      // state on the last closed M5 bar (alerts, log, buffer)
   bool     barSeeded;
   datetime alertSess;     // session the alert flags belong to
   bool     alerted[4];
  };

struct ImmTheme
  {
   color bg, text, muted, dim, closed, pos, neg, neutral, warn, accent;
  };

IdxRow   g_rows[];
int      g_n         = 0;
int      g_driver    = -1;
int      g_order[];
double   g_buf[];
double   g_chartCode = 0.0;
datetime g_now       = 0;
int      g_srvOff    = 0;       // server minus GMT, seconds
bool     g_srvNyRule = false;   // server follows GMT+2 / GMT+3 with U.S. DST
bool     g_loading   = true;
int      g_tick      = 0;
datetime g_initTime  = 0;
int      g_volDays   = 20;
int      g_nH1       = 14;
int      g_nH4       = 14;
ImmTheme g_th;
string   g_bkName[];            // broker symbols, for the name scan at start-up
string   g_bkUpper[];
string   g_tipOpen, g_tipSess, g_tipTH1, g_tipTH4, g_tipRel, g_tipStr5, g_tipVol, g_tipState;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, PREFIX);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   SetIndexBuffer(0, g_buf, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_NONE);
   IndicatorSetInteger(INDICATOR_DIGITS, 0);
   IndicatorSetString(INDICATOR_SHORTNAME, "IndexMomentumMatrix");

   g_volDays  = (InpVolDays < 5) ? 5 : InpVolDays;
   g_nH1      = (InpTrendBarsH1 < 5) ? 5 : InpTrendBarsH1;
   g_nH4      = (InpTrendBarsH4 < 5) ? 5 : InpTrendBarsH4;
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
   LogSetup();

   EventSetTimer(1);
   Recalc();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, PREFIX);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
//| Buffer 0 = state of the chart's own index on the last closed M5   |
//| bar: 1 LONG CONT, -1 SHORT CONT, 2 FADE WATCH, 0 none. Older bars |
//| keep the value they had when they were the current bar.           |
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
      g_buf[k] = (prev_calculated == 0 && k < rates_total - 1) ? 0.0 : g_chartCode;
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
void Recalc()
  {
   g_tick = 0;
   g_now  = TimeTradeServer();
   UpdateServerOffset();

   bool loading = false;
   for(int i = 0; i < g_n; i++)
     {
      UpdateRow(g_rows[i], g_now);
      if(g_rows[i].ok && !Loaded(g_rows[i]))
         loading = true;
     }
   CrossSection();
   for(int i = 0; i < g_n; i++)
      g_rows[i].state = (g_rows[i].ok && g_rows[i].isOpen && g_rows[i].sessOk)
                        ? StateOf(g_rows[i], g_rows[i].sess) : ST_NONE;
   for(int i = 0; i < g_n; i++)
      CheckBarState(i);

   UpdateChartCode();
   BuildOrder();
   DrawPanel();
   g_loading = loading;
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
   r.d1Bar = 0; r.h1Bar = 0; r.h4Bar = 0; r.m5Bar = 0;
   r.d1Ok = false; r.th1Ok = false; r.th4Ok = false; r.p0Ok = false; r.baseOk = false;
   r.sessOk = false; r.volOk = false; r.relOk = false; r.str5Ok = false;
   r.sigma = 0.0; r.ret5 = 0.0; r.th1 = 0.0; r.th4 = 0.0; r.p0 = 0.0; r.p0Time = 0;
   r.sess = 0.0; r.vol = 0.0; r.rel = 0.0; r.str5 = 0.0; r.rank = 0;
   r.baseSteps = 0;
   ArrayInitialize(r.base, 0.0);
   r.state = ST_NONE; r.barState = ST_NONE; r.barSeeded = false; r.alertSess = 0;
   for(int k = 0; k < 4; k++)
      r.alerted[k] = false;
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
//| InpSymbols -> rows. The driver is added first if it isn't listed. |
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

   string drv = Upper(Trim(InpDriverSymbol));
   if(drv != "" && FindName(names, n, drv) < 0)
     {
      ArrayResize(names, n + 1);
      ArrayResize(forced, n + 1);
      for(int k = n; k > 0; k--)
        {
         names[k]  = names[k - 1];
         forced[k] = forced[k - 1];
        }
      names[0]  = drv;
      forced[0] = "";
      n++;
     }
   if(n > MAX_ROWS)
     {
      PrintFormat("IMM: %d indices listed, only the first %d are used", n, MAX_ROWS);
      n = MAX_ROWS;
     }

   g_n = n;
   ArrayResize(g_rows, n);
   g_driver = -1;
   string drvKey = (drv != "") ? KeyOf(drv) : "";
   for(int i = 0; i < n; i++)
     {
      InitRow(g_rows[i]);
      g_rows[i].name   = names[i];
      g_rows[i].forced = forced[i];
      g_rows[i].known  = KnownIndex(names[i]);
      g_rows[i].key    = KeyOf(names[i]);
      g_rows[i].ok     = ResolveRow(g_rows[i]);
      if(drvKey != "" && g_rows[i].key == drvKey && g_driver < 0)
         g_driver = i;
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
//| Sessions                                                          |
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
//| The most recent session that opened at or before T, skipping      |
//| `skip` newer ones (skip 1 = the one before it). Weekdays only.    |
//+------------------------------------------------------------------+
bool FindSession(const IdxRow &r, const datetime T, const int skip,
                 datetime &o, datetime &c)
  {
   datetime day = DayStart(T) + 86400;       // the exchange date can run a day ahead
   int found = 0;
   for(int k = 0; k < 14 + skip * 2; k++, day -= 86400)
     {
      if(!IsWeekday(day))
         continue;
      datetime so, sc;
      SessionOn(r, day, so, sc);
      if(so > T)
         continue;
      if(found == skip)
        {
         o = so;
         c = sc;
         return(true);
        }
      found++;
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
bool HistoryCovers(const string sym, const datetime t)
  {
   datetime first = (datetime)SeriesInfoInteger(sym, PERIOD_M5, SERIES_FIRSTDATE);
   return(first > 0 && first <= t);
  }
//+------------------------------------------------------------------+
//| Current session, or the last one that traded: a closed window     |
//| with no M5 bars was a holiday and is skipped.                     |
//+------------------------------------------------------------------+
bool CurrentSession(const IdxRow &r, const datetime T, datetime &o, datetime &c)
  {
   for(int skip = 0; skip <= 5; skip++)
     {
      if(!FindSession(r, T, skip, o, c))
         return(false);
      if(T < c)
         return(true);
      MqlRates b[];
      if(CopyRates(r.sym, PERIOD_M5, o, c - 1, b) > 0)
         return(true);
      if(!HistoryCovers(r.sym, o))
         return(true);                           // can't tell yet
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Calculations. Timeframe statistics use closed bars only; SESS on  |
//| the panel uses the live Bid.                                      |
//+------------------------------------------------------------------+
bool Synced(const string sym, const ENUM_TIMEFRAMES tf)
  {
   return(SeriesInfoInteger(sym, tf, SERIES_SYNCHRONIZED) != 0);
  }
//+------------------------------------------------------------------+
bool Loaded(const IdxRow &r)
  {
   return(r.d1Ok && r.p0Ok && r.th1Ok && r.th4Ok);
  }
//+------------------------------------------------------------------+
//| Daily sigma (stdev of the last InpVolDays daily log returns) and  |
//| the 5-day return in sigmas, from closed D1 bars.                  |
//+------------------------------------------------------------------+
bool CalcDaily(IdxRow &r)
  {
   int need = MathMax(g_volDays + 1, 6);
   if(!Synced(r.sym, PERIOD_D1))
      return(false);
   double c[];
   if(CopyClose(r.sym, PERIOD_D1, 1, need, c) != need)   // oldest first
      return(false);
   double sum = 0.0, sq = 0.0;
   for(int k = need - g_volDays; k < need; k++)
     {
      if(c[k] <= 0.0 || c[k - 1] <= 0.0)
         return(false);
      double x = MathLog(c[k] / c[k - 1]);
      sum += x;
      sq  += x * x;
     }
   double n = (double)g_volDays;
   double var = (sq - sum * sum / n) / (n - 1.0);
   if(var <= 0.0 || c[need - 6] <= 0.0)
      return(false);
   double sigma = MathSqrt(var);
   r.sigma = sigma;
   r.ret5  = MathLog(c[need - 1] / c[need - 6]) / (sigma * MathSqrt(5.0));
   return(true);
  }
//+------------------------------------------------------------------+
//| Trend t-stat of the last n closed bars: mean log return / its     |
//| standard error = sum / (stdev * sqrt(n)). Fixed window, absolute  |
//| (not demeaned across the basket), not the TSMomentum engine.      |
//+------------------------------------------------------------------+
bool TStat(const string sym, const ENUM_TIMEFRAMES tf, const int n, double &t)
  {
   if(!Synced(sym, tf))
      return(false);
   double c[];
   if(CopyClose(sym, tf, 1, n + 1, c) != n + 1)
      return(false);
   double sum = 0.0, sq = 0.0;
   for(int k = 1; k <= n; k++)
     {
      if(c[k] <= 0.0 || c[k - 1] <= 0.0)
         return(false);
      double x = MathLog(c[k] / c[k - 1]);
      sum += x;
      sq  += x * x;
     }
   double var = (sq - sum * sum / n) / (n - 1.0);
   t = (var > 1e-18) ? sum / (MathSqrt(var) * MathSqrt((double)n)) : 0.0;
   return(true);
  }
//+------------------------------------------------------------------+
//| P0 = close of the last M5 bar before the prior session's close    |
//| (the bar that opens at 22:55 for a 23:00 close). Sessions with no |
//| bars (holidays) are skipped.                                      |
//+------------------------------------------------------------------+
bool CalcP0(IdxRow &r)
  {
   for(int skip = 1; skip <= 6; skip++)
     {
      datetime po, pc;
      if(!FindSession(r, r.sOpen, skip, po, pc))
         return(false);
      MqlRates b[];
      int n = CopyRates(r.sym, PERIOD_M5, po, pc - 1, b);
      if(n > 0)
        {
         r.p0     = b[n - 1].close;
         r.p0Time = b[n - 1].time + PeriodSeconds(PERIOD_M5);
         return(true);
        }
      if(!HistoryCovers(r.sym, po))
         return(false);                          // still loading
     }
   return(false);
  }
//+------------------------------------------------------------------+
//| VOL baseline: for each of the last InpVolDays sessions, the range |
//| from the open to the end of each M5 step; averaged per step. So   |
//| "x1.0" at 11:00 means a normal range for 11:00, not for the day.  |
//+------------------------------------------------------------------+
bool CalcBaseline(IdxRow &r)
  {
   int steps = (int)(((long)r.sClose - (long)r.sOpen) / 300);
   if(steps < 1)
      return(false);
   if(steps > MAX_STEPS)
      steps = MAX_STEPS;
   double sum[MAX_STEPS];
   int    cnt[MAX_STEPS];
   ArrayInitialize(sum, 0.0);
   ArrayInitialize(cnt, 0);

   int got = 0;
   for(int skip = 1; skip <= g_volDays + 10 && got < g_volDays; skip++)
     {
      datetime so, sc;
      if(!FindSession(r, r.sOpen, skip, so, sc))
         break;
      MqlRates b[];
      int n = CopyRates(r.sym, PERIOD_M5, so, sc - 1, b);
      if(n <= 0)
        {
         if(!HistoryCovers(r.sym, so))
            break;                               // older history not loaded (yet)
         continue;                               // holiday: no bars in the window
        }
      double hi = -DBL_MAX, lo = DBL_MAX;
      int j = 0;
      for(int k = 0; k < steps; k++)
        {
         datetime stepEnd = so + (k + 1) * 300;
         while(j < n && b[j].time < stepEnd)
           {
            if(b[j].high > hi) hi = b[j].high;
            if(b[j].low  < lo) lo = b[j].low;
            j++;
           }
         if(hi >= lo)
           {
            sum[k] += hi - lo;
            cnt[k]++;
           }
        }
      got++;
     }

   // wait for the full baseline while history may still be downloading
   int needSessions = (TimeLocal() - g_initTime < LOAD_PATIENCE) ? g_volDays : 3;
   if(got < needSessions)
      return(false);
   for(int k = 0; k < steps; k++)
      r.base[k] = (cnt[k] > 0) ? sum[k] / cnt[k] : 0.0;
   r.baseSteps = steps;
   return(true);
  }
//+------------------------------------------------------------------+
//| Live SESS and VOL. A closed session keeps its final values.       |
//+------------------------------------------------------------------+
void CalcLive(IdxRow &r, const datetime T)
  {
   r.sessOk = false;
   r.volOk  = false;
   if(r.sOpen <= 0)
      return;
   datetime to = (T < r.sClose) ? T : r.sClose - 1;
   MqlRates b[];
   int n = (to >= r.sOpen) ? CopyRates(r.sym, PERIOD_M5, r.sOpen, to, b) : 0;
   double hi = -DBL_MAX, lo = DBL_MAX, price = 0.0;
   for(int k = 0; k < n; k++)
     {
      if(b[k].high > hi) hi = b[k].high;
      if(b[k].low  < lo) lo = b[k].low;
     }
   if(n > 0)
      price = b[n - 1].close;
   if(r.isOpen)
     {
      double bid = SymbolInfoDouble(r.sym, SYMBOL_BID);
      if(bid > 0.0)
        {
         price = bid;
         if(bid > hi) hi = bid;
         if(bid < lo) lo = bid;
        }
     }

   if(r.p0Ok && r.d1Ok && r.sigma > 0.0 && r.p0 > 0.0 && price > 0.0)
     {
      r.sess   = MathLog(price / r.p0) / r.sigma;
      r.sessOk = true;
     }
   if(r.baseOk && r.baseSteps > 0 && n > 0 && hi >= lo)
     {
      int k = (int)(((long)to - (long)r.sOpen) / 300);
      if(k < 0) k = 0;
      if(k >= r.baseSteps) k = r.baseSteps - 1;
      if(r.base[k] > 0.0)
        {
         r.vol   = (hi - lo) / r.base[k];
         r.volOk = true;
        }
     }
  }
//+------------------------------------------------------------------+
void UpdateRow(IdxRow &r, const datetime T)
  {
   if(!r.ok)
      return;
   string s = r.sym;

   datetime o = 0, c = 0;
   if(CurrentSession(r, T, o, c) && o != r.sOpen)
     {
      r.sOpen  = o;                              // a new session: new P0 and baseline
      r.sClose = c;
      r.p0Ok   = false;
      r.baseOk = false;
     }
   long lastQuote = SymbolInfoInteger(s, SYMBOL_TIME);
   bool inWindow  = (T >= r.sOpen && T < r.sClose);
   r.isOpen = inWindow && (lastQuote <= 0 || (long)T - lastQuote < QUOTE_STALE);

   // closed-bar statistics only when a new bar has opened on that timeframe;
   // a failed attempt is retried next refresh and keeps the previous values
   double t = 0.0;
   datetime d1 = iTime(s, PERIOD_D1, 0);
   if(d1 > 0 && d1 != r.d1Bar && CalcDaily(r))
     {
      r.d1Ok  = true;
      r.d1Bar = d1;
     }
   datetime h1 = iTime(s, PERIOD_H1, 0);
   if(h1 > 0 && h1 != r.h1Bar && TStat(s, PERIOD_H1, g_nH1, t))
     {
      r.th1   = t;
      r.th1Ok = true;
      r.h1Bar = h1;
     }
   datetime h4 = iTime(s, PERIOD_H4, 0);
   if(h4 > 0 && h4 != r.h4Bar && TStat(s, PERIOD_H4, g_nH4, t))
     {
      r.th4   = t;
      r.th4Ok = true;
      r.h4Bar = h4;
     }

   if(!r.p0Ok && r.sOpen > 0)
      r.p0Ok = CalcP0(r);
   if(!r.baseOk && r.sOpen > 0)
      r.baseOk = CalcBaseline(r);
   CalcLive(r, T);
  }
//+------------------------------------------------------------------+
//| REL: SESS demeaned across the open indices (3 or more), rank.     |
//| STR5: ret5 demeaned across every index with daily data.           |
//+------------------------------------------------------------------+
void CrossSection()
  {
   int nOpen = 0;
   double sum = 0.0;
   for(int i = 0; i < g_n; i++)
     {
      g_rows[i].relOk = false;
      g_rows[i].rank  = 0;
      if(g_rows[i].ok && g_rows[i].isOpen && g_rows[i].sessOk)
        {
         nOpen++;
         sum += g_rows[i].sess;
        }
     }
   if(nOpen >= 3)
     {
      double mean = sum / nOpen;
      for(int i = 0; i < g_n; i++)
        {
         if(!(g_rows[i].ok && g_rows[i].isOpen && g_rows[i].sessOk))
            continue;
         g_rows[i].rel   = g_rows[i].sess - mean;
         g_rows[i].relOk = true;
         int rank = 1;
         for(int j = 0; j < g_n; j++)
            if(j != i && g_rows[j].ok && g_rows[j].isOpen && g_rows[j].sessOk &&
               g_rows[j].sess > g_rows[i].sess)
               rank++;
         g_rows[i].rank = rank;
        }
     }

   int nValid = 0;
   sum = 0.0;
   for(int i = 0; i < g_n; i++)
     {
      g_rows[i].str5Ok = false;
      if(g_rows[i].ok && g_rows[i].d1Ok)
        {
         nValid++;
         sum += g_rows[i].ret5;
        }
     }
   if(nValid >= 3)
     {
      double mean = sum / nValid;
      for(int i = 0; i < g_n; i++)
         if(g_rows[i].ok && g_rows[i].d1Ok)
           {
            g_rows[i].str5   = g_rows[i].ret5 - mean;
            g_rows[i].str5Ok = true;
           }
     }
  }
//+------------------------------------------------------------------+
//| Composite state for a given SESS. First match wins:               |
//| LONG CONT, SHORT CONT, FADE WATCH, none.                          |
//| SESS is the trigger (the research's signal). By default T-H1 and  |
//| T-H4 only have to not point against it: a t-stat of 2 needs about |
//| a 2-sigma move inside its own window, which missed clear session  |
//| moves (GER40 +1.32 with T-H1 +0.9 on 2026-10-16).                 |
//+------------------------------------------------------------------+
int StateOf(const IdxRow &r, const double sess)
  {
   if(!r.th1Ok || !r.th4Ok)
      return(ST_NONE);
   double st = r.str5Ok ? r.str5 : 0.0;
   if(sess >= InpSessMin && r.th1 >= InpTH1Min && r.th4 >= InpTH4Min && st < InpStretchZ)
      return(ST_LONG);
   if(InpShortsMode != IMM_SHORTS_OFF &&
      sess <= -InpSessMin && r.th1 <= -InpTH1Min && r.th4 <= -InpTH4Min && st > -InpStretchZ)
      return(ST_SHORT);
   if(r.str5Ok && MathAbs(st) >= InpStretchZ &&
      (sess * st < 0.0 || MathAbs(r.th1) < InpFadeTH1Max))
      return(ST_FADE);
   return(ST_NONE);
  }
//+------------------------------------------------------------------+
int StateDir(const IdxRow &r, const int st)
  {
   if(st == ST_LONG)  return(1);
   if(st == ST_SHORT) return(-1);
   if(st == ST_FADE)  return((r.str5 > 0.0) ? -1 : 1);   // a fade goes against the stretch
   return(0);
  }
//+------------------------------------------------------------------+
//| Non-U.S. row whose state points against the US500 session.       |
//+------------------------------------------------------------------+
bool VsUs(const int i, const int st)
  {
   if(g_driver < 0 || i == g_driver || !g_rows[g_driver].ok || !g_rows[g_driver].sessOk)
      return(false);
   int dir = StateDir(g_rows[i], st);
   return(dir != 0 && g_rows[g_driver].sess * dir < 0.0);
  }
//+------------------------------------------------------------------+
string StateLabel(const int st)
  {
   if(st == ST_LONG)  return("LONG CONT");
   if(st == ST_SHORT) return((InpShortsMode == IMM_SHORTS_REDUCED) ? "SHORT (\x00BD)" : "SHORT CONT");
   if(st == ST_FADE)  return("FADE WATCH");
   return("\x2014");
  }
//+------------------------------------------------------------------+
string CsvState(const int st)
  {
   if(st == ST_LONG)  return("LONG CONT");
   if(st == ST_SHORT) return("SHORT CONT");
   if(st == ST_FADE)  return("FADE WATCH");
   return("none");
  }
//+------------------------------------------------------------------+
double StateCode(const int st)
  {
   if(st == ST_LONG)  return(1.0);
   if(st == ST_SHORT) return(-1.0);
   if(st == ST_FADE)  return(2.0);
   return(0.0);
  }

//+------------------------------------------------------------------+
//| Alerts and log: evaluated once per closed M5 bar of each index,   |
//| with SESS from that bar's close, so popup, push and CSV agree.    |
//+------------------------------------------------------------------+
void CheckBarState(const int i)
  {
   if(!g_rows[i].ok)
      return;
   string s = g_rows[i].sym;
   datetime m5 = iTime(s, PERIOD_M5, 0);
   if(m5 == 0 || m5 == g_rows[i].m5Bar)
      return;
   if(!Loaded(g_rows[i]))
      return;                                    // evaluate once the data is in
   MqlRates b[];
   if(CopyRates(s, PERIOD_M5, 1, 1, b) != 1)
      return;                                    // try again next refresh
   g_rows[i].m5Bar = m5;

   bool   inSess  = (b[0].time >= g_rows[i].sOpen && b[0].time < g_rows[i].sClose);
   bool   sessOk  = (g_rows[i].sigma > 0.0 && g_rows[i].p0 > 0.0 && b[0].close > 0.0);
   double sessBar = sessOk ? MathLog(b[0].close / g_rows[i].p0) / g_rows[i].sigma : 0.0;
   int    st      = (sessOk && inSess) ? StateOf(g_rows[i], sessBar) : ST_NONE;

   if(InpDebugLog)
      DebugLine(i, b[0], inSess, sessBar, st);

   if(!g_rows[i].barSeeded)
     {
      g_rows[i].barState  = st;                  // no alert for the state found at start-up
      g_rows[i].barSeeded = true;
      return;
     }
   if(st == g_rows[i].barState)
      return;

   g_rows[i].barState = st;
   LogCsv(i, st, sessBar, b[0].time + PeriodSeconds(PERIOD_M5));
   if(st == ST_NONE)
      return;
   if(g_rows[i].alertSess != g_rows[i].sOpen)
     {
      for(int k = 0; k < 4; k++)
         g_rows[i].alerted[k] = false;
      g_rows[i].alertSess = g_rows[i].sOpen;
     }
   if(g_rows[i].alerted[st])
      return;                                    // once per index, state and session
   g_rows[i].alerted[st] = true;
   FireAlert(i, st, sessBar);
  }
//+------------------------------------------------------------------+
void FireAlert(const int i, const int st, const double sessBar)
  {
   if(!InpAlertPopup && !InpAlertPush && !InpAlertSound)
      return;
   string msg = StringFormat("IMM: %s \x2192 %s | SESS %+.1f | T-H1 %+.1f | VOL %s",
                             g_rows[i].name, StateLabel(st), sessBar, g_rows[i].th1,
                             g_rows[i].volOk ? StringFormat("x%.1f", g_rows[i].vol) : "--");
   if(st == ST_FADE)
      msg += StringFormat(" | STR5 %+.1f", g_rows[i].str5);
   if(VsUs(i, st))
      msg += " | vs US";

   if(InpAlertPopup)
      Alert(msg);
   if(InpAlertPush && !SendNotification(msg))
      PrintFormat("IMM: SendNotification failed (error %d): check the MetaQuotes ID in Tools > Options > Notifications",
                  GetLastError());
   if(InpAlertSound)
      PlaySound(InpAlertSoundFile);
  }
//+------------------------------------------------------------------+
string CsvTime(const datetime t)
  {
   string s = TimeToString(t, TIME_DATE | TIME_SECONDS);
   StringReplace(s, ".", "-");                   // 2026-10-16 14:05:00, which Excel reads as a date
   return(s);
  }
//+------------------------------------------------------------------+
//| One line per state change, for reviewing live signals against the |
//| trade journal. server_time = close of the M5 bar that changed it. |
//+------------------------------------------------------------------+
void LogCsv(const int i, const int st, const double sessBar, const datetime when)
  {
   if(!InpLogCSV)
      return;
   int h = FileOpen(CSV_FILE, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
   if(h == INVALID_HANDLE)
     {
      PrintFormat("IMM: can't open MQL5\\Files\\%s (error %d)", CSV_FILE, GetLastError());
      return;
     }
   if(FileSize(h) == 0)
      FileWrite(h, "server_time", "symbol", "state", "SESS", "T_H1", "T_H4",
                "REL", "STR5", "VOL", "driver_SESS", "server");
   FileSeek(h, 0, SEEK_END);
   string drv = (g_driver >= 0 && g_rows[g_driver].sessOk) ? DoubleToString(g_rows[g_driver].sess, 2) : "";
   FileWrite(h, CsvTime(when), g_rows[i].name, CsvState(st),
             DoubleToString(sessBar, 2),
             DoubleToString(g_rows[i].th1, 2),
             DoubleToString(g_rows[i].th4, 2),
             g_rows[i].relOk  ? DoubleToString(g_rows[i].rel, 2)  : "",
             g_rows[i].str5Ok ? DoubleToString(g_rows[i].str5, 2) : "",
             g_rows[i].volOk  ? DoubleToString(g_rows[i].vol, 2)  : "",
             drv, AccountInfoString(ACCOUNT_SERVER));
   FileClose(h);
  }
//+------------------------------------------------------------------+
//| InpDebugLog: everything needed to check SESS by hand:             |
//| ln(close / P0) / sigma.                                           |
//+------------------------------------------------------------------+
void DebugLine(const int i, const MqlRates &bar, const bool inSess,
               const double sessBar, const int st)
  {
   int dg = SymDigits(g_rows[i].sym);
   PrintFormat("IMM dbg %s (%s) bar %s %s | sigma %.3f%% | P0 %s at %s | close %s | SESS %+.2f | T-H1 %+.2f | T-H4 %+.2f | STR5 %s | VOL %s | %s",
               g_rows[i].name, g_rows[i].sym, TimeToString(bar.time, TIME_MINUTES),
               inSess ? "in session" : "outside session",
               g_rows[i].sigma * 100.0,
               DoubleToString(g_rows[i].p0, dg), DayTime(g_rows[i].p0Time),
               DoubleToString(bar.close, dg), sessBar, g_rows[i].th1, g_rows[i].th4,
               g_rows[i].str5Ok ? StringFormat("%+.2f", g_rows[i].str5) : "--",
               g_rows[i].volOk  ? StringFormat("x%.2f", g_rows[i].vol)  : "--",
               CsvState(st));
  }
//+------------------------------------------------------------------+
void UpdateChartCode()
  {
   g_chartCode = 0.0;
   for(int i = 0; i < g_n; i++)
      if(g_rows[i].ok && g_rows[i].sym == _Symbol && g_rows[i].barSeeded)
        {
         g_chartCode = StateCode(g_rows[i].barState);
         break;
        }
   int sz = ArraySize(g_buf);
   if(sz > 0)
      g_buf[sz - 1] = g_chartCode;
  }

//+------------------------------------------------------------------+
//| Row order: the driver first, then the others by the sort input.   |
//+------------------------------------------------------------------+
bool SortsBefore(const int a, const int b)
  {
   if(g_rows[a].ok != g_rows[b].ok)
      return(g_rows[a].ok);
   if(!g_rows[a].ok)
      return(false);
   if(InpSortMode == IMM_SORT_RANK && g_rows[a].relOk != g_rows[b].relOk)
      return(g_rows[a].relOk);
   if(InpSortMode == IMM_SORT_RANK && g_rows[a].relOk)
      return(g_rows[a].rank < g_rows[b].rank);
   if(g_rows[a].isOpen != g_rows[b].isOpen)
      return(g_rows[a].isOpen);
   if(g_rows[a].sessOk != g_rows[b].sessOk)
      return(g_rows[a].sessOk);
   return(MathAbs(g_rows[a].sess) > MathAbs(g_rows[b].sess));
  }
//+------------------------------------------------------------------+
void BuildOrder()
  {
   ArrayResize(g_order, g_n);
   int m = 0;
   if(g_driver >= 0)
      g_order[m++] = g_driver;
   for(int i = 0; i < g_n; i++)
      if(i != g_driver)
         g_order[m++] = i;
   if(InpSortMode == IMM_SORT_FIXED)
      return;
   int from = (g_driver >= 0) ? 1 : 0;
   for(int a = from + 1; a < g_n; a++)
     {
      int key = g_order[a];
      int j = a - 1;
      while(j >= from && SortsBefore(key, g_order[j]))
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
   return(StringSubstr(EnumToString(tf), 7));
  }

//+------------------------------------------------------------------+
//| Panel                                                             |
//+------------------------------------------------------------------+
#define FONT_MONO "Consolas"
#define FONT_BOLD "Consolas Bold"

//--- columns, in characters of the main font from the left text edge
//    (labels anchored left or right as noted); a row is 69 characters
#define C_OPEN    7.5      // left
#define C_SESS   18.0      // right edge
#define C_TH1    24.0      // right
#define C_TH4    30.0      // right
#define C_REL    36.5      // right
#define C_RANK   39.5      // right
#define C_STR5   45.5      // right
#define C_VOL    51.5      // right
#define C_STATE  53.0      // left
#define W_CHARS  69.0

void SetTheme()
  {
   if(InpScheme == IMM_LIGHT)
     {
      g_th.bg      = C'250,250,252';
      g_th.text    = C'28,32,42';
      g_th.muted   = C'96,102,116';
      g_th.dim     = C'168,172,184';
      g_th.closed  = C'140,145,158';
      g_th.pos     = C'0,145,80';
      g_th.neg     = C'205,45,45';
      g_th.neutral = C'118,123,136';
      g_th.warn    = C'205,120,0';
      g_th.accent  = C'35,105,215';
     }
   else
     {
      g_th.bg      = C'17,19,26';
      g_th.text    = C'226,229,237';
      g_th.muted   = C'128,134,152';
      g_th.dim     = C'82,86,102';
      g_th.closed  = C'104,109,126';
      g_th.pos     = C'38,208,124';
      g_th.neg     = C'240,84,84';
      g_th.neutral = C'150,155,168';
      g_th.warn    = C'245,166,35';
      g_th.accent  = C'86,156,255';
     }
  }
//+------------------------------------------------------------------+
void BuildTips()
  {
   g_tipOpen  = StringFormat("Time left in the cash session, \"shut\" when closed. The last %d minutes are highlighted: "
                             "the research predicts the final 30 minutes from the session so far.", InpCloseWindowMin);
   g_tipSess  = StringFormat("Return since the prior cash close, in daily sigmas (%d-day). Live price; "
                             "frozen at the close when the session is shut.", g_volDays);
   g_tipTH1   = StringFormat("t-stat of the last %d closed H1 log returns (fixed window, not TSMomentum). "
                             "CONT needs %+.1f or more in the trade direction; around 2 = a clean trend.",
                             g_nH1, InpTH1Min);
   g_tipTH4   = StringFormat("t-stat of the last %d closed H4 log returns (fixed window, not TSMomentum). "
                             "CONT needs %+.1f or more in the trade direction.", g_nH4, InpTH4Min);
   g_tipRel   = "SESS minus the average of the open indices, and rank (1 = strongest). "
                "Tiebreaker only; needs 3 open indices.";
   g_tipStr5  = StringFormat("5-day return in sigmas minus the basket average. |STR5| >= %.1f = stretched: "
                             "fade / reaction candidate, not continuation.", InpStretchZ);
   g_tipVol   = StringFormat("Session range so far / average range at the same point of the last %d sessions. "
                             "x%.1f or more is highlighted: intraday momentum is stronger on volatile days.",
                             g_volDays, InpHighVol);
   g_tipState = StringFormat("LONG CONT: SESS >= %+.1f, T-H1 >= %+.1f, T-H4 >= %+.1f, STR5 < %+.1f: look for long pullbacks.\n"
                             "SHORT CONT: the mirror%s.\n"
                             "FADE WATCH: |STR5| >= %.1f and SESS against STR5 or |T-H1| < %.1f: stretched over 5 days, "
                             "watch for a reaction at a higher-timeframe level, not continuation.\n"
                             "vs US: the US500 session points the other way.\n"
                             "Only while the cash session is open.",
                             InpSessMin, InpTH1Min, InpTH4Min, InpStretchZ,
                             (InpShortsMode == IMM_SHORTS_REDUCED) ? " (SHORT (\x00BD): index downtrends whipsaw more, size down)"
                             : (InpShortsMode == IMM_SHORTS_OFF) ? " (turned off)" : "",
                             InpStretchZ, InpFadeTH1Max);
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
//| colour at |v| >= full.                                            |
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
color StateColor(const int st)
  {
   if(st == ST_LONG)  return(g_th.pos);
   if(st == ST_SHORT) return((InpShortsMode == IMM_SHORTS_REDUCED) ? Mix(g_th.neg, g_th.muted, 0.35) : g_th.neg);
   if(st == ST_FADE)  return(g_th.warn);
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
void DelCells(const string p)
  {
   string cells[] = {"c", "v", "1", "4", "r", "k", "x", "w", "t", "u"};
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
   if(g_rows[i].p0Ok)
      s += StringFormat(". Prior cash close %s (%s)", DoubleToString(g_rows[i].p0, SymDigits(g_rows[i].sym)),
                        DayTime(g_rows[i].p0Time));
   if(g_rows[i].d1Ok)
      s += StringFormat(". Daily sigma %.2f%%", g_rows[i].sigma * 100.0);
   if(i == g_driver)
      s += ". U.S. driver: context for the other rows (\"vs US\")";
   s += StringFormat(". Click to open its %s chart.", OpenTFName());
   return(s);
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
   int sepH  = (g_driver >= 0 && g_n > 1) ? MathMax(4, rowH / 4) : 0;
   int subY0 = vpad + g_lh + 1;                  // subtitle offset from the top
   int hdrH  = subY0 + g_lhs + vpad;
   int pw    = pad * 2 + CX(W_CHARS);
   int ph    = hdrH + gap + colH + g_n * rowH + sepH + pad / 2 + 2;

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
   color cLine   = Mix(cBg, g_th.text, 0.13);
   color cBorder = Mix(cBg, g_th.text, 0.16);
   color cDriver = Mix(cBg, g_th.accent, 0.08);

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, PREFIX + "bg") < 0)
      ObjectsDeleteAll(0, PREFIX);
   MakeRect(PREFIX + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- header ------------------------------------------------------
   int cx    = x0 + pad;
   int right = cx + CX(W_CHARS);
   int nOpen = 0, nOk = 0;
   for(int i = 0; i < g_n; i++)
     {
      if(g_rows[i].ok) nOk++;
      if(g_rows[i].ok && g_rows[i].isOpen) nOpen++;
     }
   MakeRect(PREFIX + "h_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead);
   MakeRect(PREFIX + "h_acc",   x0 + 1, y0 + 1, 3,      hdrH - 1, g_th.accent);
   MakeLabel(PREFIX + "h_title", cx, y0 + vpad, "INDEX MOMENTUM", g_th.text, InpFontSize, FONT_BOLD,
             ANCHOR_LEFT_UPPER, "IndexMomentumMatrix: intraday momentum per equity index. Decision support only.");
   MakeLabel(PREFIX + "h_sub", cx, y0 + subY0,
             StringFormat("SESS in daily \x03C3 (%dd) \x00B7 T-H1 %d \x00B7 T-H4 %d \x00B7 %s %s",
                          g_volDays, g_nH1, g_nH4, GmtText(), TimeToString(g_now, TIME_MINUTES)),
             g_th.muted, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             "Server time and its offset from GMT. Sessions are converted from exchange time.");
   MakeLabel(PREFIX + "h_cnt", right, y0 + subY0, StringFormat("%d/%d open", nOpen, nOk),
             (nOpen > 0) ? g_th.muted : g_th.dim, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             "Indices whose cash session is open now / indices found at this broker");

   //--- column headers (small font, aligned to the main-font grid) ---
   int y = y0 + hdrH + gap;
   color ch = g_th.dim;
   MakeLabel(PREFIX + "h_c0", cx,                y, "INDEX", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,
             StringFormat("Click an index to open its %s chart", OpenTFName()));
   MakeLabel(PREFIX + "h_c1", cx + CX(C_OPEN),  y, "OPEN",  ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipOpen);
   MakeLabel(PREFIX + "h_c2", cx + CX(C_SESS),  y, "SESS",  ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipSess);
   MakeLabel(PREFIX + "h_c3", cx + CX(C_TH1),   y, "T-H1",  ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipTH1);
   MakeLabel(PREFIX + "h_c4", cx + CX(C_TH4),   y, "T-H4",  ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipTH4);
   MakeLabel(PREFIX + "h_c5", cx + CX(C_REL),   y, "REL",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipRel);
   MakeLabel(PREFIX + "h_c6", cx + CX(C_RANK),  y, "#",     ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipRel);
   MakeLabel(PREFIX + "h_c7", cx + CX(C_STR5),  y, "STR5",  ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipStr5);
   MakeLabel(PREFIX + "h_c8", cx + CX(C_VOL),   y, "VOL",   ch, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipVol);
   MakeLabel(PREFIX + "h_c9", cx + CX(C_STATE), y, "STATE", ch, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER,  g_tipState);

   //--- rows --------------------------------------------------------
   int ry = y + colH;
   for(int k = 0; k < g_n; k++)
     {
      if(k == 1 && sepH > 0)
        {
         MakeRect(PREFIX + "sep", x0 + 1, ry + sepH / 2, pw - 2, 1, cLine);
         ry += sepH;
        }
      int i = g_order[k];
      color rowBg = (i == g_driver) ? cDriver : (k % 2 == 0) ? cZebra : cBg;
      DrawRow(k, i, cx, ry, rowH, x0, pw, rowBg);
      ry += rowH;
     }
   if(sepH == 0)
      ObjectDelete(0, PREFIX + "sep");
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
void DrawRow(const int k, const int i, const int cx, const int ry, const int rowH,
             const int x0, const int pw, const color rowBg)
  {
   string p   = PREFIX + "r" + IntegerToString(k) + "_";
   int    ty  = ry + (rowH - g_lh) / 2;
   bool   drv = (i == g_driver);

   MakeRect(p + "z", x0 + 1, ry, pw - 2, rowH, rowBg);   // row background, also a click target

   if(!g_rows[i].ok)
     {
      DelCells(p);
      string why = StringFormat("%s isn't at this broker (tried %s). Add %s=BROKERSYMBOL to the symbol list.",
                                g_rows[i].name, g_rows[i].tried, g_rows[i].name);
      Cell(p + "s", cx, ty, g_rows[i].name, g_th.dim, why, ANCHOR_LEFT_UPPER, drv ? FONT_BOLD : FONT_MONO);
      Cell(p + "o", cx + CX(C_OPEN), ty, "N/A", g_th.dim, why, ANCHOR_LEFT_UPPER);
      return;
     }

   //--- OPEN: time to the cash close, highlighted in the final minutes
   bool open = g_rows[i].isOpen;
   bool hot  = false;
   string ot, otip;
   if(open)
     {
      int mins = (int)(((long)g_rows[i].sClose - (long)g_now + 59) / 60);
      hot  = (mins <= InpCloseWindowMin);
      ot   = MinsText(mins);
      otip = StringFormat("Cash session open until %s server, %s left.%s",
                          TimeToString(g_rows[i].sClose, TIME_MINUTES), ot,
                          hot ? " Final minutes: the window the research covers." : "");
     }
   else
     {
      ot = "shut";
      datetime no, nc;
      if(NextSession(g_rows[i], g_now, no, nc))
         otip = StringFormat("Cash session closed. Next open %s server (in %s).", DayTime(no),
                             MinsText((int)(((long)no - (long)g_now + 59) / 60)));
      else
         otip = "Cash session closed.";
     }
   string chip = p + "c";
   if(hot)
     {
      bool had = (ObjectFind(0, chip) >= 0);
      MakeRect(chip, cx + CX(C_OPEN) - CX(0.4), ry + 2, CX(5.0), rowH - 4, Mix(g_th.bg, g_th.accent, 0.30));
      if(!had)
         ObjectDelete(0, p + "o");               // recreate the text above the new chip
     }
   else
      ObjectDelete(0, chip);

   color off = g_th.closed;                      // values of a closed session
   Cell(p + "s", cx, ty, g_rows[i].name, open ? g_th.text : g_th.muted, SymTip(i),
        ANCHOR_LEFT_UPPER, drv ? FONT_BOLD : FONT_MONO);
   Cell(p + "o", cx + CX(C_OPEN), ty, ot, hot ? g_th.text : open ? g_th.muted : g_th.dim, otip,
        ANCHOR_LEFT_UPPER, hot ? FONT_BOLD : FONT_MONO);

   //--- SESS, T-H1, T-H4
   Cell(p + "v", cx + CX(C_SESS), ty, g_rows[i].sessOk ? StringFormat("%+.2f", g_rows[i].sess) : "--",
        !g_rows[i].sessOk ? g_th.dim : open ? ScaleColor(g_rows[i].sess, 1.5) : off,
        g_rows[i].p0Ok ? StringFormat("%s  P0 %s", g_tipSess,
                                      DoubleToString(g_rows[i].p0, SymDigits(g_rows[i].sym))) : g_tipSess);
   Cell(p + "1", cx + CX(C_TH1), ty, g_rows[i].th1Ok ? StringFormat("%+.1f", g_rows[i].th1) : "--",
        !g_rows[i].th1Ok ? g_th.dim : open ? ScaleColor(g_rows[i].th1, 3.0) : off, g_tipTH1);
   Cell(p + "4", cx + CX(C_TH4), ty, g_rows[i].th4Ok ? StringFormat("%+.1f", g_rows[i].th4) : "--",
        !g_rows[i].th4Ok ? g_th.dim : open ? ScaleColor(g_rows[i].th4, 3.0) : off, g_tipTH4);

   //--- REL and rank (open indices only)
   if(g_rows[i].relOk)
     {
      Cell(p + "r", cx + CX(C_REL), ty, StringFormat("%+.2f", g_rows[i].rel),
           ScaleColor(g_rows[i].rel, 1.0), g_tipRel);
      MakeLabel(p + "k", cx + CX(C_RANK), ty + (g_lh - g_lhs) * 3 / 4, IntegerToString(g_rows[i].rank),
                g_th.muted, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, g_tipRel);
     }
   else
     {
      Cell(p + "r", cx + CX(C_REL), ty, "\x2014", g_th.dim, g_tipRel);
      ObjectDelete(0, p + "k");
     }

   //--- STR5: amber when stretched
   bool stretched = g_rows[i].str5Ok && MathAbs(g_rows[i].str5) >= InpStretchZ;
   Cell(p + "x", cx + CX(C_STR5), ty, g_rows[i].str5Ok ? StringFormat("%+.1f", g_rows[i].str5) : "--",
        !g_rows[i].str5Ok ? g_th.dim : stretched ? (open ? g_th.warn : Mix(g_th.warn, off, 0.4))
                                                 : (open ? g_th.muted : off),
        g_tipStr5, ANCHOR_RIGHT_UPPER, stretched ? FONT_BOLD : FONT_MONO);

   //--- VOL: highlighted on high-volatility days
   bool highVol = g_rows[i].volOk && g_rows[i].vol >= InpHighVol;
   Cell(p + "w", cx + CX(C_VOL), ty, g_rows[i].volOk ? StringFormat("x%.1f", g_rows[i].vol) : "--",
        !g_rows[i].volOk ? g_th.dim : !open ? off : highVol ? g_th.accent : g_th.muted,
        g_tipVol, ANCHOR_RIGHT_UPPER, (highVol && open) ? FONT_BOLD : FONT_MONO);

   //--- STATE (+ "vs US")
   int st = g_rows[i].state;
   string label;
   color  sc;
   if(!Loaded(g_rows[i]))
     {
      label = "loading\x2026";
      sc    = g_th.muted;
     }
   else if(!open)
     {
      label = "\x2014";
      sc    = g_th.dim;
     }
   else
     {
      label = StateLabel(st);
      sc    = StateColor(st);
     }
   Cell(p + "t", cx + CX(C_STATE), ty, label, sc, g_tipState, ANCHOR_LEFT_UPPER,
        (st != ST_NONE && open) ? FONT_BOLD : FONT_MONO);
   if(open && Loaded(g_rows[i]) && VsUs(i, st))
      Cell(p + "u", cx + CX(C_STATE + StringLen(label) + 1), ty, "vs US", g_th.warn,
           "The US500 session points the other way: U.S. returns tend to lead other markets.",
           ANCHOR_LEFT_UPPER);
   else
      ObjectDelete(0, p + "u");
  }
//+------------------------------------------------------------------+
