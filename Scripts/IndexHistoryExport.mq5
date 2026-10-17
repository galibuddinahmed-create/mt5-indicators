//+------------------------------------------------------------------+
//|                                           IndexHistoryExport.mq5  |
//|   Loads the price history of the IndexMomentumMatrix indices      |
//|   from the broker's server and writes it to CSV, for testing      |
//|   IMM's math outside MT5 (research/imm_test).                     |
//|                                                                   |
//|   Output, in the terminals' shared Common\Files folder so every   |
//|   broker's terminal writes to one place:                          |
//|     IMM_export\<server>\<INDEX>_<TF>.csv                          |
//|       t (server time, seconds since 1970), time, open, high, low, |
//|       close, tick_volume, spread                                  |
//|     IMM_export\<server>\manifest.csv: one line per index          |
//|   <INDEX> is IMM's name (NAS100, EU50, JP225 ...), whatever the   |
//|   broker calls it, so the test scripts work on every broker.      |
//|   Broker names are found the IMM way: the typed name, the         |
//|   built-in aliases, then the same names with a broker suffix.     |
//|   Read-only: no orders, no chart changes; only the indices found  |
//|   are added to Market Watch (IMM selects them anyway).            |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.00"
#property script_show_inputs

input string          InpSymbols   = "US500,NAS100,US30,US2000,GER40,UK100,EU50,FRA40,E35,JP225,HK50,AUS200"; // Indices (IMM names or broker symbols; NAME=BROKERSYMBOL forces one)
input ENUM_TIMEFRAMES InpTimeframe = PERIOD_M15;     // Timeframe
input datetime        InpFrom      = D'2022.01.01';  // Export from (server time)
input int             InpWaitSec   = 180;            // Max seconds to wait for each index's history

//--- the same indices and aliases as IndexMomentumMatrix (g_kName / g_kAlias); keep in sync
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

string g_bkName[];
string g_bkUpper[];

//+------------------------------------------------------------------+
void OnStart()
  {
   ENUM_TIMEFRAMES tf = (InpTimeframe == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpTimeframe;
   string tfName = StringSubstr(EnumToString(tf), 7);
   string folder = "IMM_export\\" + SafeName(AccountInfoString(ACCOUNT_SERVER)) + "\\";
   int    maxBars = TerminalInfoInteger(TERMINAL_MAXBARS);
   PrintFormat("IndexHistoryExport: %s from %s to Common\\Files\\%s. Max bars in chart: %d",
               tfName, TimeToString(InpFrom, TIME_DATE), folder, maxBars);

   int total = SymbolsTotal(false);
   ArrayResize(g_bkName, total);
   ArrayResize(g_bkUpper, total);
   for(int i = 0; i < total; i++)
     {
      g_bkName[i]  = SymbolName(i, false);
      g_bkUpper[i] = Upper(g_bkName[i]);
     }

   int mf = FileOpen(folder + "manifest.csv", FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(mf == INVALID_HANDLE)
     {
      PrintFormat("IndexHistoryExport: cannot create %smanifest.csv (error %d)", folder, GetLastError());
      return;
     }
   FileWrite(mf, "index", "broker_symbol", "timeframe", "bars", "first", "last", "requested_from", "status");

   bool capped = false;
   string parts[];
   int np = StringSplit(InpSymbols, ',', parts);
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
      int    known = KnownIndex(name);
      string key   = (known >= 0) ? g_kName[known] : Upper(name);
      string sym   = Resolve(name, forced, known);
      if(sym == "")
        {
         PrintFormat("IndexHistoryExport: %s not found at this broker. Add %s=BROKERSYMBOL to the list.", key, key);
         FileWrite(mf, key, "", tfName, 0, "", "", TimeToString(InpFrom, TIME_DATE), "not found");
         continue;
        }

      string   status = LoadHistory(sym, tf, InpFrom, InpWaitSec);
      datetime t0 = 0, t1 = 0;
      int      n  = WriteBars(folder + key + "_" + tfName + ".csv", sym, tf, t0, t1);
      string   f  = (n > 0) ? TimeToString(t0, TIME_DATE | TIME_MINUTES) : "";
      string   l  = (n > 0) ? TimeToString(t1, TIME_DATE | TIME_MINUTES) : "";
      if(n >= maxBars - 1)
        {
         status += ", capped at max bars";
         capped = true;
        }
      PrintFormat("IndexHistoryExport: %-7s (%s) %d %s bars, %s -> %s, %s", key, sym, n, tfName, f, l, status);
      FileWrite(mf, key, sym, tfName, n, f, l, TimeToString(InpFrom, TIME_DATE), status);
     }
   FileClose(mf);
   if(capped)
      Print("IndexHistoryExport: some indices hit 'Max bars in chart'. For more history set Tools > Options > Charts > "
            "Max bars in chart to Unlimited, restart MT5 and run the script again.");
   PrintFormat("IndexHistoryExport: done. Files in %s\\%s",
               TerminalInfoString(TERMINAL_COMMONDATA_PATH) + "\\Files", folder);
  }
//+------------------------------------------------------------------+
//| Ask the server for history back to `from`, then wait until the    |
//| timeframe is built. Based on CheckLoadHistory in the MQL5 docs.   |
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
int WriteBars(const string file, const string sym, const ENUM_TIMEFRAMES tf,
              datetime &first, datetime &last)
  {
   MqlRates r[];
   int n = CopyRates(sym, tf, InpFrom, TimeCurrent(), r);   // oldest first
   if(n <= 0)
     {
      PrintFormat("IndexHistoryExport: no %s bars for %s (error %d)", EnumToString(tf), sym, GetLastError());
      return(0);
     }
   int fh = FileOpen(file, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(fh == INVALID_HANDLE)
     {
      PrintFormat("IndexHistoryExport: cannot create %s (error %d)", file, GetLastError());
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
//| Broker symbol for one index, as IndexMomentumMatrix's ResolveRow: |
//| the forced name, else the typed name and its aliases, exact, then |
//| with any broker suffix. Only the name found is selected.          |
//+------------------------------------------------------------------+
string Resolve(const string name, const string forced, const int known)
  {
   string cands[];
   int nc = 0;
   if(forced != "")
      AddCand(cands, nc, forced);
   else
     {
      AddCand(cands, nc, name);
      if(known >= 0)
        {
         AddCand(cands, nc, g_kName[known]);
         string a[];
         int na = StringSplit(g_kAlias[known], ',', a);
         for(int j = 0; j < na; j++)
            AddCand(cands, nc, a[j]);
        }
     }
   string sym = "";
   bool custom = false;
   for(int k = 0; k < nc && sym == ""; k++)
      if(SymbolExist(cands[k], custom))
         sym = cands[k];
   for(int k = 0; k < nc && sym == ""; k++)
      sym = ScanSymbol(cands[k]);
   if(sym != "" && !SymbolSelect(sym, true))
     {
      PrintFormat("IndexHistoryExport: %s can't be added to Market Watch (error %d)", sym, GetLastError());
      return("");
     }
   return(sym);
  }
//+------------------------------------------------------------------+
//| Broker symbol = base + a suffix (".cash", "-ECN", "m" ...), any   |
//| case; cash CFDs before futures, then the shortest suffix.         |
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
   return((best >= 0) ? g_bkName[best] : "");
  }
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
