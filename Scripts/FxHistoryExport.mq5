//+------------------------------------------------------------------+
//|                                              FxHistoryExport.mq5  |
//|   Loads the price history of the 28 major FX pairs from the       |
//|   broker's server and writes it to CSV, for testing               |
//|   FxMomentumMatrix's settings outside MT5 (research/fmm_test).    |
//|   Since 1.10 one run exports several timeframes (H12 and D1 by    |
//|   default, for the HTF version).                                  |
//|                                                                   |
//|   Output, in the terminals' shared Common\Files folder so every   |
//|   broker's terminal writes to one place:                          |
//|     FMM_export\<server>\<PAIR>_<TF>.csv                           |
//|       t (server time, seconds since 1970), time, open, high, low, |
//|       close, tick_volume, spread (IndexHistoryExport's format)    |
//|     FMM_export\<server>\manifest_<TF>.csv: one line per pair,     |
//|       with the broker symbol, digits, point and the server's GMT  |
//|       offset (1.00 wrote one manifest.csv)                        |
//|   <PAIR> is the plain name (EURUSD), whatever suffix the broker   |
//|   uses, so the test scripts work on every broker. Broker names    |
//|   are found as in IndexHistoryExport: the name with the suffix    |
//|   input, the bare name, then the name with any broker suffix.     |
//|   Read-only: no orders, no chart changes; only the pairs found    |
//|   are added to Market Watch.                                      |
//|   1.20: "Pair set" SGD pairs and gold exports FxMomentumMatrix    |
//|   1.12's 10 extra pairs on M15, H12 and D1 in one go, with its    |
//|   own manifests (manifest_sgd_gold_<TF>.csv), so the 28's files   |
//|   are left as they are.                                           |
//|   1.30: pair set "ZAR and MXN pairs" (USDZAR, EURZAR, USDMXN,     |
//|   EURMXN, FxMomentumMatrix 1.13), the same way, manifests         |
//|   manifest_zar_mxn_<TF>.csv.                                      |
//|   1.40: pair set "Oil" (XTIUSD, XBRUSD) on M1, M5, M15, H1 and    |
//|   D1, for adding oil to SmaEngulfScanner: M1 (tick volume for     |
//|   the VWAP) and M5 from 2025 at the earliest (OIL_FAST_FROM),     |
//|   the rest from "Export from". Other brokers' names (USOIL,       |
//|   UKOIL, WTI, BRENT ...) are tried when XTIUSD / XBRUSD aren't    |
//|   there; the files keep the names XTIUSD / XBRUSD. Manifests      |
//|   manifest_oil_<TF>.csv.                                          |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.40"
#property script_show_inputs

enum ENUM_PAIR_SET
  {
   PS_LIST     = 0,          // Pairs and timeframes below
   PS_SGD_GOLD = 1,          // SGD pairs and gold on M15, H12, D1 (ignores the two below)
   PS_ZAR_MXN  = 2,          // ZAR and MXN pairs on M15, H12, D1 (ignores the two below)
   PS_OIL      = 3           // Oil (XTIUSD, XBRUSD) on M1, M5, M15, H1, D1 (ignores the two below)
  };
#define SGD_GOLD_PAIRS "AUDSGD,CHFSGD,EURSGD,GBPSGD,NZDSGD,SGDJPY,USDSGD,XAUUSD,XAUEUR,XAUAUD"
#define ZAR_MXN_PAIRS  "USDZAR,EURZAR,USDMXN,EURMXN"
#define SET_TFS        "M15,H12,D1"
#define OIL_PAIRS      "XTIUSD,XBRUSD"
#define OIL_TFS        "M1,M5,M15,H1,D1"
#define OIL_FAST_FROM  D'2025.01.01'      // the oil set's M1 and M5 start here at the earliest
// other brokers' names for the oil set (FTMO: USOIL.cash / UKOIL.cash), each tried exact, then with a suffix
#define OIL_ALIASES    "XTIUSD=USOIL,WTI,XTI,USOUSD,WTIUSD;XBRUSD=UKOIL,BRENT,XBR,UKOUSD,BRENTUSD"

