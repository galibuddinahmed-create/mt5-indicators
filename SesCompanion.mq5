//+------------------------------------------------------------------+
//|                                              SesCompanion.mq5    |
//|  A companion panel for SmaEngulfScanner, top right by default:   |
//|  - when SES alerts: the pairs' alert window (07:00-15:00 London, |
//|    Monday to Friday) and each index's cash session (SES 1.45),   |
//|    open or closed, with the time left to close or until it opens;|
//|  - today's economic news (MT5's built-in calendar, high and      |
//|    medium impact) for SES's currencies: released ones with the   |
//|    actual against the forecast, coming ones with a countdown.    |
//|  Display only: no alerts, files or global variables.             |
//|  Copies of SES (keep in step): the alert-window inputs (same     |
//|  names and defaults), SES_INDICES and its index lookup           |
//|  (ResolveIndexRow and helpers). Sessions, aliases and daylight   |
//|  saving come from Include/IndexSessions.mqh, as in SES.          |
//|  Rows are led by words, each row's figure at its right; a click  |
//|  opens a detail box under the panel (FXVolIndex 1.03's style).   |
//|  Design notes: docs/SesCompanion.md.                             |
//|  1.14: SES 1.50's oil rows too (InpOil, SES_OIL: XTIUSD and      |
//|  XBRUSD), each with its session, 03:00-14:30 New York.           |
//|  1.15: MXN news again, with SES 1.53's USDMXN and EURMXN.        |
//|  1.16: SES 1.54's later start for USDMXN / EURMXN (the London    |
//|  open; InpMxnStartMinutes) in the pairs' detail box.             |
//|  1.17: no taller than the chart: only the news rows that fit are |
//|  shown (at most InpNewsRows; the rest scroll), and the detail    |
//|  box goes beside the panel when it fits neither under nor above. |
//|  1.18: JP225 and AUS200 gone with SES 1.56 (6 indices).          |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.25"
#define   SCP_VERSION "1.25"   // keep equal to #property version
#property description "SmaEngulfScanner's alert hours (the pairs' window and each index's cash session) and today's"
#property description "economic news for its currencies (MT5's calendar, high and medium impact). Click a row for details."
#property indicator_chart_window
#property indicator_plots 0

enum ENUM_SCP_NEWS
  {
   SCP_NEWS_HIGH   = 0,   // High impact only
   SCP_NEWS_MEDIUM = 1,   // High and medium
   SCP_NEWS_ALL    = 2    // All
  };

//--- inputs
input group "SmaEngulfScanner's alert hours (keep equal to its inputs)"
input bool   InpAlertWindow    = true;     // Alerts only Monday to Friday, around the London session
input bool   InpMondays        = true;     // Alerts on Mondays too
input string InpLondonOpen     = "08:00";  // London open, London time
input string InpLondonClose    = "16:00";  // London close, London time
input int    InpStartMinutes   = 60;       // Start alerts this many minutes before the London open
input int    InpStopBefore     = 60;       // ...and stop them this many minutes before the London close
input int    InpMxnStartMinutes = 0;       // USDMXN / EURMXN: start alerts this many minutes before the London open (SES 1.54)
input bool   InpIndices        = true;     // SES's indices (those the broker has)
input bool   InpOil            = true;     // SES's oil rows, XTIUSD and XBRUSD (those the broker has; SES 1.50)
input bool   InpIndexCashOnly  = true;     // Indices alert only in their cash session
input string InpSymbolSuffix   = "";       // Broker suffix, e.g. .cash (common ones are found anyway)
input group "News"
input bool          InpNews          = true;            // Today's economic news for SES's currencies
input ENUM_SCP_NEWS InpMinImportance = SCP_NEWS_MEDIUM; // News to show
input int           InpNewsRows      = 14;              // News rows shown (the rest scroll)
input int           InpNewsPast      = 3;               // Released events kept above the coming ones
input group "Phone sync (Market Hours app)"
input bool   InpPhoneExport     = true;                    // Save the calendar for the Market Hours phone app
input string InpPhoneCurrencies = "NOK,SEK,SGD,MXN,ZAR";   // Currencies to save (the ones ForexFactory lacks)
input group "Ledger sync (trade journal)"
input bool   InpLedgerExport       = true;                                         // Save the calendar for Ledger (calendar-ledger.json)
input string InpLedgerCurrencies   = "USD,EUR,GBP,JPY,AUD,NZD,CAD,CHF,SGD,MXN";    // Currencies to save for Ledger
input int    InpLedgerBack         = 35;                                           // Days before today (server date)
input int    InpLedgerAhead        = 14;                                           // Days after today (server date)
input int    InpLedgerBackfillDays = 0;                                            // One-time historical seed (>0 runs once on start, e.g. 180)
#include <DashGrid.mqh>            // 1.25: 3x2 single-chart dashboard dock layout

input group "Display"
input ENUM_DASH_SLOT   InpDashSlot   = DASH_OFF;      // Dashboard slot (0 = standalone)
input ENUM_BASE_CORNER InpCorner     = CORNER_RIGHT_UPPER; // Panel corner
input int              InpX          = 10;            // Gap from the chart's side (px)
input int              InpY          = 20;            // Gap from the chart's top / bottom (px)
input int              InpFontSize   = 9;             // Font size
input color            InpBgColor    = C'17,19,26';   // Panel background
input color            InpAccentColor = C'86,156,255'; // Accent (title bar)

#include <IndexSessions.mqh>       // index names, aliases, cash sessions and DST (shared with SES and IMM)

#define SES_INDICES   "US500,NAS100,US30,US2000,GER40,UK100"   // SmaEngulfScanner 1.56's
#define SES_OIL       "XTIUSD,XBRUSD"   // SmaEngulfScanner 1.50's oil rows
#define CCY_N         10
#define FONT_MONO     "Consolas"
#define FONT_BOLD     "Consolas Bold"
#define CLR_TEXT      C'226,229,237'
#define CLR_MUTED     C'128,134,152'
#define CLR_DIM       C'82,86,102'
#define CLR_WARN      C'245,166,35'
#define CLR_OPEN      C'38,190,120'
#define CLR_HIGH      C'240,84,84'
#define CLR_POS       C'38,190,120'
#define CLR_NEG       C'240,84,84'
#define CONTENT_CHARS 48.0
#define LABEL_CHARS   8.0
#define FIG_RIGHT     46.0       // figures end here (right-aligned)
#define MARK_AT       47.0       // the click mark, last column
#define DET_NONE      0
#define DET_ABOUT     1
#define DET_HOURS     2          // g_detIdx = the hours row
#define DET_NEWS      3          // g_detId  = the calendar value's id
#define DET_GAP       6          // px between the panel and the box
#define FETCH_EVERY   60         // s between calendar reads
#define FETCH_FAST    10         // s between reads after an event, until its actual is in
#define FAST_FOR      600        // s after an event's time that reads stay fast
#define EXPORT_DIR        "SesCompanion"
#define EXPORT_FILE       "SesCompanion\\calendar.json"          // in Terminal\Common\Files (phone app)
#define EXPORT_TMP        "SesCompanion\\calendar.tmp"
#define LEDGER_FILE       "SesCompanion\\calendar-ledger.json"   // in Terminal\Common\Files (Ledger)
#define LEDGER_TMP        "SesCompanion\\calendar-ledger.tmp"
#define EXPORT_EVERY      120        // s between calendar exports
#define EXPORT_BEAT       3600       // rewrite at least this often, so the app can tell the data is fresh
#define EXPORT_BACK       1          // days before today (server date)
#define EXPORT_AHEAD      10         // days after today

string g_ccy[CCY_N] = {"USD", "EUR", "GBP", "JPY", "AUD", "NZD", "CAD", "CHF", "SGD", "MXN"};   // SES's currencies (gold has no calendar)

struct HourRow
  {
   string      name;     // PAIRS, or the index's name (SES_INDICES)
   string      sym;      // the index's broker symbol
   bool        pairs;    // the pairs' alert window
   bool        always;   // alerts at any hour (InpAlertWindow / InpIndexCashOnly off)
   IXS_Session ss;
  };

struct NewsItem
  {
   ulong    id;          // MqlCalendarValue.id
   ulong    eventId;     // MqlCalendarEvent.id (1.24: shared with SesChart)
   datetime t;           // server time
   string   ccy;
   string   country;     // its code
   string   name;
   int      imp;         // 1 low, 2 medium, 3 high
   int      timeMode;    // ENUM_CALENDAR_EVENT_TIMEMODE
   long     act, fc, prev, rev;   // x 1e6, LONG_MIN = none
   int      unit;
   int      mult;
   int      digits;
   int      impact;      // ENUM_CALENDAR_EVENT_IMPACT of the actual
   string   url;
  };

string   g_prefix   = "SCP_";
HourRow  g_rows[];
int      g_nRows    = 0;
NewsItem g_news[];
int      g_nNews    = 0;
bool     g_calOk    = false;     // the last read worked for at least one currency
int      g_calErr   = 0;
bool     g_calLogged = false;
datetime g_lastFetch = 0;        // local time
datetime g_lastNewsPub = 0;      // local time of last red-news GV publish (1.24)
datetime g_fetchDay  = 0;        // local date of the last read
int      g_newsScroll = 0;       // rows moved from the automatic start
int      g_newsFit    = 14;      // 1.17: news rows that fit the chart's height (at most InpNewsRows)
ulong    g_visId[];              // news rows on screen -> value ids
int      g_lastShown = 0;        // news rows drawn last time
int      g_detail   = DET_NONE;
int      g_detIdx   = -1;
ulong    g_detId    = 0;
string   g_detKey   = "";
string   g_dlTitle  = "";
string   g_dlText[];
color    g_dlClr[];
int      g_dlN      = 0;
double   g_cw = 7.0;
int      g_lh = 16, g_lhs = 12, g_fs = 9, g_fsS = 7;
double   g_contentChars = CONTENT_CHARS;
double   g_figRight     = FIG_RIGHT;
double   g_markAt       = MARK_AT;
int      g_tx = 0, g_ty = 0, g_tw = 0, g_th = 0;
int      g_lastMx = 0, g_lastMy = 0, g_lastCW = 0, g_lastCH = 0;
string   g_bkName[];
string   g_bkUpper[];
datetime g_lastExport       = 0;      // local time of the last phone export attempt
datetime g_lastWritten      = 0;      // local time the phone file was last written
string   g_lastEvents       = "";     // the events part of the last phone file written
bool     g_expLogged        = false;
datetime g_lastLedgerExport = 0;      // local time of the last Ledger export attempt
datetime g_lastLedgerWrite  = 0;      // local time the Ledger file was last written
string   g_lastLedgerEvents = "";     // the events part of the last Ledger file written
bool     g_ledgerLogged     = false;
bool     g_ledgerBackfilled = false;  // one-time InpLedgerBackfillDays run completed
datetime g_ledgerSeededAt   = 0;      // local time backfill was written (kept on disk >= 1h)
bool     g_selfDeleting     = false;  // suppresses redundant OBJECT_DELETE redraw during collapse toggle

