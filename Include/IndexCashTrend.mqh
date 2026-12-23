//+------------------------------------------------------------------+
//|                                              IndexCashTrend.mqh   |
//|   TODAY: which way the cash session is trending, from two checks. |
//|   Shared by IndexMomentumMatrix (TODAY column) and                |
//|   IndexMomentumPanel (today row), so both show the same reading.  |
//|     1. Opening range: price above the high of the session's first |
//|        InpRangeMinutes (30), or below its low.                    |
//|     2. Session VWAP: tick-volume-weighted typical price of the M1 |
//|        bars since the cash open; price above it, or below.        |
//|   UP = above both, DOWN = below both, otherwise mixed. No reading |
//|   until the range is complete. Galib's pick from                  |
//|   research/imm_test/imm_twostep.js (the fastest two-step filter). |
//|   Cash hours only. Insight only: no signals.                      |
//|                                                                   |
//|   Reads InpRangeMinutes from the including program. Include       |
//|   IndexSessions.mqh first (sessions, DST, g_now) and call         |
//|   UpdateSession() before ICT_Update().                            |
//+------------------------------------------------------------------+
#define ICT_TF          PERIOD_M1
#define ICT_OPEN_GRACE  900       // the session's first bar must start within 15 min of the open

//--- reading states
#define ICT_NONE  0               // no known cash session
#define ICT_SHUT  1               // cash session closed
#define ICT_WAIT  2               // opening range still forming, or M1 data loading
#define ICT_OK    3

struct ICT_State
  {
   int      state;                // ICT_*
   datetime sOpen;                // cash open (server) of the session read
   datetime rangeEnd;             // when the opening range is complete (server)
   double   open;                 // first M1 bar's open
   double   rangeHi, rangeLo;     // opening range
   double   vwap;                 // session VWAP now
   double   price;                // latest close
   int      orb;                  // +1 above the range, -1 below, 0 inside
   int      side;                 // +1 above VWAP, -1 below, 0 on it
   int      dir;                  // +1 UP, -1 DOWN, 0 mixed
   datetime since;                // when the current reading began (close of its first M1 bar)
   // Incremental cache (closed bars in the current cash session never change)
   datetime firstBar;             // open time of the earliest M1 bar folded into this session
   datetime closedBar;            // open time of the newest closed M1 bar folded into closed*
   double   closedPv;
   double   closedVv;
   int      closedRun;
   datetime closedRunStart;
   bool     closedRanged;
  };

//+------------------------------------------------------------------+
void ICT_Reset(ICT_State &s)
  {
   s.state = ICT_NONE; s.sOpen = 0; s.rangeEnd = 0; s.open = 0.0;
   s.rangeHi = 0.0; s.rangeLo = 0.0; s.vwap = 0.0; s.price = 0.0;
   s.orb = 0; s.side = 0; s.dir = 0; s.since = 0;
   s.firstBar = 0; s.closedBar = 0; s.closedPv = 0.0; s.closedVv = 0.0;
   s.closedRun = 0; s.closedRunStart = 0; s.closedRanged = false;
  }
//+------------------------------------------------------------------+
int ICT_RangeMin()
  {
   return((InpRangeMinutes < 5) ? 5 : (InpRangeMinutes > 120) ? 120 : InpRangeMinutes);
  }
//+------------------------------------------------------------------+
//| Today's reading from the M1 bars since the cash open. Each closed |
//| bar after the range is judged at its close against the range and  |
//| the VWAP up to that bar, so `since` is when the current reading   |
//| last started; the newest bar uses the latest price.               |
//+------------------------------------------------------------------+
void ICT_Update(ICT_State &s, const string sym, const IXS_Session &ss)
  {
   if(!ss.hasSess || ss.sOpen <= 0)
     {
      s.state = ICT_NONE;
      s.dir   = 0;
      return;
     }
   if(!ss.isOpen)
     {
      s.state = ICT_SHUT;
      s.dir   = 0;
      return;
     }

   datetime newRangeEnd = (datetime)((long)ss.sOpen + (long)ICT_RangeMin() * 60);
   bool canInc = (s.sOpen == ss.sOpen && s.rangeEnd == newRangeEnd && s.closedBar >= ss.sOpen &&
                  s.open > 0.0 && (s.state == ICT_OK || s.state == ICT_WAIT));
   // If the first fetch missed opening M1 bars while history was still syncing, rebuild once they arrive
   if(canInc && s.firstBar > (datetime)((long)ss.sOpen + 60))
     {
      MqlRates probe[];
      if(CopyRates(sym, ICT_TF, ss.sOpen, (datetime)((long)s.firstBar - 1), probe) > 0)
         canInc = false;
     }

   s.sOpen    = ss.sOpen;
   s.rangeEnd = newRangeEnd;

   MqlRates r[];
   ArraySetAsSeries(r, false);
   datetime fromT = canInc ? (datetime)((long)s.closedBar + 1) : ss.sOpen;
   int n = CopyRates(sym, ICT_TF, fromT, g_now, r);
   if(!canInc)
     {
      if(n <= 0 || (long)r[0].time - (long)ss.sOpen >= ICT_OPEN_GRACE)
        {
         s.state = ICT_WAIT;
         s.dir   = 0;
         return;
        }
      s.firstBar       = r[0].time;
      s.open           = r[0].open;
      s.rangeHi        = r[0].high;
      s.rangeLo        = r[0].low;
      s.closedBar      = 0;
      s.closedPv       = 0.0;
      s.closedVv       = 0.0;
      s.closedRun      = 0;
      s.closedRunStart = 0;
      s.closedRanged   = false;
     }
   else if(n <= 0)
     {
      // No newer M1 bar since s.closedBar: keep previous cached reading
      return;
     }

   double   pv       = s.closedPv;
   double   vv       = s.closedVv;
   int      run      = s.closedRun;
   datetime runStart = s.closedRunStart;
   bool     ranged   = s.closedRanged;
   datetime curM1    = (datetime)(((long)g_now / 60) * 60);

   for(int k = 0; k < n; k++)
     {
      double v  = (r[k].tick_volume > 0) ? (double)r[k].tick_volume : 1.0;
      double tp = (r[k].high + r[k].low + r[k].close) / 3.0;
      pv += tp * v;
      vv += v;
      if(r[k].time < s.rangeEnd)
        {
         if(r[k].high > s.rangeHi) s.rangeHi = r[k].high;
         if(r[k].low < s.rangeLo)  s.rangeLo = r[k].low;
        }
      else
        {
         ranged = true;
         double c  = r[k].close;
         double vw = pv / vv;
         int    o  = (c > s.rangeHi) ? 1 : (c < s.rangeLo) ? -1 : 0;
         int    sd = (c > vw) ? 1 : (c < vw) ? -1 : 0;
         int    d  = (o != 0 && o == sd) ? o : 0;
         if(runStart == 0 || d != run)
           {
            run      = d;
            runStart = (datetime)((long)r[k].time + 60);
           }
         s.orb  = o;
         s.side = sd;
         s.vwap = vw;
        }

      // Fold strictly closed bars (strictly earlier than the current minute) into the cache
      if(r[k].time < curM1)
        {
         s.closedBar      = r[k].time;
         s.closedPv       = pv;
         s.closedVv       = vv;
         s.closedRun      = run;
         s.closedRunStart = runStart;
         s.closedRanged   = ranged;
        }
     }
   s.price = r[n - 1].close;
   if(!ranged || g_now < s.rangeEnd)
     {
      s.vwap  = pv / vv;
      s.state = ICT_WAIT;                         // the opening range is still forming
      s.dir   = 0;
      return;
     }
   s.dir   = run;
   s.since = (runStart > g_now) ? g_now : runStart;
   s.state = ICT_OK;
  }
