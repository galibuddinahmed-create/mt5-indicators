//+------------------------------------------------------------------+
//|                                             RoundNumberAudit.mq5  |
//|   Runs the DailyPivots round-number rule (RoundNumberStep.mqh)    |
//|   over every symbol the broker offers and writes the result to    |
//|   MQL5\Files\RoundNumberAudit.csv: price, average daily range,    |
//|   chosen 00 spacing and how many round lines an average day       |
//|   crosses. Read-only: no orders, no saved spacing.                |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.10"
#property script_show_inputs

#include <RoundNumberStep.mqh>

input bool InpAllSymbols = true;   // All broker symbols (false = Market Watch only)

void OnStart()
  {
   int total = SymbolsTotal(!InpAllSymbols);
   int fh = FileOpen("RoundNumberAudit.csv", FILE_WRITE | FILE_CSV | FILE_ANSI, ',');
   if(fh == INVALID_HANDLE)
     {
      Print("RoundNumberAudit: cannot create the CSV, error ", GetLastError());
      return;
     }
   FileWrite(fh, "symbol", "path", "digits", "class", "price", "adr60", "step00",
             "steps_per_day", "lines_per_day_incl_50");

   int done = 0, noData = 0;
   for(int i = 0; i < total && !IsStopped(); i++)
     {
      string sym     = SymbolName(i, !InpAllSymbols);
      bool   inWatch = (bool)SymbolInfoInteger(sym, SYMBOL_SELECT);
      if(!inWatch)
         SymbolSelect(sym, true);

      // daily history may need downloading: give it a few tries
      double        adr = 0.0, step = 0.0;
      ENUM_RN_CLASS cls = RN_OTHER;
      for(int t = 0; t < 10 && !IsStopped(); t++)
        {
         step = RN_Step(sym, false, adr, cls);
         if(adr > 0.0)
            break;
         Sleep(300);
        }

      int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      double price  = SymbolInfoDouble(sym, SYMBOL_BID);
      if(price <= 0.0)
        {
         MqlRates r[];
         if(CopyRates(sym, PERIOD_D1, 0, 1, r) == 1)
            price = r[0].close;
        }
      double perDay = (adr > 0.0 && step > 0.0) ? adr / step : 0.0;
      FileWrite(fh, sym, SymbolInfoString(sym, SYMBOL_PATH), digits,
                RN_ClassName(cls),
                DoubleToString(price, digits), DoubleToString(adr, digits),
                DoubleToString(step, digits), DoubleToString(perDay, 2),
                DoubleToString(perDay * 2.0, 2));
      if(adr <= 0.0)
         noData++;

      if(!inWatch)
         SymbolSelect(sym, false);
      done++;
      if(done % 25 == 0)
         Comment(StringFormat("RoundNumberAudit: %d / %d symbols", done, total));
     }
   FileClose(fh);
   Comment("");
   PrintFormat("RoundNumberAudit: wrote %d symbols (%d without daily history) to MQL5\\Files\\RoundNumberAudit.csv",
               done, noData);
  }
