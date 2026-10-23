//+------------------------------------------------------------------+
//|                                                  SpreadAudit.mq5  |
//|   Measures the usual spread of every symbol the broker offers     |
//|   and writes it to MQL5\Files\SpreadAudit-<server>.csv, so        |
//|   spreads can be compared across pairs, indices, metals and the   |
//|   rest: in points, as a % of the usual daily range and in basis   |
//|   points of price. Spreads are the M1 bars' spreads over the      |
//|   last InpDays days (MT5 keeps one spread per bar); the daily     |
//|   range is the median high - low of those days.                   |
//|   Read-only: no orders, no chart changes. Symbols it adds to      |
//|   Market Watch are removed again.                                 |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.00"
#property script_show_inputs

input bool InpAllSymbols = true;   // All broker symbols (false = Market Watch only)
input int  InpDays       = 28;     // Days of M1 history to measure
input int  InpWaitSec    = 30;     // Max seconds to wait for each symbol's history

//+------------------------------------------------------------------+
void OnStart()
  {
   string file  = "SpreadAudit-" + SafeName(AccountInfoString(ACCOUNT_SERVER)) + ".csv";
   int    total = SymbolsTotal(!InpAllSymbols);
   int fh = FileOpen(file, FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE)
     {
      PrintFormat("SpreadAudit: cannot create %s, error %d", file, GetLastError());
      return;
     }
   FileWrite(fh, "symbol", "path", "trade_mode", "digits", "point", "price", "m1_bars", "days",
             "spread_med_pts", "spread_mean_pts", "spread_p90_pts", "spread_now_pts",
             "spread_med", "range_med", "spread_pct_range", "spread_bps", "status");

   datetime to   = TimeCurrent();
   datetime from = to - MathMax(1, InpDays) * 86400;
   string   stuck[];                                // added to Market Watch, not removed yet
   int      done = 0, noData = 0;
   for(int i = 0; i < total && !IsStopped(); i++)
     {
      string sym    = SymbolName(i, !InpAllSymbols);
      bool   custom = false;
      if(!SymbolExist(sym, custom) || custom)
         continue;
      bool inWatch = (bool)SymbolInfoInteger(sym, SYMBOL_SELECT);
      if(!inWatch)
         SymbolSelect(sym, true);

      MqlRates r[];
      string   status = "";
      int      n      = LoadM1(sym, from, to, r, status);

      int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
      string mode   = StringSubstr(EnumToString((ENUM_SYMBOL_TRADE_MODE)SymbolInfoInteger(sym, SYMBOL_TRADE_MODE)), 18);
      double med = 0.0, mean = 0.0, p90 = 0.0, range = 0.0, price = 0.0;
      int    days = 0;
      if(n > 0)
        {
         price = r[n - 1].close;
         SpreadStats(r, n, med, mean, p90);
         range = MedianDailyRange(r, n, days);
        }
      else
         noData++;
      double spread = med * point;
      FileWrite(fh, sym, SymbolInfoString(sym, SYMBOL_PATH), mode, digits,
                DoubleToString(point, digits), DoubleToString(price, digits), n, days,
                DoubleToString(med, 1), DoubleToString(mean, 1), DoubleToString(p90, 1),
                SymbolInfoInteger(sym, SYMBOL_SPREAD),
                DoubleToString(spread, digits), DoubleToString(range, digits),
                (range > 0.0) ? DoubleToString(spread / range * 100.0, 3) : "",
                (price > 0.0) ? DoubleToString(spread / price * 10000.0, 3) : "",
                status);

      if(!inWatch && !SymbolSelect(sym, false))
        {
         int k = ArraySize(stuck);
         ArrayResize(stuck, k + 1);
         stuck[k] = sym;
        }
      done++;
      if(done % 10 == 0)
         Comment(StringFormat("SpreadAudit: %d / %d symbols", done, total));
     }
   FileClose(fh);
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
   if(left != "")
      PrintFormat("SpreadAudit: couldn't remove these from Market Watch (remove by hand): %s", left);
   PrintFormat("SpreadAudit: wrote %d symbols (%d without M1 bars in the last %d days) to %s\\MQL5\\Files\\%s",
               done, noData, InpDays, TerminalInfoString(TERMINAL_DATA_PATH), file);
  }
//+------------------------------------------------------------------+
//| M1 bars from `from` to `to`; waits up to InpWaitSec while the     |
//| terminal downloads them.                                          |
//+------------------------------------------------------------------+
int LoadM1(const string sym, const datetime from, const datetime to, MqlRates &r[], string &status)
  {
   uint start = GetTickCount();
   uint limit = (uint)MathMax(5, InpWaitSec) * 1000;
   int  n     = -1;
   while(!IsStopped() && GetTickCount() - start < limit)
     {
      n = CopyRates(sym, PERIOD_M1, from, to, r);
      if(n > 0 && (bool)SeriesInfoInteger(sym, PERIOD_M1, SERIES_SYNCHRONIZED))
        {
         status = "ok";
         return(n);
        }
      Sleep(200);
     }
   status = (n > 0) ? "timed out, partial" : "no bars";
   return(MathMax(n, 0));
  }
//+------------------------------------------------------------------+
//| Median, mean and 90th percentile of the bars' spreads (points).   |
//+------------------------------------------------------------------+
void SpreadStats(const MqlRates &r[], const int n, double &med, double &mean, double &p90)
  {
   double s[];
   ArrayResize(s, n);
   double sum = 0.0;
   for(int i = 0; i < n; i++)
     {
      s[i] = r[i].spread;
      sum += s[i];
     }
   ArraySort(s);
   med  = Percentile(s, 0.5);
   p90  = Percentile(s, 0.9);
   mean = sum / n;
  }
//+------------------------------------------------------------------+
//| Median high - low of the server days in the bars. Days with under |
//| 60 M1 bars (a Sunday open, a holiday) are left out.               |
//+------------------------------------------------------------------+
double MedianDailyRange(const MqlRates &r[], const int n, int &days)
  {
   double ranges[];
   days = 0;
   int i = 0;
   while(i < n)
     {
      long   day = (long)r[i].time / 86400;
      double hi = r[i].high, lo = r[i].low;
      int    j  = i;
      while(j < n && (long)r[j].time / 86400 == day)
        {
         hi = MathMax(hi, r[j].high);
         lo = MathMin(lo, r[j].low);
         j++;
        }
      if(j - i >= 60 && hi > lo)
        {
         ArrayResize(ranges, days + 1);
         ranges[days++] = hi - lo;
        }
      i = j;
     }
   if(days == 0)
      return(0.0);
   ArraySort(ranges);
   return(Percentile(ranges, 0.5));
  }
//+------------------------------------------------------------------+
//| q-th percentile of a sorted array, interpolated.                  |
//+------------------------------------------------------------------+
double Percentile(const double &a[], const double q)
  {
   int n = ArraySize(a);
   if(n == 0)
      return(0.0);
   double pos = q * (n - 1);
   int    lo  = (int)MathFloor(pos);
   int    hi  = MathMin(lo + 1, n - 1);
   return(a[lo] + (a[hi] - a[lo]) * (pos - lo));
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
