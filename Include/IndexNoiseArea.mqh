//+------------------------------------------------------------------+
//|                                              IndexNoiseArea.mqh   |
//|   The Noise Area of Zarattini, Aziz & Barbon, "Beat the Market:   |
//|   An Effective Intraday Momentum Strategy for S&P500 ETF (SPY)"   |
//|   (Swiss Finance Institute 24-97, 2024), for the cash session.    |
//|   Shared by IndexMomentumMatrix (NOISE column) and                |
//|   IndexMomentumPanel (noise row), so both show the same reading.  |
//|                                                                   |
//|   For each 5-minute step of the cash session, sigma = the average |
//|   of |close at the end of that step / session open - 1| over the  |
//|   last InpNoiseDays sessions. Today's bands at that step:         |
//|     upper = max(open, previous cash close) x (1 + mult x sigma)   |
//|     lower = min(open, previous cash close) x (1 - mult x sigma)   |
//|   The reading is how far price is beyond max / min(open, previous |
//|   cash close), in sigmas: 1.0 = on the band at mult 1. The paper  |
//|   uses 1-minute bars and checks at :00 / :30; this uses M5 bars.  |
//|   Cash hours only. Insight only: no signals.                      |
//|                                                                   |
//|   Reads InpNoiseDays and InpNoiseMult from the including program. |
//|   Include IndexSessions.mqh first (sessions, DST, g_now) and call |
//|   UpdateSession() before INA_Update().                            |
//+------------------------------------------------------------------+
#define INA_TF          PERIOD_M5
#define INA_STEP        300       // s per step (one M5 bar)
#define INA_MAX_STEPS   288       // 24 hours of steps
#define INA_OPEN_GRACE  900       // a session's first bar must start within 15 min of the open

//--- reading states
#define INA_NONE  0               // no known cash session
#define INA_WAIT  1               // M5 history loading, or too few sessions in it
#define INA_SHUT  2               // cash session closed
#define INA_OK    3

struct INA_State
  {
   int      state;                 // INA_*
   datetime profFor;               // open (server) of the session the profile was built for
   int      days;                  // sessions found for the profile
   int      steps;                 // 5-minute steps in the session
   double   sigma[INA_MAX_STEPS];  // usual |move from the open| at the end of each step (fraction)
   double   prevClose;             // previous session's last close
   datetime prevOpen;              // previous session's open (server)
   double   open;                  // today's cash open
   double   price;                 // latest close
   int      step;                  // current step
   double   sig;                   // sigma at the current step
   double   hiRef, loRef;          // max / min(open, previous close)
   double   upper, lower;          // bands now
   int      dir;                   // +1 above hiRef, -1 below loRef, 0 between them
   double   mult;                  // distance beyond hiRef / loRef in sigmas
   bool     beyond;                // mult >= InpNoiseMult: outside the noise area
   datetime since;                 // close of the first M5 bar of the current run outside; 0 = only now
  };

//+------------------------------------------------------------------+
void INA_Reset(INA_State &s)
  {
   s.state = INA_NONE; s.profFor = 0; s.days = 0; s.steps = 0;
   ArrayInitialize(s.sigma, 0.0);
   s.prevClose = 0.0; s.prevOpen = 0; s.open = 0.0; s.price = 0.0; s.step = 0; s.sig = 0.0;
   s.hiRef = 0.0; s.loRef = 0.0; s.upper = 0.0; s.lower = 0.0;
   s.dir = 0; s.mult = 0.0; s.beyond = false; s.since = 0;
  }
//+------------------------------------------------------------------+
int INA_Days()
  {
   return((InpNoiseDays < 2) ? 2 : (InpNoiseDays > 60) ? 60 : InpNoiseDays);
  }
//+------------------------------------------------------------------+
double INA_Mult()
  {
   return((InpNoiseMult <= 0.0) ? 1.0 : InpNoiseMult);
  }
//+------------------------------------------------------------------+
//| First bar opening at or after t (bars oldest first).              |
//+------------------------------------------------------------------+
int INA_FirstAtOrAfter(const MqlRates &r[], const int n, const datetime t)
  {
   int lo = 0, hi = n;
   while(lo < hi)
     {
      int mid = (lo + hi) / 2;
      if(r[mid].time < t)
         lo = mid + 1;
      else
         hi = mid;
     }
   return(lo);
  }
