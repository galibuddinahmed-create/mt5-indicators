//+------------------------------------------------------------------+
//|                                             DailyPivotHit.mqh     |
//|   Which of today's daily Fibonacci pivots a symbol has reached,   |
//|   shared by FxMomentumMatrix and IndexMomentumMatrix (PIVOT       |
//|   column), FxMomentumPanel (title strip) and IndexMomentumPanel   |
//|   (status chip). The levels are DailyPivots'; the function is     |
//|   CurrencyStrengthMatrix's PairPivotHit for one symbol. If CSM's  |
//|   pivot rule changes, change it here too.                         |
//+------------------------------------------------------------------+

//+------------------------------------------------------------------+
//| Today's daily Fibonacci pivots, DailyPivots' formula: PP = (H+L+C)|
//| /3 of the previous D1 bar, R/S = PP +/- 0.382, 0.618, 1.000 x its |
//| range. "Today" is the newest D1 bar, as in DailyPivots. level =   |
//| the furthest R (dir > 0) or S (dir < 0) today's high / low has    |
//| reached, 0 = none. Returns false while D1 data loads.             |
//+------------------------------------------------------------------+
bool PivotHit(const string sym, const int dir,
              int &level, double &pp, double &lv[], double &extreme)
  {
   static string   s_sym   = "";
   static datetime s_day   = 0;
   static double   s_pp    = 0.0;
   static double   s_r[3]  = {0.0, 0.0, 0.0};
   static double   s_s[3]  = {0.0, 0.0, 0.0};

   datetime curDay = iTime(sym, PERIOD_D1, 0);
   if(curDay <= 0)
      return(false);

   if(sym != s_sym || curDay != s_day)
     {
      MqlRates d[];
      ArraySetAsSeries(d, true);
      if(CopyRates(sym, PERIOD_D1, 0, 2, d) < 2)
         return(false);

      int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      double rawPP  = (d[1].high + d[1].low + d[1].close) / 3.0;
      double range  = d[1].high - d[1].low;
      double fib[3] = {0.382, 0.618, 1.000};
      s_sym = sym;
      s_day = d[0].time;
      s_pp  = NormalizeDouble(rawPP, digits);
      for(int i = 0; i < 3; i++)
        {
         s_r[i] = NormalizeDouble(rawPP + fib[i] * range, digits);
         s_s[i] = NormalizeDouble(rawPP - fib[i] * range, digits);
        }
     }

   pp      = s_pp;
   extreme = (dir >= 0) ? iHigh(sym, PERIOD_D1, 0) : iLow(sym, PERIOD_D1, 0);
   if(extreme <= 0.0)
      return(false);
   level   = 0;
   for(int i = 0; i < 3; i++)
     {
      lv[i] = (dir >= 0) ? s_r[i] : s_s[i];
      if((dir >= 0) ? (extreme >= lv[i]) : (extreme <= lv[i]))
         level = i + 1;
     }
   return(true);
  }
//+------------------------------------------------------------------+