bool     g_booted      = false;
string   g_lastDrawSig = "";
bool     g_collapsed   = false;  // 1.20: header-only collapse toggle
int      g_hourMode    = 0;      // 1.21: 0 = Compact (grouped US/OIL), 1 = Open only, 2 = Full list
bool     g_highOnly    = false;  // 1.20: 1-click high-impact-only news filter
ulong    g_bannerId    = 0;      // 1.20: event id of the imminent high-impact banner
int      g_visH[];               // 1.20: visible hour row indices (representative row)
string   g_visHName[];           // 1.21: display label (e.g. "US IDX", "OIL" in Compact mode)
int      g_lastHShown  = 0;
int      g_rowH        = 20;     // 1.21: airy row height (g_lh + 4)

//+------------------------------------------------------------------+
string DrawSig()
  {
   long now = (long)TimeLocal();
   int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(InpDashSlot != DASH_OFF)
      DashEffectiveSize(InpDashSlot, g_lastCW, g_lastCH, cw, ch);
   return(StringFormat("%I64d|%d|%I64d|%d|%d|%I64u|%d|%d|%d|%d|%d|%d",
                       now / 60, g_nNews, (long)g_lastFetch,
                       g_detail, g_detIdx, g_detId,
                       g_collapsed ? 1 : 0, g_hourMode, g_highOnly ? 1 : 0, g_newsScroll,
                       cw, ch));
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpNewsRows < 1 || InpNewsPast < 0 || InpStartMinutes < 0 || InpStopBefore < 0 || InpMxnStartMinutes < 0
      || InpLedgerBack < 0 || InpLedgerAhead < 0 || InpLedgerBackfillDays < 0)
     {
      Print("SesCompanion: news rows 1 or more, released rows 0 or more, start / stop minutes and Ledger days 0 or more.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   ObjectsDeleteAll(0, g_prefix);             // a template may have saved a stale copy
   if(InpDashSlot != DASH_OFF)
      DashInitChart(InpDashSlot);
   else
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
   IndicatorSetString(INDICATOR_SHORTNAME, "SesCompanion");
   UpdateServerOffset();
   if(!BuildRows())
      return(INIT_PARAMETERS_INCORRECT);
   g_booted      = false;
   g_lastDrawSig = "";
   EventSetTimer(1);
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
int OnCalculate(const int rates_total, const int prev_calculated, const int begin, const double &price[])
  {
   return(rates_total);
  }

//+------------------------------------------------------------------+
void OnTimer()
  {
   bool force = !g_booted;
   if(!g_booted)
     {
      g_booted = true;
      FetchNews();
      if(InpPhoneExport)
         ExportCalendar();
      if(InpLedgerExport)
         ExportLedgerCalendar();
     }
   else
     {
      if(NeedFetch())
         FetchNews();
      else if((long)TimeLocal() - (long)g_lastNewsPub >= 15)
         PublishRedNews();
      if(InpPhoneExport && (long)TimeLocal() - (long)g_lastExport >= EXPORT_EVERY)
         ExportCalendar();
      if(InpLedgerExport && (long)TimeLocal() - (long)g_lastLedgerExport >= EXPORT_EVERY)
         ExportLedgerCalendar();
     }
   if(InpDashSlot != DASH_OFF)
     {
      int cw = 0, ch = 0;
      if(!DashChartSize(cw, ch))
         return;
     }
   string sig = DrawSig();
   if(force || sig != g_lastDrawSig || ObjectFind(0, g_prefix + "bg") < 0)
      DrawPanel();
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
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
        {
         g_newsScroll += (dparam > 0) ? -2 : 2;
         g_lastDrawSig = "";
         DrawPanel();
        }
      return;
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      if(InpDashSlot != DASH_OFF)
        {
         if(!DashNeedsResize(InpDashSlot, g_lastCW, g_lastCH))
            return;
        }
      if(DrawSig() != g_lastDrawSig)
         DrawPanel();
      return;
     }
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix + "bg" && !g_selfDeleting)
     {
      g_lastDrawSig = "";
      DrawPanel();
      return;
     }
   if(id == CHARTEVENT_OBJECT_CLICK && StringFind(sparam, g_prefix) == 0)
      OnPanelClick(sparam);
  }

//+------------------------------------------------------------------+
//| Rows: the pairs' window, then SES's indices this broker has, in   |
//| SES_INDICES order. False when the window's times can't be read.   |
//+------------------------------------------------------------------+
bool BuildRows()
  {
   g_nRows = 0;
   ArrayResize(g_rows, 1);
   g_rows[0].name   = "PAIRS";
   g_rows[0].sym    = "";
   g_rows[0].pairs  = true;
   g_rows[0].always = !InpAlertWindow;
   IXS_ResetSession(g_rows[0].ss);
   int o = ParseHHMM(InpLondonOpen), c = ParseHHMM(InpLondonClose);
   if(InpAlertWindow)
     {
      if(o < 0 || c < 0 || o - InpStartMinutes < 0 || c - InpStopBefore < 0
         || !ParseSessSpec("LON " + HHMM(o - InpStartMinutes) + "-" + HHMM(c - InpStopBefore), g_rows[0].ss))
        {
         Print("SesCompanion: London open and close must be times like 08:00 and 16:00, and the alert window must start after midnight.");
         return(false);
        }
     }
   g_nRows = 1;
   string list = InpIndices ? SES_INDICES : "";   // 1.14: then SES's oil rows
   if(InpOil)
      list += (list == "" ? "" : ",") + SES_OIL;
   if(list == "")
      return(true);

   LoadBrokerSymbols();
   string ix[];
   int    ni = StringSplit(list, ',', ix);
   string lacks = "";
   for(int i = 0; i < ni; i++)
     {
      int known = KnownIndex(ix[i]);
      string sym = ResolveIndex(ix[i], known);
      if(sym == "" || known < 0)
        {
         lacks += " " + ix[i];
         continue;
        }
      ArrayResize(g_rows, g_nRows + 1);
      g_rows[g_nRows].name   = ix[i];
      g_rows[g_nRows].sym    = sym;
      g_rows[g_nRows].pairs  = false;
      if(InpIndexCashOnly)
        {
         g_rows[g_nRows].always = false;
         IXS_ResetSession(g_rows[g_nRows].ss);
         ParseSessSpec(g_kSess[known], g_rows[g_nRows].ss);
        }
      else
        {
         g_rows[g_nRows].always = !InpAlertWindow;
         g_rows[g_nRows].ss     = g_rows[0].ss;
        }
      g_nRows++;
     }
   ArrayFree(g_bkName);
   ArrayFree(g_bkUpper);
   if(lacks != "")
      PrintFormat("SesCompanion: indices / oil not at this broker, left out:%s", lacks);
   return(true);
  }