input ENUM_PAIR_SET InpPairSet = PS_LIST;      // Pair set
input string   InpSymbols    = "EURUSD,GBPUSD,AUDUSD,NZDUSD,USDJPY,USDCAD,USDCHF,EURGBP,EURJPY,EURCHF,EURAUD,EURNZD,EURCAD,GBPJPY,GBPCHF,GBPAUD,GBPNZD,GBPCAD,AUDJPY,AUDNZD,AUDCAD,AUDCHF,NZDJPY,NZDCAD,NZDCHF,CADJPY,CADCHF,CHFJPY"; // Pairs (NAME=BROKERSYMBOL forces one)
input string   InpSuffix     = "";             // Broker suffix, e.g. .a (common ones are found anyway)
input string   InpTimeframes = "H12,D1";       // Timeframes, comma-separated (M15, H1, H12, D1 ...)
input datetime InpFrom       = D'2000.01.01';  // Export from (server time; the broker may have less)
input int      InpWaitSec    = 300;            // Max seconds to wait for each pair's history

#include <IndexSessions.mqh>   // Trim, Upper, SuffixOk and the server's GMT offset, shared with IMM

string g_bkName[];
string g_bkUpper[];

//+------------------------------------------------------------------+
void OnStart()
  {
   bool   sgd     = (InpPairSet == PS_SGD_GOLD);
   bool   zar     = (InpPairSet == PS_ZAR_MXN);
   bool   oil     = (InpPairSet == PS_OIL);
   string symbols = sgd ? SGD_GOLD_PAIRS : zar ? ZAR_MXN_PAIRS : oil ? OIL_PAIRS : InpSymbols;
   string tfText  = (sgd || zar) ? SET_TFS : oil ? OIL_TFS : InpTimeframes;
   string mtag    = sgd ? "sgd_gold_" : zar ? "zar_mxn_" : oil ? "oil_" : "";   // the 28's manifests stay as they are
   if(sgd || zar || oil)
      PrintFormat("FxHistoryExport: pair set %s: %s on %s", sgd ? "SGD pairs and gold" : zar ? "ZAR and MXN pairs" : "Oil",
                  symbols, tfText);

   ENUM_TIMEFRAMES tfs[];
   int ntf = ParseTimeframes(tfText, tfs);
   if(ntf == 0)
     {
      PrintFormat("FxHistoryExport: no timeframe to export in \"%s\" (use names such as M15, H12, D1)", tfText);
      return;
     }
   string tfList = "";
   for(int j = 0; j < ntf; j++)
      tfList += ((j == 0) ? "" : ", ") + TfName(tfs[j]);
   string folder = "FMM_export\\" + SafeName(AccountInfoString(ACCOUNT_SERVER)) + "\\";
   int    maxBars = TerminalInfoInteger(TERMINAL_MAXBARS);
   UpdateServerOffset();
   PrintFormat("FxHistoryExport: %s from %s to Common\\Files\\%s. Max bars in chart: %d. Server time %s%s",
               tfList, TimeToString(InpFrom, TIME_DATE), folder, maxBars, GmtText(),
               g_srvNyRule ? " (New York close)" : "");

   // about 5 trading days a week: warn before a long run that would be cut short
   for(int j = 0; j < ntf; j++)
     {
      long need = ((long)TimeCurrent() - (long)FromFor(tfs[j])) / PeriodSeconds(tfs[j]) * 5 / 7;
      if(need > maxBars)
         PrintFormat("FxHistoryExport: %s from %s needs about %d bars, more than 'Max bars in chart' (%d). "
                     "For the full history set Tools > Options > Charts > Max bars in chart to Unlimited, "
                     "restart MT5 and run the script again.",
                     TfName(tfs[j]), TimeToString(FromFor(tfs[j]), TIME_DATE), (int)need, maxBars);
     }

   int total = SymbolsTotal(false);
   ArrayResize(g_bkName, total);
   ArrayResize(g_bkUpper, total);
   for(int i = 0; i < total; i++)
     {
      g_bkName[i]  = SymbolName(i, false);
      g_bkUpper[i] = Upper(g_bkName[i]);
     }

   // one manifest per timeframe, so a run never overwrites another timeframe's
   int mf[];
   ArrayResize(mf, ntf);
   for(int j = 0; j < ntf; j++)
     {
      string mname = "manifest_" + mtag + TfName(tfs[j]) + ".csv";
      mf[j] = FileOpen(folder + mname, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
      if(mf[j] == INVALID_HANDLE)
        {
         PrintFormat("FxHistoryExport: cannot create %s%s (error %d)", folder, mname, GetLastError());
         for(int c = 0; c < j; c++)
            FileClose(mf[c]);
         return;
        }
      FileWrite(mf[j], "pair", "broker_symbol", "timeframe", "bars", "first", "last", "requested_from", "status",
                "digits", "point", "server_gmt_offset_min", "ny_close_server");
     }

   bool capped = false;
   int  found = 0, listed = 0;
   string parts[];
   int np = StringSplit(symbols, ',', parts);
   for(int k = 0; k < np && !IsStopped(); k++)
     {
      string t = Trim(parts[k]);
      if(t == "")
         continue;
      string name = t, forced = "";
      int eq = StringFind(t, "=");
      if(eq >= 0)
        {
         name   = Trim(StringSubstr(t, 0, eq));
         forced = Trim(StringSubstr(t, eq + 1));
        }
      string key = Upper(name);
      listed++;
      string sym = Resolve(name, forced);
      if(sym == "")
        {
         PrintFormat("FxHistoryExport: %s not found at this broker. Add %s=BROKERSYMBOL to the list.", key, key);
         for(int j = 0; j < ntf; j++)
            FileWrite(mf[j], key, "", TfName(tfs[j]), 0, "", "", TimeToString(FromFor(tfs[j]), TIME_DATE), "not found",
                      "", "", g_srvOff / 60, g_srvNyRule ? 1 : 0);
         continue;
        }
      found++;

      int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      for(int j = 0; j < ntf && !IsStopped(); j++)
        {
         string   tfName = TfName(tfs[j]);
         datetime from   = FromFor(tfs[j]);
         string   status = LoadHistory(sym, tfs[j], from, InpWaitSec);
         datetime t0 = 0, t1 = 0;
         int      n  = WriteBars(folder + key + "_" + tfName + ".csv", sym, tfs[j], from, t0, t1);
         string   f  = (n > 0) ? TimeToString(t0, TIME_DATE | TIME_MINUTES) : "";
         string   l  = (n > 0) ? TimeToString(t1, TIME_DATE | TIME_MINUTES) : "";
         if(n >= maxBars - 1)
           {
            status += ", capped at max bars";
            capped = true;
           }
         PrintFormat("FxHistoryExport: %-6s (%s) %d %s bars, %s -> %s, %s", key, sym, n, tfName, f, l, status);
         FileWrite(mf[j], key, sym, tfName, n, f, l, TimeToString(from, TIME_DATE), status,
                   dg, DoubleToString(SymbolInfoDouble(sym, SYMBOL_POINT), dg), g_srvOff / 60, g_srvNyRule ? 1 : 0);
        }
     }
   for(int j = 0; j < ntf; j++)
      FileClose(mf[j]);
   if(capped)
      Print("FxHistoryExport: some pairs hit 'Max bars in chart'. For more history set Tools > Options > Charts > "
            "Max bars in chart to Unlimited, restart MT5 and run the script again.");
   PrintFormat("FxHistoryExport: done, %d of %d pairs found. Files in %s\\%s", found, listed,
               TerminalInfoString(TERMINAL_COMMONDATA_PATH) + "\\Files", folder);
  }
//+------------------------------------------------------------------+
//| Ask the server for history back to `from`, then wait until the    |
//| timeframe is built. Based on CheckLoadHistory in the MQL5 docs.   |
//| Same as IndexHistoryExport's.                                     |
//+------------------------------------------------------------------+
string LoadHistory(const string sym, const ENUM_TIMEFRAMES tf, datetime from, const int waitSec)
  {
   uint     start  = GetTickCount();
   uint     limit  = (uint)MathMax(10, waitSec) * 1000;
   datetime server = 0;
   while(server == 0 && !IsStopped() && GetTickCount() - start < limit)
     {
      server = (datetime)SeriesInfoInteger(sym, PERIOD_M1, SERIES_SERVER_FIRSTDATE);
      if(server == 0)
         Sleep(50);
     }
   string note = "";
   if(server > from)
     {
      from = server;                                // the broker has nothing older
      note = "server history starts " + TimeToString(server, TIME_DATE);
     }

   int      maxBars = TerminalInfoInteger(TERMINAL_MAXBARS);
   datetime times[];
   int      fails = 0;
   while(!IsStopped() && GetTickCount() - start < limit)
     {
      if(!(bool)SeriesInfoInteger(sym, tf, SERIES_SYNCHRONIZED))
        {
         Sleep(50);
         continue;
        }
      int bars = Bars(sym, tf);
      datetime first = (datetime)SeriesInfoInteger(sym, tf, SERIES_FIRSTDATE);
      if(bars > 0 && first > 0 && first <= from)
         return(Joined("loaded", note));
      if(bars >= maxBars)
         return(Joined("loaded to max bars", note));
      // copying the next older chunk makes the terminal download it
      int got = CopyTime(sym, tf, bars, 1000, times);
      if(got > 0)
        {
         fails = 0;
         if(times[0] <= from)
            return(Joined("loaded", note));
        }
      else if(++fails >= 200)
         return(Joined("no older data", note));
      else
         Sleep(50);
     }
   return(Joined(IsStopped() ? "stopped" : "timed out, partial", note));
  }
//+------------------------------------------------------------------+
int WriteBars(const string file, const string sym, const ENUM_TIMEFRAMES tf, const datetime from,
              datetime &first, datetime &last)
  {
   MqlRates r[];
   int n = CopyRates(sym, tf, from, TimeCurrent(), r);      // oldest first
   if(n <= 0)
     {
      PrintFormat("FxHistoryExport: no %s bars for %s (error %d)", EnumToString(tf), sym, GetLastError());
      return(0);
     }
   int fh = FileOpen(file, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(fh == INVALID_HANDLE)
     {
      PrintFormat("FxHistoryExport: cannot create %s (error %d)", file, GetLastError());
      return(0);
     }
   int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   FileWrite(fh, "t", "time", "open", "high", "low", "close", "tick_volume", "spread");
   for(int i = 0; i < n; i++)
      FileWrite(fh, (long)r[i].time, TimeToString(r[i].time, TIME_DATE | TIME_MINUTES),
                DoubleToString(r[i].open, dg), DoubleToString(r[i].high, dg),
                DoubleToString(r[i].low, dg), DoubleToString(r[i].close, dg),
                (long)r[i].tick_volume, r[i].spread);
   FileClose(fh);
   first = r[0].time;
   last  = r[n - 1].time;
   return(n);
  }
//+------------------------------------------------------------------+
//| Broker symbol for one pair: the forced name, else the name with   |
//| the suffix input, the bare name, then the name with any broker    |
//| suffix (".a", "-ECN", "m" ...). Only the name found is selected.  |
//+------------------------------------------------------------------+
string Resolve(const string name, const string forced)
  {
   string base = (forced != "") ? forced : name;
   string sfx  = Trim(InpSuffix);
   string sym  = "";
   bool custom = false;
   if(forced == "" && sfx != "" && SymbolExist(base + sfx, custom))
      sym = base + sfx;
   else if(SymbolExist(base, custom))
      sym = base;
   else if(forced == "")
     {
      sym = ScanSymbol(base);
      if(sym == "")
         sym = AliasSymbol(Upper(base));    // 1.40: USOIL.cash for XTIUSD ...
     }
   if(sym != "" && !SymbolSelect(sym, true))
     {
      PrintFormat("FxHistoryExport: %s can't be added to Market Watch (error %d)", sym, GetLastError());
      return("");
     }
   return(sym);
  }
//+------------------------------------------------------------------+
//| Another broker's name for an oil-set symbol (1.40), from         |
//| OIL_ALIASES: each alias exact, then with a broker suffix (FTMO's |
//| USOIL.cash). "" when the key has no aliases or none is there.    |
//+------------------------------------------------------------------+
string AliasSymbol(const string key)
  {
   string sets[];
   int ns = StringSplit(OIL_ALIASES, ';', sets);
   for(int s = 0; s < ns; s++)
     {
      int eq = StringFind(sets[s], "=");
      if(eq < 0 || StringSubstr(sets[s], 0, eq) != key)
         continue;
      string names[];
      int nn = StringSplit(StringSubstr(sets[s], eq + 1), ',', names);
      bool custom = false;
      for(int k = 0; k < nn; k++)
        {
         if(SymbolExist(names[k], custom))
            return(names[k]);
         string hit = ScanSymbol(names[k]);
         if(hit != "")
            return(hit);
        }
     }
   return("");
  }
//+------------------------------------------------------------------+
//| Export start for a timeframe: "Export from", but for the oil     |
//| set's M1 and M5 not before OIL_FAST_FROM (1.40), so a run from   |
//| 2000 doesn't pull 20 years of minute bars.                       |
//+------------------------------------------------------------------+
datetime FromFor(const ENUM_TIMEFRAMES tf)
  {
   if(InpPairSet == PS_OIL && PeriodSeconds(tf) < PeriodSeconds(PERIOD_M15) && InpFrom < OIL_FAST_FROM)
      return(OIL_FAST_FROM);
   return(InpFrom);
  }
//+------------------------------------------------------------------+
//| Broker symbol = base + a suffix (IMM's SuffixOk rule), any case;  |
//| spot before futures, then the shortest suffix.                    |
//+------------------------------------------------------------------+
string ScanSymbol(const string base)
  {
   string ub = Upper(base);
   int lb = StringLen(ub), best = -1, bestScore = 1000000;
   for(int i = 0; i < ArraySize(g_bkUpper); i++)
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
   return((best >= 0) ? g_bkName[best] : "");
  }
//+------------------------------------------------------------------+
//| "H12, D1" -> timeframes, in the order given. Unknown names are    |
//| logged and skipped; repeats are dropped.                          |
//+------------------------------------------------------------------+
int ParseTimeframes(const string list, ENUM_TIMEFRAMES &out[])
  {
   ENUM_TIMEFRAMES all[] = {PERIOD_M1, PERIOD_M2, PERIOD_M3, PERIOD_M4, PERIOD_M5, PERIOD_M6, PERIOD_M10,
                            PERIOD_M12, PERIOD_M15, PERIOD_M20, PERIOD_M30, PERIOD_H1, PERIOD_H2, PERIOD_H3,
                            PERIOD_H4, PERIOD_H6, PERIOD_H8, PERIOD_H12, PERIOD_D1, PERIOD_W1, PERIOD_MN1};
   int n = 0;
   string parts[];
   int np = StringSplit(list, ',', parts);
   for(int k = 0; k < np; k++)
     {
      string t = Upper(Trim(parts[k]));
      if(t == "")
         continue;
      int hit = -1;
      for(int a = 0; a < ArraySize(all) && hit < 0; a++)
         if(TfName(all[a]) == t)
            hit = a;
      if(hit < 0)
        {
         PrintFormat("FxHistoryExport: unknown timeframe \"%s\" skipped (use names such as M15, H12, D1)", t);
         continue;
        }
      bool dup = false;
      for(int j = 0; j < n && !dup; j++)
         dup = (out[j] == all[hit]);
      if(dup)
         continue;
      ArrayResize(out, n + 1);
      out[n] = all[hit];
      n++;
     }
   return(n);
  }
//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));
  }
//+------------------------------------------------------------------+
string Joined(const string a, const string b)
  {
   return((b == "") ? a : a + ", " + b);
  }
//+------------------------------------------------------------------+
//| Server name as a folder name: letters, digits, - and _ only.      |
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