//+------------------------------------------------------------------+
//| sigma per step from the last INA_Days() sessions before the one   |
//| opening at todayOpen, and the previous session's close. A day     |
//| without a bar near the open (holiday) is skipped; an early close  |
//| only counts the steps it traded. False while M5 history loads or  |
//| too few sessions are found.                                       |
//+------------------------------------------------------------------+
bool INA_BuildProfile(INA_State &s, const string sym, const IXS_Session &ss,
                      const datetime todayOpen, const datetime todayClose)
  {
   int want  = INA_Days();
   int scan  = want * 7 / 5 + 14;                 // calendar days searched
   int steps = (int)(((long)todayClose - (long)todayOpen + INA_STEP - 1) / INA_STEP);
   if(steps < 1)
      return(false);
   if(steps > INA_MAX_STEPS)
      steps = INA_MAX_STEPS;

   MqlRates r[];
   ArraySetAsSeries(r, false);
   int n = CopyRates(sym, INA_TF, (datetime)((long)todayOpen - (long)scan * 86400),
                     (datetime)((long)todayOpen - 1), r);
   if(n <= 0)
      return(false);

   double sum[INA_MAX_STEPS];
   int    cnt[INA_MAX_STEPS];
   ArrayInitialize(sum, 0.0);
   ArrayInitialize(cnt, 0);
   int found = 0;
   s.prevClose = 0.0;
   s.prevOpen  = 0;

   datetime day = DayStart(todayOpen) + 86400;    // the exchange date can run a day ahead
   for(int k = 0; k <= scan + 1 && found < want; k++, day -= 86400)
     {
      if(!IsWeekday(day))
         continue;
      datetime o, c;
      SessionOn(ss, day, o, c);
      if(o >= todayOpen)
         continue;
      int a = INA_FirstAtOrAfter(r, n, o);
      if(a >= n || r[a].time >= c || (long)r[a].time - (long)o >= INA_OPEN_GRACE)
         continue;                                // no trading near the open: holiday or a gap
      double op = r[a].open;
      if(op <= 0.0)
         continue;
      int b = a;                                  // the session's last bar
      while(b + 1 < n && r[b + 1].time < c)
         b++;
      // the close at the end of step j = the last bar opening before o + (j + 1) steps
      int idx = a;
      for(int j = 0; j < steps; j++)
        {
         datetime stepStart = (datetime)((long)o + (long)j * INA_STEP);
         if(stepStart > r[b].time)
            break;                                // early close: no later steps that day
         datetime stepEnd = (datetime)((long)stepStart + INA_STEP);
         while(idx + 1 <= b && r[idx + 1].time < stepEnd)
            idx++;
         sum[j] += MathAbs(r[idx].close / op - 1.0);
         cnt[j]++;
        }
      if(found == 0)
        {
         s.prevClose = r[b].close;
         s.prevOpen  = o;
        }
      found++;
     }
   s.days = found;
   if(found < want)
      return(false);

   int    need = (want + 1) / 2;
   double last = 0.0;
   for(int j = 0; j < steps; j++)
     {
      if(cnt[j] >= need && sum[j] > 0.0)
         last = sum[j] / cnt[j];
      s.sigma[j] = last;                          // a step most sessions lack keeps the step before's value
     }
   if(s.sigma[0] <= 0.0)
      return(false);
   s.steps   = steps;
   s.profFor = todayOpen;
   return(true);
  }
//+------------------------------------------------------------------+
//| Today's reading, from M5 bars since the cash open. Call after     |
//| UpdateSession(ss, sym).                                           |
//+------------------------------------------------------------------+
void INA_Update(INA_State &s, const string sym, const IXS_Session &ss)
  {
   if(!ss.hasSess || ss.sOpen <= 0)
     {
      s.state = INA_NONE;
      return;
     }
   if(!ss.isOpen)
     {
      s.state = INA_SHUT;
      return;
     }
   if(s.profFor != ss.sOpen && !INA_BuildProfile(s, sym, ss, ss.sOpen, ss.sClose))
     {
      s.state = INA_WAIT;
      return;
     }

   MqlRates t[];
   ArraySetAsSeries(t, false);
   int n = CopyRates(sym, INA_TF, ss.sOpen, g_now, t);
   if(n <= 0 || (long)t[0].time - (long)ss.sOpen >= INA_OPEN_GRACE)
     {
      s.state = INA_WAIT;
      return;
     }

   double m = INA_Mult();
   s.open  = t[0].open;
   s.price = t[n - 1].close;
   s.step  = (int)(((long)g_now - (long)ss.sOpen) / INA_STEP);
   if(s.step >= s.steps)
      s.step = s.steps - 1;
   if(s.step < 0)
      s.step = 0;
   s.sig   = s.sigma[s.step];
   s.hiRef = MathMax(s.open, s.prevClose);
   s.loRef = MathMin(s.open, s.prevClose);
   s.upper = s.hiRef * (1.0 + m * s.sig);
   s.lower = s.loRef * (1.0 - m * s.sig);
   s.dir   = (s.price > s.hiRef) ? 1 : (s.price < s.loRef) ? -1 : 0;
   s.mult  = 0.0;
   if(s.sig > 0.0 && s.dir > 0)
      s.mult = (s.price / s.hiRef - 1.0) / s.sig;
   if(s.sig > 0.0 && s.dir < 0)
      s.mult = (1.0 - s.price / s.loRef) / s.sig;
   s.beyond = (s.mult >= m);

   // how long it has stayed outside: the run of closed M5 bars outside
   // the band (each against its own step's band), newest first
   s.since = 0;
   if(s.beyond)
     {
      int last = n - 1;
      if((long)t[last].time + INA_STEP > (long)g_now)
         last--;                                  // the newest bar is still forming
      for(int j = last; j >= 0; j--)
        {
         int sj = (int)(((long)t[j].time - (long)ss.sOpen) / INA_STEP);
         if(sj >= s.steps)
            sj = s.steps - 1;
         if(sj < 0)
            sj = 0;
         bool out = (s.dir > 0) ? (t[j].close >= s.hiRef * (1.0 + m * s.sigma[sj]))
                                : (t[j].close <= s.loRef * (1.0 - m * s.sigma[sj]));
         if(!out)
            break;
         s.since = (datetime)((long)t[j].time + INA_STEP);
        }
     }
   s.state = INA_OK;
  }