//+------------------------------------------------------------------+
//| Index lookup: a copy of SmaEngulfScanner 1.42's ResolveIndexRow   |
//| (IndexMomentumMatrix's ResolveRow) and its helpers. "" = not      |
//| found. Only the name found is selected in Market Watch.           |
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
bool TrySymbol(const string name, string &sym)
  {
   bool custom = false;
   if(name == "" || !SymbolExist(name, custom))
      return(false);
   sym = name;
   return(true);
  }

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
string ResolveIndex(const string name, const int known)
  {
   string cands[];
   int nc = 0;
   AddCand(cands, nc, name);
   if(known >= 0)
     {
      AddCand(cands, nc, g_kName[known]);
      string a[];
      int na = StringSplit(g_kAlias[known], ',', a);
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
   if(sym != "" && !SymbolSelect(sym, true))
      return("");
   return(sym);
  }

//+------------------------------------------------------------------+
//| Sessions                                                          |
//+------------------------------------------------------------------+
// a window opening on a Monday that is off (InpMondays applies to both pairs and indices in SES)
bool MondayOff(const HourRow &r, const datetime srvOpen)
  {
   if(InpMondays)
      return(false);
   datetime gmt = (datetime)((long)srvOpen - g_srvOff);
   datetime lon = (datetime)((long)gmt + ZoneOffsetSec(Z_LON, DayStart(gmt)));
   MqlDateTime d;
   TimeToStruct(lon, d);
   return(d.day_of_week == 1);
  }

//+------------------------------------------------------------------+
bool LastRowSession(const HourRow &r, const datetime T, datetime &o, datetime &c)
  {
   datetime t = T;
   for(int k = 0; k < 3; k++)
     {
      if(!LastSession(r.ss, t, o, c))
         return(false);
      if(!MondayOff(r, o))
         return(true);
      t = (datetime)((long)o - 1);
     }
   return(false);
  }

//+------------------------------------------------------------------+
bool NextRowSession(const HourRow &r, const datetime T, datetime &o, datetime &c)
  {
   datetime t = T;
   for(int k = 0; k < 3; k++)
     {
      if(!NextSession(r.ss, t, o, c))
         return(false);
      if(!MondayOff(r, o))
         return(true);
      t = o;
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Row i now: true if its session is open (o, c = this session), else|
//| false with o, c = the next one (0 when none is known).            |
//+------------------------------------------------------------------+
bool RowOpen(const int i, datetime &o, datetime &c)
  {
   o = 0;
   c = 0;
   g_now = TimeTradeServer();
   datetime lo, lc;
   if(LastRowSession(g_rows[i], g_now, lo, lc) && g_now >= lo && g_now < lc)
     {
      o = lo;
      c = lc;
      return(true);
     }
   NextRowSession(g_rows[i], g_now, o, c);
   return(false);
  }

//+------------------------------------------------------------------+
// an open index session without a quote for IXS_QUOTE_STALE (a holiday)
bool NoQuotes(const int i)
  {
   if(g_rows[i].pairs || g_rows[i].sym == "")
      return(false);
   long last = SymbolInfoInteger(g_rows[i].sym, SYMBOL_TIME);
   return(last > 0 && (long)TimeTradeServer() - last > IXS_QUOTE_STALE);
  }

//+------------------------------------------------------------------+
//| Time helpers                                                      |
//+------------------------------------------------------------------+
// local PC time minus server time, in whole quarter hours
int LocalOff()
  {
   long off = (long)TimeLocal() - (long)TimeTradeServer();
   return((int)(MathRound(off / 900.0) * 900));
  }

//+------------------------------------------------------------------+
datetime ToLocal(const datetime srv)
  {
   return((datetime)((long)srv + LocalOff()));
  }

//+------------------------------------------------------------------+
// "1h18" / "28m" / "2d 3h"
string Left(const long secs)
  {
   long m = (secs + 59) / 60;
   if(m < 0)
      m = 0;
   if(m >= 48 * 60)
      return(StringFormat("%dd %dh", (int)(m / 1440), (int)((m % 1440) / 60)));
   return(MinsText((int)m));
  }

//+------------------------------------------------------------------+
// "Mon 17 Nov"
string DateText(const datetime t)
  {
   string wd[7]  = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
   string mo[12] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
   MqlDateTime d;
   TimeToStruct(t, d);
   return(StringFormat("%s %d %s", wd[d.day_of_week], d.day, mo[d.mon - 1]));
  }

//+------------------------------------------------------------------+
// a server time on the local clock: "17:30", or "Mon 17:30" when not today
string LocalWhen(const datetime srv)
  {
   datetime l = ToLocal(srv);
   if(DayStart(l) == DayStart(TimeLocal()))
      return(TimeToString(l, TIME_MINUTES));
   return(DayTime(l));
  }

//+------------------------------------------------------------------+
string Pad(const string s, const int n)
  {
   string r = s;
   while(StringLen(r) < n)
      r += " ";
   return(r);
  }

//+------------------------------------------------------------------+
string Cut(const string s, const int n)
  {
   if(StringLen(s) <= n)
      return(s);
   return(StringSubstr(s, 0, MathMax(1, n - 1)) + "\x2026");
  }

//+------------------------------------------------------------------+
//| News (MT5's economic calendar)                                    |
//+------------------------------------------------------------------+
int MinImportance()
  {
   switch(InpMinImportance)
     {
      case SCP_NEWS_HIGH: return(3);
      case SCP_NEWS_ALL:  return(1);
     }
   return(2);
  }

//+------------------------------------------------------------------+
int ImpOf(const ENUM_CALENDAR_EVENT_IMPORTANCE imp)
  {
   switch(imp)
     {
      case CALENDAR_IMPORTANCE_HIGH:     return(3);
      case CALENDAR_IMPORTANCE_MODERATE: return(2);
      case CALENDAR_IMPORTANCE_LOW:      return(1);
     }
   return(0);
  }

//+------------------------------------------------------------------+
//| Today's events (local midnight to midnight; the calendar's times  |
//| are trade-server time) for SES's currencies at InpMinImportance   |
//| or above, sorted by time, the more important first.               |
//+------------------------------------------------------------------+
void FetchNews()
  {
   g_lastFetch = TimeLocal();
   if(DayStart(g_lastFetch) != g_fetchDay)
      g_newsScroll = 0;                       // a new day starts at its automatic place
   g_fetchDay  = DayStart(g_lastFetch);
   if(!InpNews)
     {
      g_nNews = 0;
      return;
     }
   int      off  = LocalOff();
   datetime from = (datetime)((long)g_fetchDay - off);
   datetime to   = (datetime)((long)from + 86400);
   int      minI = MinImportance();
   NewsItem got[];
   int      n = 0;
   bool     anyOk = false;
   int      lastErr = 0;
   for(int c = 0; c < CCY_N; c++)
     {
      MqlCalendarValue v[];
      ResetLastError();
      CalendarValueHistory(v, from, to, NULL, g_ccy[c]);
      int err = GetLastError();
      int k   = ArraySize(v);
      if(err != 0 && k == 0)
        {
         lastErr = err;
         continue;
        }
      anyOk = true;
      for(int i = 0; i < k; i++)
        {
         MqlCalendarEvent ev;
         if(!CalendarEventById(v[i].event_id, ev))
            continue;
         int imp = ImpOf(ev.importance);
         if(imp < minI)
            continue;
         MqlCalendarCountry co;
         ArrayResize(got, n + 1);
         got[n].id       = v[i].id;
         got[n].eventId  = v[i].event_id;
         got[n].t        = v[i].time;
         got[n].ccy      = g_ccy[c];
         got[n].country  = CalendarCountryById(ev.country_id, co) ? co.code : "";
         got[n].name     = ev.name;
         got[n].imp      = imp;
         got[n].timeMode = (int)ev.time_mode;
         got[n].act      = v[i].actual_value;
         got[n].fc       = v[i].forecast_value;
         got[n].prev     = v[i].prev_value;
         got[n].rev      = v[i].revised_prev_value;
         got[n].unit     = (int)ev.unit;
         got[n].mult     = (int)ev.multiplier;
         got[n].digits   = (int)ev.digits;
         got[n].impact   = (int)v[i].impact_type;
         got[n].url      = ev.source_url;
         n++;
        }
     }
   for(int i = 1; i < n; i++)                 // by time, then the more important first
     {
      NewsItem key = got[i];
      int j = i - 1;
      while(j >= 0 && (got[j].t > key.t || (got[j].t == key.t && got[j].imp < key.imp)))
        {
         got[j + 1] = got[j];
         j--;
        }
      got[j + 1] = key;
     }
   ArrayResize(g_news, n);
   for(int i = 0; i < n; i++)
      g_news[i] = got[i];
   g_nNews  = n;
   g_calOk  = anyOk;
   g_calErr = lastErr;
   if(!anyOk && !g_calLogged)
     {
      PrintFormat("SesCompanion: MT5's economic calendar can't be read yet (error %d); trying again every %d s", lastErr, FETCH_FAST);
      g_calLogged = true;
     }
   if(anyOk)
      g_calLogged = false;
   PublishRedNews();
  }

//+------------------------------------------------------------------+
//| 1.24: publish active/upcoming RED (high-impact) news per         |
//| currency to terminal GVs for SesChart's chart warning            |
//| (SCP_RN_T_<CCY> UTC time, SCP_RN_E_<CCY> event_id,               |
//|  SCP_RN_N_<CCY> simultaneous count, SCP_RN_HB GMT heartbeat).    |
//+------------------------------------------------------------------+
void PublishRedNews()
  {
   g_lastNewsPub = TimeLocal();
   if(!InpNews || !g_calOk)
      return;
   datetime nowSrv = TimeTradeServer();
   for(int c = 0; c < CCY_N; c++)
     {
      string ccy = g_ccy[c];
      datetime bestT = 0;
      ulong    bestE = 0;
      int      bestN = 0;
      for(int i = 0; i < g_nNews; i++)
        {
         if(g_news[i].ccy != ccy || g_news[i].imp < 3 || g_news[i].timeMode != CALENDAR_TIMEMODE_DATETIME)
            continue;
         long left = (long)g_news[i].t - (long)nowSrv;
         if(left < -600)
            continue;
         if(left > 7200)
            break;
         if(bestT == 0)
           {
            bestT = g_news[i].t;
            bestE = g_news[i].eventId;
            bestN = 1;
           }
         else if(g_news[i].t == bestT)
            bestN++;
         else
            break;
        }
      string gT = "SCP_RN_T_" + ccy;
      string gE = "SCP_RN_E_" + ccy;
      string gN = "SCP_RN_N_" + ccy;
      if(bestT > 0)
        {
         GlobalVariableSet(gT, (double)ServerToUtc(bestT));
         GlobalVariableSet(gE, (double)bestE);
         GlobalVariableSet(gN, (double)bestN);
        }
      else
        {
         GlobalVariableSet(gT, 0.0);
         GlobalVariableSet(gE, 0.0);
         GlobalVariableSet(gN, 0.0);
        }
     }
   GlobalVariableSet("SCP_RN_HB", (double)TimeGMT());
  }

//+------------------------------------------------------------------+
//| Phone sync: the calendar for the Market Hours app                 |
//+------------------------------------------------------------------+
string JsonStr(const string text)
  {
   string r = text;
   StringReplace(r, "\\", "\\\\");
   StringReplace(r, "\"", "\\\"");
   StringReplace(r, "\r", " ");
   StringReplace(r, "\n", " ");
   StringReplace(r, "\t", " ");
   return("\"" + r + "\"");
  }

//+------------------------------------------------------------------+
// a trade-server time as Unix time (UTC), with the server's offset on that date
long ServerToUtc(const datetime srv)
  {
   return((long)srv - ServerOffsetAt(DayStart(srv)));
  }

//+------------------------------------------------------------------+
//| Writes InpPhoneCurrencies' events from yesterday to 10 days ahead |
//| (server dates), every importance but "none", with actual /        |
//| forecast / previous as the calendar shows them, to                |
//| Common\Files\SesCompanion\calendar.json. A PC task uploads it for |
//| the Market Hours app. The file is only rewritten when the events  |
//| change, or hourly so the app can see the data is fresh.          |
//+------------------------------------------------------------------+
bool ExportCalendarFile(const string currencies, const int backDays, const int aheadDays,
                        const string outFile, const string tmpFile, const string label,
                        datetime &lastWritten, string &lastEvents, bool &logged)
  {
   // Right after MT5 starts the server's clock isn't known yet, and the times would come out
   // as server time instead of UTC: wait for the connection, and take the offset fresh.
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
      return(false);
   UpdateServerOffset();
   string codes[];
   int nc = StringSplit(currencies, ',', codes);
   datetime today = DayStart(TimeTradeServer());
   datetime from  = (datetime)((long)today - (long)backDays * 86400);
   datetime to    = (datetime)((long)today + (long)(aheadDays + 1) * 86400);
   string items = "";
   int    n     = 0;
   bool   anyOk = false;
   for(int c = 0; c < nc; c++)
     {
      string code = Upper(Trim(codes[c]));
      if(code == "")
         continue;
      MqlCalendarValue v[];
      ResetLastError();
      CalendarValueHistory(v, from, to, NULL, code);
      int err = GetLastError();
      int k   = ArraySize(v);
      if(err != 0 && k == 0)
         continue;
      anyOk = true;
      for(int i = 0; i < k; i++)
        {
         MqlCalendarEvent ev;
         if(!CalendarEventById(v[i].event_id, ev))
            continue;
         int imp = ImpOf(ev.importance);
         if(imp < 1)
            continue;
         NewsItem e;
         e.unit   = (int)ev.unit;
         e.mult   = (int)ev.multiplier;
         e.digits = (int)ev.digits;
         MqlCalendarCountry co;
         string country = CalendarCountryById(ev.country_id, co) ? co.code : "";
         if(n > 0)
            items += ",\n";
         items += StringFormat("{\"id\":%I64u,\"ccy\":%s,\"country\":%s,\"name\":%s,\"imp\":%d,\"t\":%I64d,\"mode\":%d,",
                               v[i].id, JsonStr(code), JsonStr(country), JsonStr(ev.name), imp,
                               ServerToUtc(v[i].time), (int)ev.time_mode);
         items += StringFormat("\"actual\":%s,\"forecast\":%s,\"previous\":%s,\"revised\":%s}",
                               JsonStr(ValText(e, v[i].actual_value)), JsonStr(ValText(e, v[i].forecast_value)),
                               JsonStr(ValText(e, v[i].prev_value)), JsonStr(ValText(e, v[i].revised_prev_value)));
         n++;
        }
     }
   if(!anyOk)
      return(false);                          // the calendar isn't ready: keep the last file
   string events = StringFormat("\"from\":%I64d,\"to\":%I64d,\"events\":[\n%s]", ServerToUtc(from), ServerToUtc(to), items);
   if(events == lastEvents && (long)TimeLocal() - (long)lastWritten < EXPORT_BEAT)
      return(true);
   string body = StringFormat("{\"v\":1,\"source\":%s,\"server\":%s,\"generated\":%I64d,%s}\n",
                              JsonStr("MT5 calendar via SesCompanion " + SCP_VERSION),
                              JsonStr(AccountInfoString(ACCOUNT_SERVER)), (long)TimeGMT(), events);
   FolderCreate(EXPORT_DIR, FILE_COMMON);
   int h = FileOpen(tmpFile, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON, 0, CP_UTF8);
   if(h == INVALID_HANDLE)
     {
      if(!logged)
         PrintFormat("SesCompanion: can't write the %s calendar file (error %d)", label, GetLastError());
      logged = true;
      return(false);
     }
   FileWriteString(h, body);
   FileClose(h);
   if(!FileMove(tmpFile, FILE_COMMON, outFile, FILE_COMMON | FILE_REWRITE))
     {
      if(!logged)
         PrintFormat("SesCompanion: can't replace the %s calendar file (error %d)", label, GetLastError());
      logged = true;
      return(false);
     }
   logged      = false;
   lastEvents  = events;
   lastWritten = TimeLocal();
   return(true);
  }

void ExportCalendar()
  {
   bool ok = ExportCalendarFile(InpPhoneCurrencies, EXPORT_BACK, EXPORT_AHEAD,
                                EXPORT_FILE, EXPORT_TMP, "phone",
                                g_lastWritten, g_lastEvents, g_expLogged);
   g_lastExport = ok ? TimeLocal() : (datetime)((long)TimeLocal() - EXPORT_EVERY + 15);
  }

void ExportLedgerCalendar()
  {
   int back = InpLedgerBack;
   bool seed = (!g_ledgerBackfilled && InpLedgerBackfillDays > back);
   if(seed || (g_ledgerBackfilled && InpLedgerBackfillDays > back && g_ledgerSeededAt > 0 && (long)TimeLocal() - (long)g_ledgerSeededAt < 3600))
      back = InpLedgerBackfillDays;
   bool ok = ExportCalendarFile(InpLedgerCurrencies, back, InpLedgerAhead,
                                LEDGER_FILE, LEDGER_TMP, "Ledger",
                                g_lastLedgerWrite, g_lastLedgerEvents, g_ledgerLogged);
   g_lastLedgerExport = ok ? TimeLocal() : (datetime)((long)TimeLocal() - EXPORT_EVERY + 15);
   if(seed && ok)
     {
      g_ledgerBackfilled = true;
      g_ledgerSeededAt   = TimeLocal();
      PrintFormat("SesCompanion: seeded Ledger calendar %d days back to %d days ahead.", back, InpLedgerAhead);
     }
  }

//+------------------------------------------------------------------+
// time to read the calendar again: a new local day, the regular minute,
// faster while it isn't ready or an event's actual is still due
bool NeedFetch()
  {
   if(!InpNews)
      return(false);
   datetime now   = TimeLocal();
   long     since = (long)now - (long)g_lastFetch;
   if(DayStart(now) != g_fetchDay || since >= FETCH_EVERY)
      return(true);
   if(since < FETCH_FAST)
      return(false);
   if(!g_calOk)
      return(true);
   datetime srv = TimeTradeServer();
   for(int i = 0; i < g_nNews; i++)
     {
      long after = (long)srv - (long)g_news[i].t;
      if(after >= 0 && after <= FAST_FOR && g_news[i].act == LONG_MIN
         && (g_news[i].fc != LONG_MIN || g_news[i].prev != LONG_MIN))
         return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
// a calendar value (x 1e6) as the calendar shows it: digits, K / M / B / T, %
string ValText(const NewsItem &e, const long v)
  {
   if(v == LONG_MIN)
      return("");
   string s = DoubleToString(v / 1000000.0, MathMax(0, MathMin(4, e.digits)));
   switch(e.mult)
     {
      case CALENDAR_MULTIPLIER_THOUSANDS: s += "K"; break;
      case CALENDAR_MULTIPLIER_MILLIONS:  s += "M"; break;
      case CALENDAR_MULTIPLIER_BILLIONS:  s += "B"; break;
      case CALENDAR_MULTIPLIER_TRILLIONS: s += "T"; break;
     }
   if(e.unit == CALENDAR_UNIT_PERCENT)
      s += "%";
   return(s);
  }

//+------------------------------------------------------------------+
// the time column: local "17:30", or a word for all-day / tentative events
string NewsTime(const NewsItem &e)
  {
   if(e.timeMode == CALENDAR_TIMEMODE_DATE)
      return("day");
   if(e.timeMode == CALENDAR_TIMEMODE_NOTIME)
      return("  -");
   if(e.timeMode == CALENDAR_TIMEMODE_TENTATIVE)
      return("tent");
   return(TimeToString(ToLocal(e.t), TIME_MINUTES));
  }

//+------------------------------------------------------------------+
// the figure: "3.4% f 3.2%" once out, "in 2h48" before, "out" when it
// has no numbers (a speech), "due" while its actual is awaited
string NewsFig(const NewsItem &e, color &clr)
  {
   clr = CLR_MUTED;
   long left = (long)e.t - (long)TimeTradeServer();
   if(e.act != LONG_MIN)
     {
      if(e.impact == CALENDAR_IMPACT_POSITIVE)
         clr = CLR_POS;
      if(e.impact == CALENDAR_IMPACT_NEGATIVE)
         clr = CLR_NEG;
      return(ValText(e, e.act) + (e.fc != LONG_MIN ? " f " + ValText(e, e.fc) : ""));
     }
   if(e.timeMode != CALENDAR_TIMEMODE_DATETIME)
      return(e.fc != LONG_MIN ? "f " + ValText(e, e.fc) : "");
   if(left > 0)
     {
      clr = (left <= 900) ? CLR_WARN : CLR_MUTED;
      return("in " + Left(left));
     }
   return((e.fc != LONG_MIN || e.prev != LONG_MIN) ? "due" : "out");
  }

//+------------------------------------------------------------------+
// the first news row on screen: InpNewsPast released events above the
// first one still to come, moved by the scroll arrows
int NewsFirst()
  {
   if(g_nNews <= g_newsFit)
      return(0);
   datetime srv  = TimeTradeServer();
   int      next = g_nNews;
   for(int i = 0; i < g_nNews; i++)
      if(g_news[i].t > srv)
        {
         next = i;
         break;
        }
   int base  = next - InpNewsPast;
   int first = MathMax(0, MathMin(g_nNews - g_newsFit, base + g_newsScroll));
   g_newsScroll = first - base;               // so the arrows never run past either end
   return(first);
  }

//+------------------------------------------------------------------+
int NewsById(const ulong id)
  {
   for(int i = 0; i < g_nNews; i++)
      if(g_news[i].id == id)
         return(i);
   return(-1);
  }

//+------------------------------------------------------------------+
//| Clicks                                                            |
//+------------------------------------------------------------------+
void OnPanelClick(const string name)
  {
   string s = StringSubstr(name, StringLen(g_prefix));
   if(StringFind(s, "d_x") == 0)
     {
      g_detail = DET_NONE;
      DrawPanel();
      return;
     }
   if(StringFind(s, "d_") == 0)
      return;
   if(s == "min" || s == "min_t")
     {
      g_collapsed = !g_collapsed;
      if(g_collapsed) g_detail = DET_NONE;
      g_selfDeleting = true;
      ObjectsDeleteAll(0, g_prefix);
      g_selfDeleting = false;
      DrawPanel();
      return;
     }
   if(s == "s1_f" || s == "s1_f_t")
     {
      g_hourMode = (g_hourMode + 1) % 3;   // Compact -> Open -> Full
      DrawPanel();
      return;
     }
   if(s == "s2_imp" || s == "s2_imp_t")
     {
      if(InpMinImportance == SCP_NEWS_HIGH)
         return;
      g_highOnly = !g_highOnly;
      g_newsScroll = 0;
      DrawPanel();
      return;
     }
   if(StringFind(s, "bn_") == 0 && g_bannerId > 0)
     {
      if(g_detail == DET_NEWS && g_detId == g_bannerId)
         g_detail = DET_NONE;
      else
        {
         g_detail = DET_NEWS;
         g_detIdx = -1;
         g_detId  = g_bannerId;
        }
      DrawPanel();
      return;
     }
   if(s == "up" || s == "up_t" || s == "dn" || s == "dn_t")
     {
      g_newsScroll += (StringFind(s, "up") == 0) ? -3 : 3;
      DrawPanel();
      return;
     }
   int det = DET_NONE, idx = -1;
   ulong id = 0;
   if(StringFind(s, "hd_") == 0)
     {
      if(g_collapsed)
         return;
      det = DET_ABOUT;
     }
   else if(StringGetCharacter(s, 0) == 'h' || StringGetCharacter(s, 0) == 'n')
     {
      int us = StringFind(s, "_");
      if(us > 1)
        {
         int k = (int)StringToInteger(StringSubstr(s, 1, us - 1));
         if(StringGetCharacter(s, 0) == 'h' && k >= 0 && k < ArraySize(g_visH))
           {
            det = DET_HOURS;
            idx = g_visH[k];
           }
         if(StringGetCharacter(s, 0) == 'n' && k >= 0 && k < ArraySize(g_visId))
           {
            det = DET_NEWS;
            id  = g_visId[k];
           }
        }
     }
   if(det == DET_NONE)
      return;
   if(g_detail == det && g_detIdx == idx && g_detId == id)
      g_detail = DET_NONE;
   else
     {
      g_detail = det;
      g_detIdx = idx;
      g_detId  = id;
     }
   DrawPanel();
  }

//+------------------------------------------------------------------+
//| Drawing                                                           |
//+------------------------------------------------------------------+
void MeasureFont(const int fs = 0)
  {
   g_fs  = (fs > 0) ? fs : InpFontSize;
   g_fsS = MathMax(6, g_fs - 1);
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
   g_lhs = (TextGetSize("0", w, h) && h > 0) ? (int)h : (int)MathRound(g_lh * 0.85);
  }

//+------------------------------------------------------------------+
int CX(const double chars) { return((int)MathRound(chars * g_cw)); }

//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   t = MathMax(0.0, MathMin(1.0, t));
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound((ia & 0xFF) + (((ib & 0xFF) - (ia & 0xFF)) * t));
   int g  = (int)MathRound(((ia >> 8) & 0xFF) + ((((ib >> 8) & 0xFF) - ((ia >> 8) & 0xFF)) * t));
   int bl = (int)MathRound(((ia >> 16) & 0xFF) + ((((ib >> 16) & 0xFF) - ((ia >> 16) & 0xFF)) * t));
   return((color)(r | (g << 8) | (bl << 16)));
  }

//+------------------------------------------------------------------+
void MakeLabel(const string name, const int x, const int y, const string text, const color clr, const int fontSize,
               const string font = FONT_MONO, const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER,
               const string tip = "", const long zorder = 2)
  {
   if(text == "")
     {
      ObjectDelete(0, name);                  // an empty label shows "Label"
      return;
     }
   bool isNew = (ObjectFind(0, name) < 0);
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
   string tipVal = (tip == "") ? "\n" : tip;
   if(isNew || ObjectGetString(0, name, OBJPROP_TOOLTIP)    != tipVal)   ObjectSetString(0, name, OBJPROP_TOOLTIP, tipVal);
  }

//+------------------------------------------------------------------+
void MakeRect(const string name, const int x, const int y, const int w, const int h, const color bg,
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
// a row's figure: small, right-aligned at g_figRight
void Fig(const string name, const int cx, const int y, const string text, const color clr)
  {
   MakeLabel(name, cx + CX(g_figRight), y + (g_lh - g_lhs) * 3 / 4, text, clr, g_fsS, FONT_MONO,
             ANCHOR_RIGHT_UPPER, "Click for details");
  }

//+------------------------------------------------------------------+
// the click mark: a dim > , or an accent < while the row's box is open
void Mark(const string name, const int cx, const int y, const bool open)
  {
   MakeLabel(name, cx + CX(g_markAt), y, open ? "\x2039" : "\x203A", open ? InpAccentColor : CLR_DIM,
             g_fs, open ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, open ? "Click to close" : "Click for details");
  }

//+------------------------------------------------------------------+
//| 1.21: clean pill badge / button matching SmaEngulfScanner        |
//+------------------------------------------------------------------+
void MakePill(const string bgName, const string txtName,
              const int x, const int y, const int w, const int h,
              const color bg, const color bd, const string text, const color tc,
              const int fontSize, const string font, const string tip, const long z = 4)
  {
   bool bgNew = (ObjectFind(0, bgName) < 0);
   MakeRect(bgName, x, y, w, h, bg, bd, tip, z);
   if(bgNew && ObjectFind(0, txtName) >= 0)
      ObjectDelete(0, txtName);   // keep label newer in creation order so it paints above the pill rect
   int tx = x + w / 2;
   int ty = y + (h - (fontSize == g_fsS ? g_lhs : g_lh)) / 2;
   MakeLabel(txtName, tx, ty, text, tc, fontSize, font, ANCHOR_UPPER, tip, z + 1);
  }

//+------------------------------------------------------------------+
//| 1.20: find next upcoming HIGH-impact news within 2 hours (-1=none)|
//+------------------------------------------------------------------+
int NextImminentHigh()
  {
   if(!InpNews || !g_calOk || g_nNews <= 0)
      return(-1);
   datetime srv = TimeTradeServer();
   for(int i = 0; i < g_nNews; i++)
     {
      if(g_news[i].imp < 3 || g_news[i].timeMode != CALENDAR_TIMEMODE_DATETIME)
         continue;
      long left = (long)g_news[i].t - (long)srv;
      if(left > 0 && left <= 7200)
         return(i);
     }
   return(-1);
  }

//+------------------------------------------------------------------+
void DrawPanel()
  {
   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(chartW <= 0 || chartH <= 0)
      return;                                 // chart not laid out yet

   bool docked = (InpDashSlot != DASH_OFF);
   int  tx = 0, ty = 0, tw = 0, th = 0;
   if(docked)
     {
      if(!DashEffectiveSize(InpDashSlot, g_lastCW, g_lastCH, chartW, chartH))
         return;
      if(!DashTileRect(InpDashSlot, chartW, chartH, tx, ty, tw, th))
         return;
      g_tx = tx; g_ty = ty; g_tw = tw; g_th = th;
      g_lastCW = chartW; g_lastCH = chartH;
      g_collapsed = false;
      int fitFs = DashFitFont(InpFontSize, tw - 12, 46.0, FONT_MONO, 6);
      MeasureFont(fitFs);
     }
   else
      MeasureFont(InpFontSize);

   UpdateServerOffset();
   g_rowH        = docked ? (g_lh + (th < 280 ? 2 : 3)) : (g_lh + 4);
   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cBorder = Mix(cBg, clrWhite, 0.16);
   color cDiv    = Mix(cBg, clrWhite, 0.10);
   color cPillBg = Mix(cBg, clrWhite, 0.07);
   color cPillBd = Mix(cBg, clrWhite, 0.22);
   int   pad     = docked ? 6 : MathMax(7, CX(1.0));
   int   vpad    = docked ? 3 : MathMax(4, g_lh / 3);
   int   gap     = docked ? 3 : MathMax(5, g_lh / 3);
   int   W       = docked ? (tw - 2 * pad) : CX(CONTENT_CHARS);
   int   pw      = docked ? tw : (W + 2 * pad);
   if(docked)
     {
      g_contentChars = W / MathMax(1.0, g_cw);
      g_markAt       = g_contentChars - 1.0;
      g_figRight     = g_contentChars - 2.0;
     }
   else
     {
      g_contentChars = CONTENT_CHARS;
      g_figRight     = FIG_RIGHT;
      g_markAt       = MARK_AT;
     }
   int   pillH   = g_lhs + (docked ? 4 : 6);
   int   hdrH    = MathMax(g_lh, pillH) + 2 * vpad;

   string P   = g_prefix;
   string tip = "Click for details";
   bool right  = (!docked) && (InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER);
   bool bottom = (!docked) && (InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER);

   // Collapsed 1-line mode (1.20/1.21)
   if(g_collapsed)
     {
      int ph = hdrH + 2;
      int x0 = right ? MathMax(0, chartW - InpX - pw) : InpX;
      int y0 = bottom ? MathMax(0, chartH - InpY - ph) : InpY;
      int cx = x0 + pad;
      if(ObjectFind(0, P + "bg") < 0)
         ObjectsDeleteAll(0, P);
      MakeRect(P + "bg", x0, y0, pw, ph, cBg, cBorder);
      MakeRect(P + "hd_strip", x0 + 1, y0 + 1, pw - 2, hdrH, cHead, clrNONE, tip, 1);
      MakeRect(P + "hd_acc", x0 + 1, y0 + 1, 3, hdrH, InpAccentColor, clrNONE, tip, 1);
      int titleY = y0 + (hdrH - g_lh) / 2 + 1;
      datetime o0 = 0, c0 = 0;
      bool pOpen = (g_nRows > 0 && (g_rows[0].always || RowOpen(0, o0, c0)));
      MakeLabel(P + "hd_t", cx + 2, titleY, "SES HOURS + NEWS", clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      MakePill(P + "hd_st_b", P + "hd_st", cx + CX(18.5), y0 + (hdrH - pillH) / 2 + 1, CX(11.5), pillH,
               pOpen ? Mix(cBg, CLR_OPEN, 0.20) : cPillBg, pOpen ? CLR_OPEN : cPillBd,
               pOpen ? "PAIRS OPEN" : "CLOSED", pOpen ? CLR_OPEN : CLR_DIM, g_fsS, FONT_BOLD, tip, 3);
      datetime lt = TimeLocal();
      int minW = CX(3.0);
      MakeLabel(P + "hd_f", x0 + pw - pad - minW - 8, y0 + (hdrH - g_lhs) / 2 + 1,
                TimeToString(lt, TIME_MINUTES), CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
      MakePill(P + "min", P + "min_t", x0 + pw - pad - minW, y0 + (hdrH - pillH) / 2 + 1, minW, pillH,
               cPillBg, cPillBd, "+", clrWhite, g_fsS, FONT_BOLD, "Expand panel", 4);
      g_lastDrawSig = DrawSig();
      ChartRedraw();
      return;
     }

   // Build visible hour rows (1.21: Compact grouped / Open only / Full)
   ArrayResize(g_visH, 0);
   ArrayResize(g_visHName, 0);
   int nOpen = 0;
   bool addedUs = false, addedOil = false;
   for(int i = 0; i < g_nRows; i++)
     {
      datetime o = 0, c = 0;
      bool isOpen = (g_rows[i].always || RowOpen(i, o, c));
      if(isOpen) nOpen++;

      if(g_hourMode == 1 && !g_rows[i].pairs && !isOpen)
         continue;

      string dispName = g_rows[i].name;
      if(g_hourMode == 0 && !g_rows[i].pairs)
        {
         string nm = g_rows[i].name;
         if(nm == "US500" || nm == "NAS100" || nm == "US30" || nm == "US2000")
           {
            if(addedUs) continue;
            addedUs  = true;
            dispName = "US IDX";
           }
         else if(nm == "XTIUSD" || nm == "XBRUSD")
           {
            if(addedOil) continue;
            addedOil = true;
            dispName = "OIL";
           }
        }

      int nh = ArraySize(g_visH);
      ArrayResize(g_visH, nh + 1);
      ArrayResize(g_visHName, nh + 1);
      g_visH[nh]     = i;
      g_visHName[nh] = dispName;
     }
   int nVisH = ArraySize(g_visH);

   // Build filtered news indices (1.20: 1-click High-only filter)
   int filtNews[];
   ArrayResize(filtNews, 0);
   if(InpNews)
     {
      for(int i = 0; i < g_nNews; i++)
        {
         if(g_highOnly && g_news[i].imp < 3)
            continue;
         int nf = ArraySize(filtNews);
         ArrayResize(filtNews, nf + 1);
         filtNews[nf] = i;
        }
     }
   int nFiltNews = ArraySize(filtNews);

   // Imminent high-impact news banner (within 2h)
   int bnIdx = NextImminentHigh();
   g_bannerId = (bnIdx >= 0 ? g_news[bnIdx].id : 0);
   int bnH = (bnIdx >= 0) ? (g_rowH + (docked ? 2 : 4)) : 0;

   int secH  = MathMax(g_lh, pillH) + (docked ? 2 : 3);
   if(docked)
     {
      // keep at least 1 news row visible even if user switches hours to Full on a short tile
      int baseFixed = hdrH + (bnH > 0 ? bnH + gap : 0) + gap + secH
                      + (InpNews ? gap + 4 + secH + g_rowH : 0) + 4;
      int maxH = MathMax(1, (th - baseFixed) / g_rowH);
      if(nVisH > maxH)
         nVisH = maxH;
     }
   int fixed = hdrH + (bnH > 0 ? bnH + gap : 0) + gap + secH + nVisH * g_rowH
               + (InpNews ? gap + (docked ? 4 : 5) + secH : 0) + (docked ? 4 : pad);
   g_newsFit = docked
               ? MathMax(1, MathMin(InpNewsRows, (th - fixed) / g_rowH))
               : MathMax(1, MathMin(InpNewsRows, (chartH - 2 * InpY - fixed) / g_rowH));
   int nNewsRows = InpNews ? MathMin(g_newsFit, MathMax(1, nFiltNews)) : 0;
   int ph = docked ? th : (fixed + nNewsRows * g_rowH);
   int x0 = docked ? tx : (right ? MathMax(0, chartW - InpX - pw) : InpX);
   int y0 = docked ? ty : (bottom ? MathMax(0, chartH - InpY - ph) : InpY);
   int cx = x0 + pad;

   // objects draw in creation order: a new background means rebuilding the rest on top
   if(ObjectFind(0, P + "bg") < 0)
      ObjectsDeleteAll(0, P);
   ObjectDelete(0, P + "hd_st");
   ObjectDelete(0, P + "hd_st_b");
   MakeRect(P + "bg", x0, y0, pw, ph, cBg, cBorder);

   //--- title bar
   MakeRect(P + "hd_strip", x0 + 1, y0 + 1, pw - 2, hdrH - 1, cHead, clrNONE, tip, 1);
   MakeRect(P + "hd_acc", x0 + 1, y0 + 1, 3, hdrH - 1, InpAccentColor, clrNONE, tip, 1);
   int titleY = y0 + (hdrH - g_lh) / 2;
   MakeLabel(P + "hd_t", cx + 2, titleY, "SES HOURS + NEWS", clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
   datetime lt = TimeLocal();
   if(docked)
     {
      ObjectDelete(0, P + "min");
      ObjectDelete(0, P + "min_t");
      MakeLabel(P + "hd_f", x0 + pw - pad, y0 + (hdrH - g_lhs) / 2,
                DateText(lt) + " " + TimeToString(lt, TIME_MINUTES), CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
     }
   else
     {
      int minW = CX(3.0);
      int minX = x0 + pw - pad - minW;
      MakePill(P + "min", P + "min_t", minX, y0 + (hdrH - pillH) / 2, minW, pillH,
               cPillBg, cPillBd, "-", CLR_TEXT, g_fsS, FONT_BOLD, "Collapse panel", 4);
      MakeLabel(P + "hd_f", minX - 8, y0 + (hdrH - g_lhs) / 2,
                DateText(lt) + " " + TimeToString(lt, TIME_MINUTES), CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, tip, 3);
     }
   ObjectDelete(0, P + "hd_c");
   int y = y0 + hdrH;
   MakeRect(P + "div0", x0 + 1, y, pw - 2, 1, cDiv, clrNONE, "", 1);
   y += gap;

   //--- 1.20/1.21: imminent HIGH-impact news alert banner (0px when none within 2h)
   if(bnIdx >= 0)
     {
      long leftSec = (long)g_news[bnIdx].t - (long)TimeTradeServer();
      bool urgent  = (leftSec <= 900);
      color bnBase = urgent ? CLR_HIGH : CLR_WARN;
      color bnBg   = Mix(cBg, bnBase, urgent ? 0.24 : 0.14);
      color bnBd   = Mix(cBg, bnBase, urgent ? 0.65 : 0.45);
      string bnTip = "Upcoming high-impact news — click for details";
      MakeRect(P + "bn_bg", cx - CX(0.3), y, W + CX(0.6), bnH - 2, bnBg, bnBd, bnTip, 1);
      MakeRect(P + "bn_acc", cx - CX(0.3), y, 3, bnH - 2, bnBase, clrNONE, bnTip, 2);
      int bnMaxName = MathMax(10, (int)g_contentChars - 26);
      string bnTitle = "\x25CF NEXT HIGH: " + g_news[bnIdx].ccy + " " + Cut(g_news[bnIdx].name, bnMaxName);
      string bnRight = "in " + Left(leftSec);
      int by = y + (bnH - 2 - g_lhs) / 2;
      MakeLabel(P + "bn_t", cx + 6, by, bnTitle, urgent ? clrWhite : bnBase, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER, bnTip, 3);
      MakeLabel(P + "bn_f", x0 + pw - pad - 4, by, bnRight, urgent ? clrWhite : bnBase, g_fsS, FONT_BOLD, ANCHOR_RIGHT_UPPER, bnTip, 3);
      y += bnH + gap;
     }
   else
      ObjectsDeleteAll(0, P + "bn_");

   //--- alert hours section
   MakeLabel(P + "s1", cx, y + (secH - g_lhs) / 2, "WHEN SES ALERTS", CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER,
             "The pairs' alert window and each index's cash session. Click pill to cycle Compact / Open / Full.");
   string fTxt = (g_hourMode == 0) ? "Compact" : (g_hourMode == 1 ? StringFormat("Open %d", nOpen) : StringFormat("Full %d", g_nRows));
   int fW = CX(MathMax(StringLen(fTxt) + 2.2, 8.5));
   MakePill(P + "s1_f", P + "s1_f_t", x0 + pw - pad - fW, y + (secH - pillH) / 2, fW, pillH,
            g_hourMode == 1 ? Mix(cBg, InpAccentColor, 0.25) : cPillBg,
            g_hourMode == 1 ? InpAccentColor : cPillBd,
            fTxt, g_hourMode == 1 ? clrWhite : CLR_TEXT, g_fsS, FONT_BOLD,
            "Click to cycle: Compact (grouped) -> Open only -> Full list", 4);
   y += secH;
   for(int vi = 0; vi < nVisH; vi++)
     {
      DrawHourRow(vi, g_visH[vi], g_visHName[vi], cx, y, W);
      y += g_rowH;
     }
   for(int vi = nVisH; vi < g_lastHShown; vi++)
      ObjectsDeleteAll(0, P + "h" + (string)vi + "_");
   g_lastHShown = nVisH;

   //--- news section
   ArrayResize(g_visId, 0);
   if(InpNews)
     {
      y += gap;
      MakeRect(P + "div1", x0 + 1, y, pw - 2, 1, cDiv, clrNONE, "", 1);
      y += (docked ? 4 : 5);
      bool impLocked = (InpMinImportance == SCP_NEWS_HIGH);
      bool impHigh   = (g_highOnly || impLocked);
      string impLabel = impHigh ? "HIGH" : (InpMinImportance == SCP_NEWS_ALL ? "ALL" : "H+M");
      MakeLabel(P + "s2", cx, y + (secH - g_lhs) / 2, "NEWS today", CLR_MUTED, g_fsS, FONT_BOLD, ANCHOR_LEFT_UPPER,
                "MT5's economic calendar for SES's currencies today on your local clock.");
      int impW = CX(6.2);
      MakePill(P + "s2_imp", P + "s2_imp_t", cx + CX(11.5), y + (secH - pillH) / 2, impW, pillH,
               impHigh ? Mix(cBg, CLR_HIGH, 0.25) : Mix(cBg, InpAccentColor, 0.18),
               impHigh ? CLR_HIGH : InpAccentColor,
               impLabel, impHigh ? clrWhite : CLR_TEXT, g_fsS, FONT_BOLD,
               impLocked ? "High-impact only (set by input)" : "Click to toggle High-impact only / default impact", 4);

      bool scroll = (nFiltNews > g_newsFit);
      datetime srv = TimeTradeServer();
      int first = 0;
      if(scroll)
        {
         int next = nFiltNews;
         for(int i = 0; i < nFiltNews; i++)
            if(g_news[filtNews[i]].t > srv) { next = i; break; }
         int base = next - InpNewsPast;
         first = MathMax(0, MathMin(nFiltNews - g_newsFit, base + g_newsScroll));
         g_newsScroll = first - base;
        }
      else
         g_newsScroll = 0;

      string cnt = !g_calOk ? "loading" : (nFiltNews == 0 ? "none" : StringFormat("%d", nFiltNews)
                    + (scroll ? StringFormat(" (%d-%d)", first + 1, first + g_newsFit) : ""));
      int scW = CX(2.6);
      int cntRight = scroll ? (x0 + pw - pad - scW * 2 - 10) : (x0 + pw - pad);
      MakeLabel(P + "s2_f", cntRight, y + (secH - g_lhs) / 2, cnt, g_calOk ? CLR_MUTED : CLR_WARN,
                g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, "News count", 3);
      if(scroll)
        {
         int dnX = x0 + pw - pad - scW;
         int upX = dnX - scW - 4;
         int py  = y + (secH - pillH) / 2;
         MakePill(P + "up", P + "up_t", upX, py, scW, pillH, cPillBg, cPillBd, "\x25B2",
                  first > 0 ? CLR_TEXT : CLR_DIM, g_fsS, FONT_MONO, "Earlier news", 4);
         MakePill(P + "dn", P + "dn_t", dnX, py, scW, pillH, cPillBg, cPillBd, "\x25BC",
                  first + g_newsFit < nFiltNews ? CLR_TEXT : CLR_DIM, g_fsS, FONT_MONO, "Later news", 4);
        }
      else
        {
         ObjectDelete(0, P + "up"); ObjectDelete(0, P + "up_t");
         ObjectDelete(0, P + "dn"); ObjectDelete(0, P + "dn_t");
        }
      y += secH;

      int shown = 0;
      bool drewNowLine = false;
      bool sawPast = false;
      for(int fi = first; fi < nFiltNews && shown < g_newsFit; fi++, shown++)
        {
         int k = filtNews[fi];
         bool isPast = (g_news[k].t <= srv && g_news[k].timeMode == CALENDAR_TIMEMODE_DATETIME);
         if(isPast) sawPast = true;
         bool isFirstFuture = (!isPast && sawPast && !drewNowLine);
         if(isFirstFuture) drewNowLine = true;
         ArrayResize(g_visId, shown + 1);
         g_visId[shown] = g_news[k].id;
         DrawNewsRow(shown, k, cx, y, W, isFirstFuture);
         y += g_rowH;
        }
      if(shown == 0)
        {
         ObjectsDeleteAll(0, P + "n0_");
         string noneMsg = g_calOk ? (g_highOnly ? "No high-impact news today" : "No news at this impact today")
                                  : "Waiting for MT5 calendar";
         MakeLabel(P + "n0_v", cx, y + 2, Cut(noneMsg, (int)g_contentChars - 2), CLR_DIM, g_fs);
         shown = 1;
        }
      else
         ObjectDelete(0, P + "n0_v");
      for(int k = shown; k < g_lastShown; k++)
         ObjectsDeleteAll(0, P + "n" + (string)k + "_");
      g_lastShown = shown;
     }

   ObjectSetInteger(0, P + "bg", OBJPROP_YSIZE, ph);
   DrawDetail(x0, y0, pw, ph, chartH);
   g_lastDrawSig = DrawSig();
   ChartRedraw();
  }

//+------------------------------------------------------------------+
void DrawHourRow(const int slot, const int i, const string dispName, const int cx, const int y, const int W)
  {
   string P = g_prefix + "h" + (string)slot;
   string tip = "Click for details";
   datetime o = 0, c = 0;
   bool   open = g_rows[i].always ? true : RowOpen(i, o, c);
   bool   sel  = (g_detail == DET_HOURS && g_detIdx == i);
   string word, fig;
   color  wc, fc = CLR_MUTED;
   if(g_rows[i].always)
     {
      word = "ANY TIME";
      wc   = CLR_OPEN;
      fig  = g_rows[i].pairs ? "window off" : "cash-only off";
     }
   else if(open)
     {
      bool stale = NoQuotes(i);
      word = stale ? "STALE" : "OPEN";
      wc   = stale ? CLR_WARN : CLR_OPEN;
      fig  = "closes " + Left((long)c - (long)g_now);
      fc   = ((long)c - (long)g_now <= 1800) ? CLR_WARN : CLR_MUTED;
     }
   else
     {
      word = "closed";
      wc   = CLR_DIM;
      fig  = (o == 0) ? "" : ((long)o - (long)g_now < 12 * 3600 ? "opens " + Left((long)o - (long)g_now) : "opens " + LocalWhen(o));
     }
   string sess = g_rows[i].always ? "" : SessText(g_rows[i].ss);

   color rowBg = sel ? Mix(InpBgColor, InpAccentColor, 0.22)
                     : (open ? Mix(InpBgColor, CLR_OPEN, 0.06)
                             : ((slot % 2 == 1) ? Mix(InpBgColor, clrWhite, 0.025) : InpBgColor));
   color rowBd = sel ? InpAccentColor : clrNONE;
   int ty = y + (g_rowH - g_lh) / 2;

   MakeRect(P + "_hit", cx - CX(0.3), y, W + CX(0.6), g_rowH, rowBg, rowBd, tip, 1);
   MakeLabel(P + "_l", cx, ty, dispName, (g_rows[i].pairs || open) ? CLR_TEXT : CLR_MUTED, g_fs,
             (g_rows[i].pairs || open) ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);

   int figLeft = cx + CX(g_figRight) - CX(StringLen(fig) * 0.9) - 4;
   if(open)
     {
      int bW = CX(MathMax(StringLen(word) + 1.6, 5.6));
      int bH = g_lhs + 4;
      MakePill(P + "_pb", P + "_v", cx + CX(LABEL_CHARS), y + (g_rowH - bH) / 2, bW, bH,
               Mix(InpBgColor, wc, 0.22), Mix(InpBgColor, wc, 0.65), word, wc, g_fsS, FONT_BOLD, tip, 2);
      int sx = cx + CX(LABEL_CHARS) + bW + 6;
      if(InpDashSlot == DASH_OFF || sx + CX(StringLen(sess) * 0.85) < figLeft)
         MakeLabel(P + "_s", sx, y + (g_rowH - g_lhs) / 2, sess, CLR_DIM, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      else
         ObjectDelete(0, P + "_s");
     }
   else
     {
      ObjectDelete(0, P + "_pb");
      MakeLabel(P + "_v", cx + CX(LABEL_CHARS), ty, word, wc, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      int sx = cx + CX(LABEL_CHARS + 7.2);
      if(InpDashSlot == DASH_OFF || sx + CX(StringLen(sess) * 0.85) < figLeft)
         MakeLabel(P + "_s", sx, y + (g_rowH - g_lhs) / 2, sess, CLR_DIM, g_fsS, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      else
         ObjectDelete(0, P + "_s");
     }

   Fig(P + "_f", cx, ty, fig, fc);
   Mark(P + "_c", cx, ty, sel);
  }

//+------------------------------------------------------------------+
void DrawNewsRow(const int row, const int k, const int cx, const int y, const int W, const bool nowLine = false)
  {
   string P   = g_prefix + "n" + (string)row;
   string tip = "Click for details";
   color  fc;
   string fig  = NewsFig(g_news[k], fc);
   datetime srv = TimeTradeServer();
   bool   past = (g_news[k].t <= srv && g_news[k].timeMode == CALENDAR_TIMEMODE_DATETIME);
   long   left = (long)g_news[k].t - (long)srv;
   bool   soonHigh = (!past && g_news[k].imp >= 3 && left > 0 && left <= 1800);
   bool   sel  = (g_detail == DET_NEWS && g_detId == g_news[k].id);
   color  nc   = past ? CLR_MUTED : (g_news[k].imp >= 3 ? CLR_TEXT : Mix(CLR_TEXT, CLR_MUTED, 0.35));
   int    nameAt = 13;                                         // "17:30 * USD  " then the name
   int    room   = (int)g_figRight - nameAt - (int)MathCeil(StringLen(fig) * 0.9) - 1;
   int    ty     = y + (g_rowH - g_lh) / 2;

   color rowBg = sel ? Mix(InpBgColor, InpAccentColor, 0.22)
                     : (soonHigh ? Mix(InpBgColor, CLR_HIGH, 0.14)
                                 : ((row % 2 == 1) ? Mix(InpBgColor, clrWhite, 0.025) : InpBgColor));
   color rowBd = sel ? InpAccentColor : clrNONE;

   MakeRect(P + "_hit", cx - CX(0.3), y, W + CX(0.6), g_rowH, rowBg, rowBd, tip, 1);
   if(nowLine)
      MakeRect(P + "_now", cx - CX(0.3), y, W + CX(0.6), 1, InpAccentColor, clrNONE, "Upcoming news below", 3);
   else
      ObjectDelete(0, P + "_now");

   MakeLabel(P + "_t", cx, ty, NewsTime(g_news[k]), past ? CLR_DIM : CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(P + "_m", cx + CX(6), ty, g_news[k].imp >= 3 ? "\x25CF" : (g_news[k].imp == 2 ? "\x00B7" : ""),
             g_news[k].imp >= 3 ? CLR_HIGH : CLR_MUTED, g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(P + "_cc", cx + CX(8), ty, g_news[k].ccy, past ? CLR_MUTED : CLR_TEXT, g_fs,
             g_news[k].imp >= 3 && !past ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);
   MakeLabel(P + "_nm", cx + CX(nameAt), ty, Cut(g_news[k].name, MathMax(6, room)), nc, g_fs, FONT_MONO,
             ANCHOR_LEFT_UPPER, tip);
   Fig(P + "_f", cx, ty, fig, fc);
   Mark(P + "_c", cx, ty, sel);
  }

//+------------------------------------------------------------------+
//| Detail box (FXVolIndex 1.03's)                                    |
//+------------------------------------------------------------------+
void DL(const string text, const color clr = CLR_TEXT)
  {
   ArrayResize(g_dlText, g_dlN + 1);
   ArrayResize(g_dlClr, g_dlN + 1);
   g_dlText[g_dlN] = text;
   g_dlClr[g_dlN]  = clr;
   g_dlN++;
  }

//+------------------------------------------------------------------+
void KV(const string label, const string value, const color clr = CLR_TEXT)
  {
   DL(Pad(label, 10) + value, clr);
  }

//+------------------------------------------------------------------+
void DLWrap(const string text, const color clr = CLR_MUTED)
  {
   int    maxC = MathMax(20, (int)g_contentChars - 1);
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
// when SES's USDMXN / EURMXN alerts start, London time (1.16): "08:00"
string MxnStartHHMM()
  {
   int o = ParseHHMM(InpLondonOpen), s = InpStartMinutes < InpMxnStartMinutes ? InpStartMinutes : InpMxnStartMinutes;
   return(o < 0 ? InpLondonOpen : HHMM(o - s));
  }

//+------------------------------------------------------------------+
void DetAbout()
  {
   g_dlTitle = "ABOUT";
   DLWrap("When SmaEngulfScanner alerts, and today's economic news for its currencies. Display only: nothing pops up.", CLR_TEXT);
   DL("");
   KV("Pairs", InpAlertWindow ? SessText(g_rows[0].ss) + ", " + (InpMondays ? "Monday" : "Tuesday") + " to Friday"
                              : "any hour (window off)");
   if(InpAlertWindow)
      KV("", StringFormat("(%d min before the %s open to %d min before", InpStartMinutes, InpLondonOpen, InpStopBefore), CLR_MUTED);
   if(InpAlertWindow)
      KV("", "the " + InpLondonClose + " close, London time)", CLR_MUTED);
   if(InpAlertWindow)
      KV("MXN pairs", "from " + MxnStartHHMM() + " London (SES 1.54)");
   KV("Indices", InpIndexCashOnly ? "each in its own cash session" : "the pairs' hours (cash-only off)");
   KV("News", "MT5's calendar, today on this PC's clock");
   DL("");
   DLWrap("These copy SmaEngulfScanner's own inputs. If you change its alert window there, change it here too: one indicator can't read another's settings.");
   DL("");
   int off = LocalOff() / 60;
   KV("Clock", StringFormat("local = MT5 %s%d h%s", off < 0 ? "-" : "+", MathAbs(off) / 60,
                            MathAbs(off) % 60 != 0 ? StringFormat(" %02d", MathAbs(off) % 60) : ""), CLR_MUTED);
   KV("Version", "SesCompanion " + SCP_VERSION, CLR_MUTED);
  }

//+------------------------------------------------------------------+
void DetHours(const int i)
  {
   if(i < 0 || i >= g_nRows)
      return;
   g_dlTitle = g_rows[i].pairs ? "PAIRS: SES'S ALERT WINDOW"
               : g_rows[i].name + (StringFind("," + SES_OIL + ",", "," + g_rows[i].name + ",") >= 0 ? ": SESSION" : ": CASH SESSION");
   if(g_rows[i].always)
     {
      DLWrap(g_rows[i].pairs ? "The alert window is off: SES alerts the pairs at any hour."
                             : "Cash-only is off: SES alerts this index in the pairs' hours.", CLR_TEXT);
      return;
     }
   datetime o = 0, c = 0;
   bool open = RowOpen(i, o, c);
   KV("Session", SessText(g_rows[i].ss) + (g_rows[i].pairs ? " (London time)" : " (exchange time)"));
   if(o != 0)
      KV("Local", TimeToString(ToLocal(o), TIME_MINUTES) + "-" + TimeToString(ToLocal(c), TIME_MINUTES)
         + "  " + DateText(ToLocal(o)), CLR_TEXT);
   if(open)
      KV("Now", "OPEN, closes in " + Left((long)c - (long)g_now) + (NoQuotes(i) ? ", but no quotes (holiday?)" : ""), CLR_OPEN);
   else if(o != 0)
      KV("Now", "closed, opens " + LocalWhen(o) + " local (in " + Left((long)o - (long)g_now) + ")", CLR_MUTED);
   if(!g_rows[i].pairs)
      KV("Symbol", g_rows[i].sym, CLR_MUTED);
   DL("");
   if(g_rows[i].pairs)
     {
      DLWrap("SES alerts a BUY / SELL on the pairs only in this window, Monday" + string(InpMondays ? "" : " off,") + " to Friday, with London's daylight saving.");
      DLWrap("USDMXN and EURMXN start later, at " + MxnStartHHMM() + " London (SES 1.54).");
     }
   else
      DLWrap("SES alerts a BUY / SELL on " + g_rows[i].name + " only in this session, Monday to Friday, when IndexMomentumMatrix's momentum points that way.");
  }

//+------------------------------------------------------------------+
void DetNews(const ulong id)
  {
   int k = NewsById(id);
   if(k < 0)
     {
      g_dlTitle = "NEWS";
      DL("No longer in today's list.", CLR_MUTED);
      return;
     }
   NewsItem e = g_news[k];
   g_dlTitle = e.ccy + "  " + Cut(e.name, (int)CONTENT_CHARS - 9);
   if(StringLen(e.name) > (int)CONTENT_CHARS - 9)
      DLWrap(e.name, CLR_TEXT);
   KV("Country", e.country + " (" + e.ccy + ")");
   KV("Impact", e.imp >= 3 ? "HIGH" : (e.imp == 2 ? "medium" : "low"), e.imp >= 3 ? CLR_HIGH : CLR_TEXT);
   string when = (e.timeMode == CALENDAR_TIMEMODE_DATETIME) ? TimeToString(ToLocal(e.t), TIME_MINUTES) + " local, "
                 + TimeToString(e.t, TIME_MINUTES) + " MT5" : (e.timeMode == CALENDAR_TIMEMODE_DATE ? "during the day"
                 : (e.timeMode == CALENDAR_TIMEMODE_TENTATIVE ? "tentative" : "no time given"));
   KV("Time", when);
   long left = (long)e.t - (long)TimeTradeServer();
   if(e.timeMode == CALENDAR_TIMEMODE_DATETIME && left > 0)
      KV("", "in " + Left(left), left <= 900 ? CLR_WARN : CLR_MUTED);
   color ac;
   NewsFig(e, ac);
   if(e.act != LONG_MIN)
      KV("Actual", ValText(e, e.act) + (e.impact == CALENDAR_IMPACT_POSITIVE ? "  good for " + e.ccy
                                        : (e.impact == CALENDAR_IMPACT_NEGATIVE ? "  bad for " + e.ccy : "")), ac);
   if(e.fc != LONG_MIN)
      KV("Forecast", ValText(e, e.fc));
   if(e.prev != LONG_MIN)
      KV("Previous", ValText(e, e.prev) + (e.rev != LONG_MIN && e.rev != e.prev ? ", revised " + ValText(e, e.rev) : ""));
   if(e.act == LONG_MIN && e.fc == LONG_MIN && e.prev == LONG_MIN)
      KV("Values", "none (a speech or a meeting)", CLR_MUTED);
   if(e.url != "")
     {
      DL("");
      DLWrap("Source: " + e.url, CLR_MUTED);
     }
  }

//+------------------------------------------------------------------+
//| The box goes under the panel, or above it when it doesn't fit;    |
//| 1.17: beside it when it fits neither, left of a right-side one.  |
//| its objects (SCP_d_*) are rebuilt only when its text changes.     |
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
   g_dlN = 0;
   g_dlTitle = "";
   switch(g_detail)
     {
      case DET_ABOUT: DetAbout();         break;
      case DET_HOURS: DetHours(g_detIdx); break;
      case DET_NEWS:  DetNews(g_detId);   break;
     }
   string key = StringFormat("%d|%d|%d|%d|%d|", x0, y0, pw, ph, chartH) + g_dlTitle;
   for(int i = 0; i < g_dlN; i++)
      key += "|" + g_dlText[i];
   if(key == g_detKey && ObjectFind(0, P + "bg") >= 0)
      return;
   g_detKey = key;
   ObjectsDeleteAll(0, P);

   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cBorder = Mix(cBg, clrWhite, 0.16);
   int pad  = MathMax(5, CX(0.8));
   int vpad = MathMax(2, g_lh / 4);
   int hdrH = g_lh + 2 * vpad;
   int bh   = hdrH + vpad + g_dlN * g_lh + pad;
   int y    = y0 + ph + DET_GAP;
   int bx   = x0;
   if(InpDashSlot != DASH_OFF)
     {
      int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      if(y + bh > chartH - DASH_PAD)
         y = MathMax(DASH_PAD, MathMin(y0 + hdrH, chartH - DASH_PAD - bh));
      bx = MathMax(DASH_PAD, MathMin(x0, chartW - DASH_PAD - pw));
     }
   else if(y + bh > chartH)
     {
      if(y0 - DET_GAP - bh >= 0)
         y = y0 - DET_GAP - bh;
      else                                    // 1.17: beside the panel, as low as fits
        {
         bx = (x0 - DET_GAP - pw >= 0) ? x0 - DET_GAP - pw : x0 + pw + DET_GAP;
         y  = MathMax(0, MathMin(y0, chartH - bh));
        }
     }
   int cx = bx + pad;
   int rx = cx + pw - 2 * pad;
   long z0 = (InpDashSlot != DASH_OFF) ? 20 : 3;
   MakeRect(P + "bg",  bx, y, pw, bh, cBg, cBorder, "", z0);
   MakeRect(P + "hd",  bx + 1, y + 1, pw - 2, hdrH - 1, cHead, clrNONE, "", z0);
   MakeRect(P + "acc", bx + 1, y + 1, 3, hdrH - 1, InpAccentColor, clrNONE, "", z0);
   MakeLabel(P + "t", cx, y + vpad, g_dlTitle, clrWhite, g_fs, FONT_BOLD, ANCHOR_LEFT_UPPER, "", z0 + 1);
   MakeRect(P + "xr", rx - CX(2.2), y + 1, CX(2.6), hdrH - 1, cHead, clrNONE, "Close", z0 + 1);
   MakeLabel(P + "x", rx, y + vpad, "\x00D7", CLR_TEXT, g_fs, FONT_BOLD, ANCHOR_RIGHT_UPPER, "Close", z0 + 2);
   int ly = y + hdrH + vpad;
   for(int i = 0; i < g_dlN; i++)
     {
      MakeLabel(P + "l" + (string)i, cx, ly, g_dlText[i], g_dlClr[i], g_fs, FONT_MONO, ANCHOR_LEFT_UPPER, "", z0 + 1);
      ly += g_lh;
     }
  }
//+------------------------------------------------------------------+