//+------------------------------------------------------------------+
//| Cell text: up arrow UP, down arrow DOWN, or a dash when mixed.    |
//+------------------------------------------------------------------+
string ICT_Text(const ICT_State &s)
  {
   if(s.dir > 0)
      return("\x2191 UP");
   if(s.dir < 0)
      return("\x2193 DOWN");
   return("\x2014");
  }
//+------------------------------------------------------------------+
//| How long the reading has held: "for 1h05", "just now".            |
//+------------------------------------------------------------------+
string ICT_ForText(const ICT_State &s)
  {
   if(s.state != ICT_OK)
      return("");
   int mins = (s.since > 0) ? (int)(((long)g_now - (long)s.since) / 60) : 0;
   if(s.dir == 0)
      return("mixed");
   return((mins < 1) ? "just now" : "for " + MinsText(mins));
  }
//+------------------------------------------------------------------+
string ICT_Legend()
  {
   return(StringFormat("TODAY (cash hours): which way the session is trending. \x2191 UP = price above the high of "
                       "the first %d minutes of the cash session and above the session VWAP; \x2193 DOWN = below "
                       "the low and below VWAP; \x2014 = mixed (inside the range, or the two disagree); wait = the "
                       "first %d minutes. VWAP from tick volume. On Fusion's 2022-2026 cash hours it caught 57%% of "
                       "trends about 1.5 h after they began and was right 73%% of the time it was on (42%% by "
                       "chance). It shows where a trend is running, not where price goes next. Insight only.",
                       ICT_RangeMin(), ICT_RangeMin()));
  }
//+------------------------------------------------------------------+
//| Tooltip for one reading: the range, the VWAP, where price is and  |
//| since when.                                                       |
//+------------------------------------------------------------------+
string ICT_Tip(const ICT_State &s, const string name, const string sym)
  {
   if(s.state == ICT_NONE)
      return(name + ": no known cash session, so no TODAY reading.");
   if(s.state == ICT_SHUT)
      return(name + ": cash session closed. TODAY runs in cash hours only.");
   int dg = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   if(s.state == ICT_WAIT)
     {
      if(s.rangeEnd > 0 && g_now < s.rangeEnd && s.open > 0.0)
         return(StringFormat("%s: opening range forming until %s server (%s so far: %s-%s). VWAP %s.", name,
                             TimeToString(s.rangeEnd, TIME_MINUTES), MinsText((int)(((long)g_now - (long)s.sOpen) / 60)),
                             DoubleToString(s.rangeLo, dg), DoubleToString(s.rangeHi, dg), DoubleToString(s.vwap, dg)));
      return(name + ": loading M1 history for TODAY.");
     }
   string rng  = (s.orb > 0) ? "above the opening range" : (s.orb < 0) ? "below the opening range" : "inside the opening range";
   string vw   = (s.side > 0) ? "above VWAP" : (s.side < 0) ? "below VWAP" : "on VWAP";
   string what = (s.dir > 0) ? "UP" : (s.dir < 0) ? "DOWN" : "mixed";
   return(StringFormat("%s TODAY %s since %s server (%s): price %s is %s and %s. Opening range (first %d min) %s-%s, "
                       "VWAP %s, open %s.", name, what, TimeToString(s.since, TIME_MINUTES),
                       MinsText((int)(((long)g_now - (long)s.since) / 60)), DoubleToString(s.price, dg), rng, vw,
                       ICT_RangeMin(), DoubleToString(s.rangeLo, dg), DoubleToString(s.rangeHi, dg),
                       DoubleToString(s.vwap, dg), DoubleToString(s.open, dg)));
  }
//+------------------------------------------------------------------+