//+------------------------------------------------------------------+
//| Cell text: up arrow 1.4x, down arrow 0.6x, or 0.0x (between the   |
//| open and the previous close).                                     |
//+------------------------------------------------------------------+
string INA_Text(const INA_State &s)
  {
   double v = (s.mult > 99.0) ? 99.0 : s.mult;
   string num   = (v < 9.95) ? StringFormat("%.1f", v) : StringFormat("%.0f", v);
   string arrow = (s.dir > 0) ? "\x2191" : (s.dir < 0) ? "\x2193" : "";
   return(arrow + num + "\x00D7");
  }
//+------------------------------------------------------------------+
//| Time outside: "held 1h20", "just out"; "inside" when inside.      |
//+------------------------------------------------------------------+
string INA_HeldText(const INA_State &s)
  {
   if(s.state != INA_OK || !s.beyond)
      return("inside");
   int mins = (s.since > 0) ? (int)(((long)g_now - (long)s.since) / 60) : 0;
   return((mins < 1) ? "just out" : "held " + MinsText(mins));
  }
//+------------------------------------------------------------------+
string INA_Legend()
  {
   return(StringFormat("NOISE (cash hours): how far price has moved from the cash open, in usual moves for this "
                       "time of day: the average move from the open at each 5 minutes of the session over the last "
                       "%d sessions (the Noise Area of Zarattini, Aziz & Barbon, 2024). Bold \x2191 / \x2193 at "
                       "%.1f\x00D7 or more = outside the noise area, an unusual move for this hour. Up moves count "
                       "from the open or the last cash close, whichever is higher, down moves from the lower one, "
                       "so a gap alone doesn't count. Insight only.", INA_Days(), INA_Mult()));
  }
//+------------------------------------------------------------------+
//| Tooltip for one reading: the bands, where price is and for how    |
//| long, the open, the previous close and the usual move by close.  |
//+------------------------------------------------------------------+
string INA_Tip(const INA_State &s, const string name, const string sym)
  {
   if(s.state == INA_NONE)
      return(name + ": no known cash session, so no noise area.");
   if(s.state == INA_SHUT)
      return(name + ": cash session closed. The noise area runs in cash hours only.");
   if(s.state == INA_WAIT)
      return(StringFormat("%s: loading M5 history for the noise area (%d of %d sessions found so far).",
                          name, s.days, INA_Days()));

   int    dg   = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   double usual = 100.0 * s.sig;
   string where;
   if(s.dir == 0)
      where = StringFormat("Price %s is between today's open and the last cash close: no move beyond either.",
                           DoubleToString(s.price, dg));
   else
      where = StringFormat("Price %s is %s: %.1f\x00D7 the usual move from the open by now (%.2f%%).",
                           DoubleToString(s.price, dg),
                           s.beyond ? ((s.dir > 0) ? "above the upper band" : "below the lower band")
                                    : ((s.dir > 0) ? "inside the noise area, leaning up" : "inside the noise area, leaning down"),
                           s.mult, usual);
   string held = "";
   if(s.beyond)
     {
      if(s.since > 0)
         held = StringFormat(" Outside at every 5-minute close since %s server (%s).", TimeToString(s.since, TIME_MINUTES),
                             MinsText((int)(((long)g_now - (long)s.since) / 60)));
      else
         held = " It has only just moved out: no 5-minute close outside yet.";
     }
   double gap = (s.prevClose > 0.0) ? 100.0 * (s.open / s.prevClose - 1.0) : 0.0;
   return(StringFormat("%s noise area now: upper %s, lower %s. %s%s Open %s, last cash close %s (gap %+.2f%%). "
                       "Usual move from the open by the close: %.2f%%. From the last %d sessions.",
                       name, DoubleToString(s.upper, dg), DoubleToString(s.lower, dg), where, held,
                       DoubleToString(s.open, dg), DoubleToString(s.prevClose, dg), gap,
                       100.0 * s.sigma[s.steps - 1], s.days));
  }
//+------------------------------------------------------------------+
