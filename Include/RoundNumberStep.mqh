//+------------------------------------------------------------------+
//|                                              RoundNumberStep.mqh  |
//|   Picks the spacing of "00" round-number levels for any symbol    |
//|   (the "50" levels sit halfway). The spacing is always a power of |
//|   ten. Each class starts from the convention traders watch and is |
//|   only moved a power of ten when the symbol's average daily range |
//|   (ADR) doesn't fit it:                                           |
//|    - Forex (both sides fiat): 100 pips - 1.0800 / 1.0900,         |
//|      150.00 / 151.00; exotics move, e.g. USDMXN 18.50 / 18.60.    |
//|    - Indices: 100 points - GER40 25100 / 25200; JPN225 (ADR       |
//|      ~1700) moves to 1000s.                                       |
//|    - US30, NAS100, HK50 (and their other broker names): fixed     |
//|      1000, so with the 50s a line every 500 points - 51500 /      |
//|      52000 / 52500 (user's choice, 100s were too tight).          |
//|    - Oil: $1 - 93.00 / 94.00.                                     |
//|    - Everything else (metals, softs, crypto, stocks): the power   |
//|      of ten closest to the ADR - gold 4100 / 4200, BTC 81000 /    |
//|      82000, Apple 340 / 350.                                      |
//|   The last spacing per symbol is kept in a terminal global        |
//|   variable and reused while it still fits, so a symbol whose      |
//|   range sits near a boundary doesn't flip from day to day.        |
//+------------------------------------------------------------------+
#ifndef ROUND_NUMBER_STEP_MQH
#define ROUND_NUMBER_STEP_MQH

#define RN_ADR_DAYS   60      // completed D1 bars in the average range
#define RN_MIN_DAYS   5       // fewer than this -> fall back to price size
#define RN_FIT_LO     0.2     // keep a spacing while ADR / spacing stays
#define RN_FIT_HI     4.0     //   inside [RN_FIT_LO, RN_FIT_HI]
#define RN_FIT_HI_IDX 8.0     // indices: 100s stay up to ~16 lines a day (US30 ADR 800)
#define RN_GV_PREFIX  "RN2_STEP_"   // bump when the rule changes so old choices are dropped
#define RN_WIDE_STEP  1000.0  // wide indices: 00 every 1000, 50s halfway = a line every 500

#define RN_FIAT "USD EUR GBP JPY CHF CAD AUD NZD SEK NOK DKK PLN HUF CZK TRY ZAR MXN SGD HKD CNH CNY ILS RUB BRL INR IDR KRW THB"

//--- name fragments of the wide indices (Dow, Nasdaq 100, Hang Seng) across brokers
string RN_WIDE_NAMES[] = {"US30", "DJ30", "WS30", "DJI", "NAS100", "US100", "USTEC", "NDX", "HK50", "HK33", "HSI"};

enum ENUM_RN_CLASS { RN_FOREX, RN_INDEX, RN_INDEX_WIDE, RN_OIL, RN_OTHER };

string RN_ClassName(const ENUM_RN_CLASS c)
  {
   return c == RN_FOREX ? "forex" : c == RN_INDEX ? "index" : c == RN_INDEX_WIDE ? "wide index" :
          c == RN_OIL ? "oil" : "other";
  }

//--- true when both sides of the symbol are fiat currencies
bool RN_IsForex(const string sym)
  {
   string base = SymbolInfoString(sym, SYMBOL_CURRENCY_BASE);
   string prof = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
   if(StringLen(base) != 3 || StringLen(prof) != 3 || base == prof)
      return false;
   return StringFind(RN_FIAT, base) >= 0 && StringFind(RN_FIAT, prof) >= 0;
  }

//--- class from the symbol's name and its folder in the broker's symbol tree
ENUM_RN_CLASS RN_Class(const string sym)
  {
   if(RN_IsForex(sym))
      return RN_FOREX;
   string name = sym, path = SymbolInfoString(sym, SYMBOL_PATH);
   StringToUpper(name);
   StringToUpper(path);
   if(StringFind(name, "XTI") == 0 || StringFind(name, "XBR") == 0 || StringFind(name, "WTI") >= 0 ||
      StringFind(name, "BRENT") >= 0 || StringFind(name, "OIL") >= 0)
      return RN_OIL;
   for(int i = 0; i < ArraySize(RN_WIDE_NAMES); i++)
      if(StringFind(name, RN_WIDE_NAMES[i]) >= 0)
         return RN_INDEX_WIDE;
   if(StringFind(path, "INDIC") >= 0 || StringFind(path, "INDEX") >= 0)
      return RN_INDEX;
   return RN_OTHER;
  }

//--- average High-Low of the last completed daily bars; 0 if history is missing
double RN_AverageDailyRange(const string sym)
  {
   MqlRates d1[];
   int n = CopyRates(sym, PERIOD_D1, 1, RN_ADR_DAYS, d1);
   if(n < RN_MIN_DAYS)
      return 0.0;
   double sum = 0.0;
   for(int i = 0; i < n; i++)
      sum += d1[i].high - d1[i].low;
   return sum / n;
  }

//+------------------------------------------------------------------+
//| Spacing of the 00 levels for sym. adr / cls report what it used.  |
//| persist = remember the choice for next time (indicator: true).    |
//+------------------------------------------------------------------+
double RN_Step(const string sym, const bool persist, double &adr, ENUM_RN_CLASS &cls)
  {
   cls = RN_Class(sym);
   if(cls == RN_INDEX_WIDE)
     {
      adr = 0.0;
      return RN_WIDE_STEP;   // fixed: no range fit, nothing saved
     }
   adr = RN_AverageDailyRange(sym);
   int    digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double point  = SymbolInfoDouble(sym, SYMBOL_POINT);
   double pips100 = 100.0 * ((digits == 3 || digits == 5) ? 10.0 * point : point);

   if(adr <= 0.0)
     {
      // no daily history yet: use the class convention, else a tenth of the price's size
      if(cls == RN_FOREX)
         return pips100;
      if(cls == RN_INDEX)
         return 100.0;
      if(cls == RN_OIL)
         return 1.0;
      double price = SymbolInfoDouble(sym, SYMBOL_BID);
      return price > 0.0 ? MathPow(10.0, MathFloor(MathLog10(price)) - 1.0) : 0.0;
     }

   string gv   = RN_GV_PREFIX + sym;
   double step = 0.0;
   if(persist && GlobalVariableCheck(gv))
      step = GlobalVariableGet(gv);
   if(step <= 0.0)
     {
      switch(cls)
        {
         case RN_FOREX: step = pips100; break;
         case RN_INDEX: step = 100.0;   break;
         case RN_OIL:   step = 1.0;     break;
         default:       step = MathPow(10.0, MathRound(MathLog10(adr)));
        }
     }

   // move a power of ten at a time until the daily range fits the spacing
   double hi = cls == RN_INDEX || cls == RN_OIL ? RN_FIT_HI_IDX : RN_FIT_HI;
   for(int guard = 0; guard < 12 && adr > hi * step; guard++)
      step *= 10.0;
   for(int guard = 0; guard < 12 && adr < RN_FIT_LO * step; guard++)
      step /= 10.0;
   step = MathPow(10.0, MathRound(MathLog10(step)));   // clean up float drift (0.00999.. -> 0.01)

   if(persist && (!GlobalVariableCheck(gv) || MathAbs(GlobalVariableGet(gv) - step) > 1e-12))
      GlobalVariableSet(gv, step);
   return step;
  }

#endif
