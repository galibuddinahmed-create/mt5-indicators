//+------------------------------------------------------------------+
//|                                               SessionSpreads.mq5  |
//|   Measures the spread a list of symbols really quotes, from every |
//|   tick (bid / ask change) of the last InpDays weekdays, by        |
//|   session: Asia, London, London + New York, New York afternoon    |
//|   and the rollover hour. Each quote counts for as long as it      |
//|   stood (time-weighted, at most 10 minutes), so a figure is the   |
//|   spread you'd see at a random moment in that session.            |
//|   SpreadAudit reads the M1 bars' one spread per bar, which reads  |
//|   low for variable spreads; this reads every quote.               |
//|   Writes Common\Files\SessionSpreads\<server>_summary.csv and     |
//|   <server>_hourly.csv and prints a table in the Experts tab.      |
//|   Read-only: no orders, no chart changes. Symbols it adds to      |
//|   Market Watch are removed again.                                 |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.00"
#property script_show_inputs

input string InpSymbols    = "AUDSGD,CHFSGD,EURSGD,GBPSGD,NZDSGD,SGDJPY,USDSGD,XAUUSD,XAUEUR,XAUAUD,USDMXN,EURMXN,GBPMXN,MXNJPY,USDZAR,EURZAR,GBPZAR,ZARJPY,CHFNOK,EURNOK,GBPNOK,NOKJPY,USDNOK"; // Symbols to measure
input string InpCompare    = "EURUSD,GBPJPY"; // Reference symbols, for comparison
input int    InpDays       = 10;              // Weekdays of ticks (completed days)
input double InpCommission = 0.0;             // Commission per lot, round trip, account currency (0 = none)
input int    InpWaitSec    = 60;              // Max seconds to wait for one day's ticks

#define SS_VERSION "1.00"         // keep equal to #property version
#define SS_FOLDER  "SessionSpreads"
#define MAXPTS    20000          // spreads above this many points share the top bin
#define NB        20001          // MAXPTS + 1
#define CAP_MS    600000         // a quote counts for at most 10 minutes
#define NSES      5
#define S_ASIA    0              // 18:00 New York to 07:00 London
#define S_LON     1              // 07:00 to 13:00 London
#define S_LONNY   2              // 13:00 London to 12:00 New York
#define S_NYPM    3              // 12:00 to 17:00 New York
#define S_ROLL    4              // 17:00 to 18:00 New York, the rollover hour
#define B_USUAL   5              // every session but the rollover hour
#define B_HOUR    6              // + London hour 0..23
#define NBK       30

double g_w[];                    // NBK * NB: time (ms) per bucket and spread (points)
double g_sum[NBK];               // spread (points) x time
double g_tot[NBK];               // time (ms)
long   g_q[NBK];                 // quotes
int    g_srvOff    = 0;          // server minus GMT, now
bool   g_srvNyRule = false;      // server is GMT+2 / GMT+3 with U.S. DST (New York close)

string g_line[];                 // table rows for the Experts tab
double g_key[];                  // their sort key: cost as a % of the daily ATR

//+------------------------------------------------------------------+
void OnStart()
  {
   string syms[];
   bool   refs[];
   AddList(InpSymbols, false, syms, refs);
   AddList(InpCompare, true, syms, refs);
   int ns = ArraySize(syms);
   if(ns == 0)
     {
      Print("SessionSpreads: no symbols given");
      return;
     }

   UpdateServerOffset();
   datetime days[];
   LastWeekdays(MathMax(1, InpDays), days);
   int nd = ArraySize(days);

   string server = SafeName(AccountInfoString(ACCOUNT_SERVER));
   string ccy    = AccountInfoString(ACCOUNT_CURRENCY);
   string fs     = SS_FOLDER + "\\" + server + "_summary.csv";
   string fhr    = SS_FOLDER + "\\" + server + "_hourly.csv";
   int hs = FileOpen(fs, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   int hh = FileOpen(fhr, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(hs == INVALID_HANDLE || hh == INVALID_HANDLE)
     {
      PrintFormat("SessionSpreads: cannot create the files in Common\\Files\\%s (error %d)", SS_FOLDER, GetLastError());
      if(hs != INVALID_HANDLE)
         FileClose(hs);
      if(hh != INVALID_HANDLE)
         FileClose(hh);
      return;
     }
   FileWrite(hs, "symbol", "reference", "status", "digits", "point", "pip", "days", "quotes_per_day",
             "usual_med", "usual_mean", "usual_p90",
             "asia_med", "asia_mean", "asia_p90",
             "london_med", "london_mean", "london_p90",
             "lon_ny_med", "lon_ny_mean", "lon_ny_p90",
             "ny_pm_med", "ny_pm_mean", "ny_pm_p90",
             "rollover_med", "rollover_mean", "rollover_p90",
             "spread_cost_per_lot_" + ccy, "commission_per_lot_" + ccy,
             "daily_atr_pips", "cost_pct_daily_atr");
   FileWrite(hh, "symbol", "london_hour", "quotes_per_day", "med", "mean", "p90");

   ArrayResize(g_w, NBK * NB);
   string stuck[];                                // added to Market Watch, not removed yet
   string missing = "";
   for(int i = 0; i < ns && !IsStopped(); i++)
     {
      string sym    = syms[i];
      bool   custom = false;
      if(!SymbolExist(sym, custom))
        {
         FileWrite(hs, sym, refs[i] ? 1 : 0, "not at this broker");
         missing += (missing == "" ? "" : ", ") + sym;
         continue;
        }
      bool inWatch = (bool)SymbolInfoInteger(sym, SYMBOL_SELECT);
      if(!inWatch)
         SymbolSelect(sym, true);

      MeasureSymbol(sym, refs[i], i + 1, ns, days, hs, hh);

      if(!inWatch && !SymbolSelect(sym, false))
        {
         int k = ArraySize(stuck);
         ArrayResize(stuck, k + 1);
         stuck[k] = sym;
        }
     }
   FileClose(hs);
   FileClose(hh);
   Comment("");

   // a symbol whose history is still being written can refuse to leave Market Watch: try again
   string left = "";
   for(int k = 0; k < ArraySize(stuck); k++)
     {
      bool gone = false;
      for(int t = 0; t < 10 && !gone; t++)
        {
         gone = SymbolSelect(stuck[k], false);
         if(!gone)
            Sleep(200);
        }
      if(!gone)
         left += (left == "" ? "" : ", ") + stuck[k];
     }

   PrintTable(server, days, nd, ccy);
   if(missing != "")
      PrintFormat("SessionSpreads: not at this broker: %s", missing);
   if(left != "")
      PrintFormat("SessionSpreads: couldn't remove these from Market Watch (remove by hand): %s", left);
   PrintFormat("SessionSpreads: wrote %s\\Files\\%s and %s", TerminalInfoString(TERMINAL_COMMONDATA_PATH), fs,
               server + "_hourly.csv");
  }
//+------------------------------------------------------------------+
//| Reads every day's ticks for one symbol and writes its rows.       |
//+------------------------------------------------------------------+
void MeasureSymbol(const string sym, const bool ref, const int idx, const int ns, const datetime &days[],
                   const int hs, const int hh)
  {
   ArrayInitialize(g_w, 0.0);
   ArrayInitialize(g_sum, 0.0);
   ArrayInitialize(g_tot, 0.0);
   ArrayInitialize(g_q, 0);

   int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
   int    pipPts = PipPoints(sym, digits);
   int    nd     = ArraySize(days);
   int    daysWithTicks = 0;
   long   quotes = 0;
   bool   partial = false;

   bool havePrev = false;
   long prevMsc  = 0;
   int  prevPts  = 0, prevSes = 0, prevHour = 0;
   MqlTick t[];
   for(int d = 0; d < nd && !IsStopped(); d++)
     {
      Comment(StringFormat("SessionSpreads: %s (%d / %d), day %d / %d", sym, idx, ns, d + 1, nd));
      bool timedOut = false;
      int  n = LoadTicks(sym, days[d], t, timedOut);
      if(timedOut)
         partial = true;
      if(n <= 0)
         continue;
      daysWithTicks++;

      // this server day's clocks; DST changes fall on Sundays, so the date decides
      long srv = ServerOffsetAt(days[d]);
      long ny  = (UsDst(days[d]) ? -4 : -5) * 3600;
      long lon = (EuDst(days[d]) ? 1 : 0) * 3600;
      for(int k = 0; k < n; k++)
        {
         if(t[k].bid <= 0.0 || t[k].ask <= 0.0 || t[k].ask < t[k].bid)
            continue;
         int  pts = (int)MathRound((t[k].ask - t[k].bid) / point);
         long msc = t[k].time_msc;
         if(havePrev)
           {
            long dur = msc - prevMsc;
            if(dur > CAP_MS)
               dur = CAP_MS;
            if(dur > 0)
               AddTime(prevSes, prevHour, prevPts, (double)dur);
           }
         long g      = msc / 1000 - srv;
         int  lonSec = (int)((g + lon) % 86400);
         int  nySec  = (int)((g + ny) % 86400);
         prevSes  = SessionOf(lonSec / 60, nySec / 60);
         prevHour = lonSec / 3600;
         prevPts  = pts;
         prevMsc  = msc;
         havePrev = true;
         CountQuote(prevSes, prevHour);
         quotes++;
        }
     }

   string status = (daysWithTicks == 0) ? "no ticks" : (partial ? "partial: timed out" : "ok");
   double pip    = pipPts * point;
   double qpd    = (daysWithTicks > 0) ? (double)quotes / daysWithTicks : 0.0;

   double med[NBK], mean[NBK], p90[NBK];
   for(int b = 0; b < NBK; b++)
      BucketStats(b, med[b], mean[b], p90[b]);

   double atr      = DailyAtr(sym);
   double tv       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
   double ts       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
   double perPrice = (ts > 0.0) ? tv / ts : 0.0;  // account currency per 1.0 of price, 1 lot
   double spreadPx = (med[B_USUAL] >= 0.0) ? med[B_USUAL] * point : 0.0;
   double costLot  = spreadPx * perPrice;
   double commPx   = (perPrice > 0.0) ? InpCommission / perPrice : 0.0;
   double pctAtr   = (atr > 0.0 && med[B_USUAL] >= 0.0) ? (spreadPx + commPx) / atr * 100.0 : -1.0;

   FileWrite(hs, sym, ref ? 1 : 0, status, digits, DoubleToString(point, digits), DoubleToString(pip, digits),
             daysWithTicks, DoubleToString(qpd, 0),
             Pips(med[B_USUAL], pipPts), Pips(mean[B_USUAL], pipPts), Pips(p90[B_USUAL], pipPts),
             Pips(med[S_ASIA], pipPts), Pips(mean[S_ASIA], pipPts), Pips(p90[S_ASIA], pipPts),
             Pips(med[S_LON], pipPts), Pips(mean[S_LON], pipPts), Pips(p90[S_LON], pipPts),
             Pips(med[S_LONNY], pipPts), Pips(mean[S_LONNY], pipPts), Pips(p90[S_LONNY], pipPts),
             Pips(med[S_NYPM], pipPts), Pips(mean[S_NYPM], pipPts), Pips(p90[S_NYPM], pipPts),
             Pips(med[S_ROLL], pipPts), Pips(mean[S_ROLL], pipPts), Pips(p90[S_ROLL], pipPts),
             (perPrice > 0.0 && med[B_USUAL] >= 0.0) ? DoubleToString(costLot, 2) : "",
             DoubleToString(InpCommission, 2),
             (atr > 0.0) ? DoubleToString(atr / pip, 1) : "",
             (pctAtr >= 0.0) ? DoubleToString(pctAtr, 2) : "");

   for(int h = 0; h < 24; h++)
     {
      int b = B_HOUR + h;
      if(g_q[b] == 0 && g_tot[b] <= 0.0)
         continue;
      FileWrite(hh, sym, h, DoubleToString((daysWithTicks > 0) ? (double)g_q[b] / daysWithTicks : 0.0, 0),
                Pips(med[b], pipPts), Pips(mean[b], pipPts), Pips(p90[b], pipPts));
     }

   // one row for the Experts tab
   string name = ref ? sym + "*" : sym;
   string row;
   if(daysWithTicks == 0)
      row = StringFormat("%-8s  no ticks in these days", name);
   else
      row = StringFormat("%-8s %6s %6s %6s %6s %6s %7s | %6s | %8s %6s | %7.0f%s",
                         name, Pips(med[B_USUAL], pipPts), Pips(med[S_ASIA], pipPts), Pips(med[S_LON], pipPts),
                         Pips(med[S_LONNY], pipPts), Pips(med[S_NYPM], pipPts), Pips(med[S_ROLL], pipPts),
                         Pips(p90[B_USUAL], pipPts),
                         (perPrice > 0.0) ? DoubleToString(costLot, 2) : "-",
                         (pctAtr >= 0.0) ? DoubleToString(pctAtr, 1) : "-",
                         qpd, partial ? "  (partial)" : "");
   int k = ArraySize(g_line);
   ArrayResize(g_line, k + 1);
   ArrayResize(g_key, k + 1);
   g_line[k] = row;
   g_key[k]  = (pctAtr >= 0.0) ? pctAtr : 1e9;
  }
//+------------------------------------------------------------------+
//| One server day's ticks. Retries while the terminal is still       |
//| downloading them, up to InpWaitSec.                               |
//+------------------------------------------------------------------+
int LoadTicks(const string sym, const datetime day, MqlTick &t[], bool &timedOut)
  {
   ulong from  = (ulong)day * 1000;
   ulong to    = ((ulong)day + 86400) * 1000 - 1;
   uint  start = GetTickCount();
   uint  limit = (uint)MathMax(5, InpWaitSec) * 1000;
   int   n     = -1;
   timedOut = false;
   while(!IsStopped())
     {
      ResetLastError();
      n = CopyTicksRange(sym, t, COPY_TICKS_INFO, from, to);
      int  err     = GetLastError();
      uint elapsed = GetTickCount() - start;
      bool done    = (n > 0 && err != ERR_HISTORY_TIMEOUT) || (n == 0 && err == 0 && elapsed >= 3000);
      if(done)
         return(n);                               // 0 = no quotes that day (a holiday)
      if(elapsed >= limit)
         break;
      Sleep(500);
     }
   timedOut = true;
   return(MathMax(n, 0));
  }
//+------------------------------------------------------------------+
//| Session of a moment, from its London and New York clock minutes.  |
//+------------------------------------------------------------------+
int SessionOf(const int lonMin, const int nyMin)
  {
   if(nyMin >= 17 * 60 && nyMin < 18 * 60)
      return(S_ROLL);
   if(lonMin >= 7 * 60 && lonMin < 13 * 60)
      return(S_LON);
   if(lonMin >= 13 * 60 && nyMin < 12 * 60)
      return(S_LONNY);
   if(nyMin >= 12 * 60 && nyMin < 17 * 60)
      return(S_NYPM);
   return(S_ASIA);
  }
//+------------------------------------------------------------------+
void AddTime(const int ses, const int hour, const int pts, const double ms)
  {
   int bin = MathMin(pts, MAXPTS);
   AddBin(ses, bin, pts, ms);
   if(ses != S_ROLL)
      AddBin(B_USUAL, bin, pts, ms);
   AddBin(B_HOUR + hour, bin, pts, ms);
  }
//+------------------------------------------------------------------+
void AddBin(const int b, const int bin, const int pts, const double ms)
  {
   g_w[b * NB + bin] += ms;
   g_sum[b] += pts * ms;
   g_tot[b] += ms;
  }
//+------------------------------------------------------------------+
void CountQuote(const int ses, const int hour)
  {
   g_q[ses]++;
   if(ses != S_ROLL)
      g_q[B_USUAL]++;
   g_q[B_HOUR + hour]++;
  }
//+------------------------------------------------------------------+
//| Time-weighted median, mean and 90th percentile of a bucket, in    |
//| points; -1 when it has no time.                                   |
//+------------------------------------------------------------------+
void BucketStats(const int b, double &med, double &mean, double &p90)
  {
   med = mean = p90 = -1.0;
   if(g_tot[b] <= 0.0)
      return;
   mean = g_sum[b] / g_tot[b];
   double half = 0.5 * g_tot[b], top = 0.9 * g_tot[b], c = 0.0;
   for(int i = 0; i < NB; i++)
     {
      c += g_w[b * NB + i];
      if(med < 0.0 && c >= half)
         med = i;
      if(c >= top)
        {
         p90 = i;
         break;
        }
     }
   if(med < 0.0)
      med = MAXPTS;
   if(p90 < 0.0)
      p90 = MAXPTS;
  }
//+------------------------------------------------------------------+
//| Average true range of the last 20 completed daily bars (price).   |
//+------------------------------------------------------------------+
double DailyAtr(const string sym)
  {
   MqlRates r[];
   uint start = GetTickCount();
   int  got   = 0;
   while(!IsStopped())
     {
      got = CopyRates(sym, PERIOD_D1, 1, 21, r);
      if(got >= 21 || GetTickCount() - start > 10000)
         break;
      Sleep(250);
     }
   if(got < 2)
      return(0.0);
   double sum = 0.0;
   for(int i = 1; i < got; i++)
      sum += MathMax(r[i].high, r[i - 1].close) - MathMin(r[i].low, r[i - 1].close);
   return(sum / (got - 1));
  }
//+------------------------------------------------------------------+
//| Points in a pip: 10 for 3- and 5-digit quotes and for 2-digit     |
//| metals (gold's pip is 0.10), else 1.                              |
//+------------------------------------------------------------------+
int PipPoints(const string sym, const int digits)
  {
   if(digits == 3 || digits == 5)
      return(10);
   if(digits == 2 && StringSubstr(sym, 0, 2) == "XA")
      return(10);
   return(1);
  }
//+------------------------------------------------------------------+
string Pips(const double pts, const int pipPts)
  {
   if(pts < 0.0)
      return("");
   string s = DoubleToString(pts / pipPts, (pipPts > 1) ? 1 : 0);
   return((pts >= MAXPTS) ? ">" + s : s);
  }
//+------------------------------------------------------------------+
//| The table, cheapest first (spread + commission as a % of ATR).    |
//+------------------------------------------------------------------+
void PrintTable(const string server, const datetime &days[], const int nd, const string ccy)
  {
   int n = ArraySize(g_line);
   int order[];
   ArrayResize(order, n);
   for(int i = 0; i < n; i++)
      order[i] = i;
   for(int i = 0; i < n - 1; i++)
      for(int j = i + 1; j < n; j++)
         if(g_key[order[j]] < g_key[order[i]])
           {
            int x = order[i];
            order[i] = order[j];
            order[j] = x;
           }

   PrintFormat("SessionSpreads %s: %s, %s to %s (%d weekdays), every quote, time-weighted",
               SS_VERSION, server, (nd > 0) ? TimeToString(days[0], TIME_DATE) : "-",
               (nd > 0) ? TimeToString(days[nd - 1], TIME_DATE) : "-", nd);
   Print("Median spread in pips (gold: 0.10). Usual = every hour but the rollover. P90 = 1 moment in 10 is wider.");
   Print("Asia 18:00 NY-07:00 London | London 07:00-13:00 | Lon+NY 13:00 London-12:00 NY | NY pm 12:00-17:00 NY | Roll 17:00-18:00 NY");
   PrintFormat("%%ATR = usual spread%s as a %% of the 20-day daily ATR. * = reference symbol.",
               (InpCommission > 0.0) ? StringFormat(" + %.2f %s commission", InpCommission, ccy) : "");
   PrintFormat("%-8s %6s %6s %6s %6s %6s %7s | %6s | %8s %6s | %7s",
               "symbol", "usual", "asia", "london", "lon+ny", "ny pm", "roll", "p90", ccy + "/lot", "%ATR", "quotes/d");
   for(int i = 0; i < n; i++)
      Print(g_line[order[i]]);
  }
//+------------------------------------------------------------------+
//| Adds a comma-separated list, trimmed, skipping repeats.           |
//+------------------------------------------------------------------+
void AddList(const string list, const bool ref, string &syms[], bool &refs[])
  {
   string parts[];
   int n = StringSplit(list, ',', parts);
   for(int i = 0; i < n; i++)
     {
      string s = parts[i];
      StringTrimLeft(s);
      StringTrimRight(s);
      if(s == "")
         continue;
      bool seen = false;
      for(int j = 0; j < ArraySize(syms) && !seen; j++)
         seen = (syms[j] == s);
      if(seen)
         continue;
      int k = ArraySize(syms);
      ArrayResize(syms, k + 1);
      ArrayResize(refs, k + 1);
      syms[k] = s;
      refs[k] = ref;
     }
  }
//+------------------------------------------------------------------+
//| The last n completed weekdays (server days), oldest first.        |
//+------------------------------------------------------------------+
void LastWeekdays(const int n, datetime &days[])
  {
   ArrayResize(days, 0);
   datetime d = DayStart(TimeTradeServer()) - 86400;
   for(int guard = 0; ArraySize(days) < n && guard < n * 2 + 14; guard++, d -= 86400)
     {
      int dow = DayOfWeek(d);
      if(dow < 1 || dow > 5)
         continue;
      int k = ArraySize(days);
      ArrayResize(days, k + 1);
      days[k] = d;
     }
   ArrayReverse(days);
  }

//+------------------------------------------------------------------+
//| Time zones: a copy of IndexSessions.mqh's (as in RolloverClose).  |
//| Server minus GMT: the live value is exact; for past dates a New   |
//| York close server (GMT+2 / GMT+3, as Fusion's) follows U.S. DST.  |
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
//| Server name as a file name: letters, digits, - and _ only.        |
//+------------------------------------------------------------------+
string SafeName(const string s)
  {
   string out = "";
   for(int i = 0; i < StringLen(s); i++)
     {
      ushort ch = StringGetCharacter(s, i);
      bool ok = (ch >= '0' && ch <= '9') || (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
                ch == '-' || ch == '_';
      out += ok ? ShortToString(ch) : "_";
     }
   return((out == "") ? "unknown" : out);
  }
//+------------------------------------------------------------------+
