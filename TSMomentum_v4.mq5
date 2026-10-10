//+------------------------------------------------------------------+
//|                                                TSMomentum_v4.mq5  |
//|     Time Series Momentum with anti-whipsaw improvements:         |
//|       (1) Trend significance gate. Default is a return-based     |
//|           t-stat (mean / SE of bar returns), ~N(0,1) when there  |
//|           is no trend. The v2/v3 OLS price-on-time t-stat is     |
//|           kept as a legacy option (inflated: residuals are       |
//|           autocorrelated, |t|>=2 on ~87% of random walks).       |
//|       (3) Baz et al. (2015) smooth EMA-crossover response signal |
//|     Trend PHASE engine + phase dashboard + MT5 alerts (from v3). |
//|     Phase is written to buffer 4 for iCustom consumers.          |
//|                                                                  |
//|     v4 changes vs v3:                                            |
//|       - valid t-stat (above); phase thresholds rescaled for it   |
//|       - Baz crossover normalized by each bar's own price std     |
//|       - all rolling stats O(1) per bar via prefix sums and       |
//|         incremental EMAs; InpMaxBars caps history calculated,    |
//|         so template / profile loads don't stall the terminal     |
//|       - panel redraws only when displayed values change, and     |
//|         can show the last closed bar                             |
//|       - no alert for a phase change that happened before the    |
//|         indicator was loaded (template / profile / restart)      |
//|       - optional direction / trend sign agreement on the signal  |
//|       - adaptive lookback: shorter while price moves cleanly,    |
//|         longer in chop (Kaufman efficiency ratio vs its random-  |
//|         walk level). Simulated on random walks it passes fewer   |
//|         false trends than a fixed 96 at the same threshold.      |
//|     Buffers: 0 signal, 1 raw ret, 2 t-stat, 3 Baz, 4 phase,      |
//|              5 lookback in use (bars).                           |
//|     EAs should read shift 1; shift 0 is the forming bar.         |
//+------------------------------------------------------------------+
#property copyright "Built for Galib"
#property version   "4.00"
#property indicator_chart_window
#property indicator_buffers 6
#property indicator_plots   1

#property indicator_label1  "TSM_Signal"
#property indicator_type1   DRAW_NONE
#property indicator_color1  clrNONE

//============================ PHASES =================================
#define PHASE_NONE      0   // no significant trend
#define PHASE_EMERGING  1   // trend just turned significant
#define PHASE_HEALTHY   2   // clean trend, conviction with it
#define PHASE_OVEREXT   3   // trend strong but conviction fading from a peak
#define PHASE_PULLBACK  4   // trend intact, conviction flipped against it
#define PHASE_REENTRY   5   // conviction just flipped back to trend side
#define PHASE_BREAKDOWN 6   // trend lost significance after being active

enum ENUM_TSTAT_METHOD
  {
   TSTAT_RETURNS    = 0,  // Returns: mean/SE of bar returns
   TSTAT_OLS_LEGACY = 1   // Legacy v3: OLS log-price on time (inflated)
  };

//============================ INPUTS =================================
input int     InpLookback        = 96;     // Lookback (bars) for momentum & t-stat (centre if adaptive)
input bool    InpAdaptiveLookback = true;  // Adapt lookback: shorter in clean trends, longer in chop
input int     InpLookbackMin     = 32;     // Adaptive: shortest lookback (clean trend)
input int     InpLookbackMax     = 288;    // Adaptive: longest lookback (choppy market)
input int     InpErWindow        = 96;     // Adaptive: efficiency-ratio window (bars)
input int     InpErSmooth        = 20;     // Adaptive: EMA span smoothing the ratio
input double  InpErStrong        = 0.5;    // Adaptive: ratio treated as a fully clean trend
input int     InpVolLookback     = 96;     // Lookback (bars) for volatility scaling
input double  InpTargetVol       = 0.10;   // Annualized target vol for sizing
input bool    InpUseLogReturns   = true;   // Log returns (true) or simple, for the lookback return
input ENUM_APPLIED_PRICE InpPrice = PRICE_CLOSE; // Price source
input double  InpBarsPerYear     = 0.0;    // Bars/year for annualizing vol (0 = auto, 24h x 5d)
input int     InpMaxBars         = 5000;   // Bars to calculate (0 = all history)

//--- (1) trend significance filter
input bool    InpUseTStatFilter  = true;   // Gate signal on trend significance
input ENUM_TSTAT_METHOD InpTStatMethod = TSTAT_RETURNS; // t-stat method
input double  InpTStatThreshold  = 1.5;    // |t| must exceed this (use ~2.0 with legacy)
input double  InpMinMovePct      = 0.0;    // Min |lookback return| % (0 = off; legacy used 0.15)
input bool    InpRequireAgreement = true;  // Signal flat when direction and trend t disagree

//--- (3) Baz et al. smooth response signal (replaces binary sign)
input bool    InpUseBazSignal    = true;   // Use smooth response instead of sign()
input string  InpBazShort        = "8,16,32";   // Short EMA spans (S_k)
input string  InpBazLong         = "24,48,96";  // Long EMA spans (L_k)
input int     InpBazVolWin       = 63;     // Window for price std normalization
input int     InpBazSmoothWin    = 252;    // Window to normalize the response

//--- Phase engine
input double  InpHealthyTStat    = 2.5;    // |t| above this = established (use ~3.0 with legacy)
input double  InpBazDeadZone     = 0.10;   // |Baz| below this = neutral (no direction)
input double  InpPeakLevel       = 0.80;   // Conviction peak that can mark overextension
input double  InpFadeAmount      = 0.25;   // Fade from peak to call OVEREXTENDED
input int     InpPeakWindow      = 20;     // Bars to search for the conviction peak
input int     InpReentryWindow   = 6;      // Bars RE-ENTRY stays active after the flip
input int     InpBreakdownBars   = 6;      // Bars BREAKING DOWN shows after trend dies

//--- Alerts on phase change (evaluated on closed bars, once per bar)
input bool    InpAlertPopup      = false;  // MT5 popup Alert()
input bool    InpAlertPush       = true;   // Push to MetaQuotes mobile app
input bool    InpAlertSound      = false;  // Play sound
input string  InpAlertSoundFile  = "alert2.wav"; // Sound file

//--- Panel
input bool    InpShowPanel       = true;   // Draw the dashboard (iCustom callers set false)
input bool    InpUseClosedBar    = true;   // Panel shows last closed bar (matches alerts)
input ENUM_BASE_CORNER InpCorner = CORNER_RIGHT_UPPER;
input int     InpPanelX          = 10;              // margin from the corner's side edge (px)
input int     InpPanelY          = 10;              // margin from the corner's top/bottom edge (px)
input color   InpLongColor       = C'38,166,91';    // green
input color   InpShortColor      = C'231,76,60';    // red
input color   InpFlatColor       = C'149,165,166';  // muted grey
input color   InpHeadColor       = clrWhite;        // primary text
input color   InpDimColor        = C'127,140,141';  // secondary/label text
input color   InpWarnColor       = C'241,196,15';   // amber warning
input color   InpPanelBg         = C'24,28,33';     // panel background
input color   InpPanelBorder     = C'52,73,94';     // panel border
input int     InpFontSize        = 9;
input int     InpHeadlineSize    = 12;              // phase line font
input string  InpFontName        = "Segoe UI";
input string  InpHeadlineFont    = "Segoe UI Semibold";
input string  InpMeterFont       = "Consolas";      // monospace for meters
input bool    InpShowMeters      = true;            // show block meters (else words)
input bool    InpShowRawNumbers  = true;            // show t / Baz / size numbers
input int     InpPanelWidth      = 200;             // panel width at 100% display scaling (px)

//============================ BUFFERS ===============================
double SignalBuffer[];   // 0: final signed scaled signal
double RawRetBuffer[];   // 1: raw lookback return
double TStatBuffer[];    // 2: trend t-stat
double BazBuffer[];      // 3: smooth response in [-~1,1]
double PhaseBuffer[];    // 4: phase code (PHASE_* above)
double LookbackBuffer[]; // 5: lookback in use at each bar (bars)

//============================ STATE =================================
// Internal series use a local index j = i - g_base (g_base > 0 when
// InpMaxBars limits the history). Prefix sums make every rolling
// window O(1): sum over (j-n, j] = c[j] - c[j-n].
struct BazPair
  {
   double alphaS;
   double alphaL;
   double emaS[];
   double emaL[];
   double q[];          // (EMA_S - EMA_L) / price std at that bar
   double q1[];         // prefix sum of q
   double q2[];         // prefix sum of q^2
  };

BazPair g_pairs[];
int     g_bazPairs = 0;

double  g_price[];      // applied price
double  g_r1[];         // prefix sum of 1-bar log returns
double  g_r2[];         // prefix sum of squared 1-bar log returns
double  g_a1[];         // prefix sum of absolute 1-bar log returns
double  g_ers[];        // smoothed efficiency ratio
double  g_p1[];         // prefix sum of (price - g_pRef)
double  g_p2[];         // prefix sum of (price - g_pRef)^2
double  g_pRef = 0.0;   // price offset for precision in g_p1/g_p2

int     g_base      = 0;  // chart index of local index 0
int     g_needed    = 0;  // first local index with every input valid
int     g_bazQStart = 0;  // first local index with a valid q
int     g_bazNeeded = 0;  // first local index with a valid Baz signal

double  g_barsPerYear = 0.0;
string  g_objPrefix   = "TSM4_";
datetime g_lastAlertBar = 0;
string  g_panelKey    = "";
double  g_scale       = 1.0;  // display scaling (fonts grow with DPI, pixels don't)
int     g_panelW      = 0;
int     g_panelH      = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   SetIndexBuffer(0, SignalBuffer, INDICATOR_DATA);
   SetIndexBuffer(1, RawRetBuffer, INDICATOR_CALCULATIONS);
   SetIndexBuffer(2, TStatBuffer,  INDICATOR_CALCULATIONS);
   SetIndexBuffer(3, BazBuffer,    INDICATOR_CALCULATIONS);
   SetIndexBuffer(4, PhaseBuffer,  INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, LookbackBuffer, INDICATOR_CALCULATIONS);

   IndicatorSetString(INDICATOR_SHORTNAME, "TS Momentum v4");
   IndicatorSetInteger(INDICATOR_DIGITS, 4);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, 0.0);

   g_barsPerYear = (InpBarsPerYear > 0.0) ? InpBarsPerYear : BarsPerYear();

   if(InpLookback < 3 || InpVolLookback < 2)
     {
      Print("TSMomentum v4: lookback>=3 and volLookback>=2 required");
      return(INIT_PARAMETERS_INCORRECT);
     }

   if(InpAdaptiveLookback)
     {
      if(InpLookbackMin < 3 || InpLookbackMin > InpLookback || InpLookback > InpLookbackMax)
        {
         Print("TSMomentum v4: adaptive lookback needs 3 <= min <= lookback <= max");
         return(INIT_PARAMETERS_INCORRECT);
        }
      if(InpErWindow < 2 || InpErSmooth < 1 || InpErStrong <= 1.0 / MathSqrt((double)InpErWindow))
        {
         Print("TSMomentum v4: ER window>=2, smooth>=1, and ER strong must exceed 1/sqrt(ER window)");
         return(INIT_PARAMETERS_INCORRECT);
        }
     }

   int maxLookback = InpAdaptiveLookback ? InpLookbackMax : InpLookback;
   g_needed = MathMax(maxLookback, InpVolLookback) + 1;
   if(InpAdaptiveLookback)
      g_needed = MathMax(g_needed, InpErWindow + 1);

   int bazShort[], bazLong[];
   int ns = ParseIntCSV(InpBazShort, bazShort);
   int nl = ParseIntCSV(InpBazLong,  bazLong);
   g_bazPairs = 0;
   if(InpUseBazSignal)
     {
      if(ns == 0 || ns != nl)
        {
         Print("TSMomentum v4: Baz short/long span lists must be non-empty and equal length");
         return(INIT_PARAMETERS_INCORRECT);
        }
      for(int i = 0; i < ns; i++)
         if(bazShort[i] >= bazLong[i] || bazShort[i] < 1)
           {
            Print("TSMomentum v4: each Baz short span must be >=1 and < its long span");
            return(INIT_PARAMETERS_INCORRECT);
           }
      if(InpBazVolWin < 2 || InpBazSmoothWin < 2)
        {
         Print("TSMomentum v4: Baz vol and smooth windows must be >=2");
         return(INIT_PARAMETERS_INCORRECT);
        }

      g_bazPairs = ns;
      ArrayResize(g_pairs, ns);
      for(int i = 0; i < ns; i++)
        {
         g_pairs[i].alphaS = 2.0 / (bazShort[i] + 1.0);
         g_pairs[i].alphaL = 2.0 / (bazLong[i] + 1.0);
        }

      // EMAs seeded at local bar 0 need ~3 long spans to forget the
      // seed (residual weight ~e^-6); q also needs a full price window.
      g_bazQStart = MathMax(InpBazVolWin, 3 * MaxIntArray(bazLong));
      g_bazNeeded = g_bazQStart + InpBazSmoothWin;
      g_needed    = MathMax(g_needed, g_bazNeeded);
     }

   g_scale = MathMax(1.0, TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 96.0);

   // Clear panel objects left by an earlier instance or saved inside a
   // template (possibly an older layout); the panel is redrawn on the
   // first calculation.
   ObjectsDeleteAll(0, g_objPrefix);

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   // Template apply / timeframe switch / recompile can run the NEW
   // instance's OnInit before the OLD instance's OnDeinit. Deleting
   // here would wipe the panel the new instance just drew, leaving it
   // blank until the next tick. Only delete when truly removed.
   if(reason == REASON_TEMPLATE || reason == REASON_CHARTCHANGE ||
      reason == REASON_RECOMPILE)
      return;   // new instance reuses and re-styles the objects

   ObjectsDeleteAll(0, g_objPrefix);
   ChartRedraw();
  }

//+------------------------------------------------------------------+
double BarsPerYear()
  {
   int secs = PeriodSeconds(_Period);
   if(secs <= 0) return(252.0);
   double tradingSecondsPerYear = 6240.0 * 3600.0; // 5d*24h*52w
   return(tradingSecondsPerYear / (double)secs);
  }

//+------------------------------------------------------------------+
double AppliedPrice(const int i,
                    const double &o[], const double &h[],
                    const double &l[], const double &c[])
  {
   switch(InpPrice)
     {
      case PRICE_OPEN:     return(o[i]);
      case PRICE_HIGH:     return(h[i]);
      case PRICE_LOW:      return(l[i]);
      case PRICE_MEDIAN:   return((h[i] + l[i]) / 2.0);
      case PRICE_TYPICAL:  return((h[i] + l[i] + c[i]) / 3.0);
      case PRICE_WEIGHTED: return((h[i] + l[i] + 2.0 * c[i]) / 4.0);
      default:             return(c[i]);
     }
  }

//+------------------------------------------------------------------+
//| Keep internal series the same length as the calculated history.  |
//+------------------------------------------------------------------+
void ResizeState(const int n)
  {
   if(ArraySize(g_price) == n) return;
   ArrayResize(g_price, n, 1000);
   ArrayResize(g_r1,    n, 1000);
   ArrayResize(g_r2,    n, 1000);
   ArrayResize(g_a1,    n, 1000);
   ArrayResize(g_ers,   n, 1000);
   ArrayResize(g_p1,    n, 1000);
   ArrayResize(g_p2,    n, 1000);
   for(int p = 0; p < g_bazPairs; p++)
     {
      ArrayResize(g_pairs[p].emaS, n, 1000);
      ArrayResize(g_pairs[p].emaL, n, 1000);
      ArrayResize(g_pairs[p].q,    n, 1000);
      ArrayResize(g_pairs[p].q1,   n, 1000);
      ArrayResize(g_pairs[p].q2,   n, 1000);
     }
  }

//+------------------------------------------------------------------+
//| Sample std of the n values ending at j, from prefix sums.        |
//| Requires j - n >= 0.                                             |
//+------------------------------------------------------------------+
double WindowStd(const double &c1[], const double &c2[], const int j, const int n)
  {
   double s  = c1[j] - c1[j - n];
   double s2 = c2[j] - c2[j - n];
   double var = (s2 - s * s / n) / (n - 1);
   return((var > 0.0) ? MathSqrt(var) : 0.0);
  }

//+------------------------------------------------------------------+
//| Advance all prefix sums / EMAs / q to local bar j.               |
//+------------------------------------------------------------------+
void UpdateState(const int j)
  {
   double p = g_price[j];

   if(j == 0)
     {
      g_pRef = p;
      g_r1[0] = 0.0;
      g_r2[0] = 0.0;
      g_a1[0] = 0.0;
      g_p1[0] = 0.0;
      g_p2[0] = 0.0;
     }
   else
     {
      double prev = g_price[j - 1];
      double r = (p > 0.0 && prev > 0.0) ? MathLog(p / prev) : 0.0;
      double d = p - g_pRef;
      g_r1[j] = g_r1[j - 1] + r;
      g_r2[j] = g_r2[j - 1] + r * r;
      g_a1[j] = g_a1[j - 1] + MathAbs(r);
      g_p1[j] = g_p1[j - 1] + d;
      g_p2[j] = g_p2[j - 1] + d * d;
     }

   // Kaufman efficiency ratio: |net move| / path length over the
   // window, EMA-smoothed so the lookback drifts rather than jumps.
   // Seeded at its random-walk level (1/sqrt(window)).
   if(InpAdaptiveLookback)
     {
      double er0 = 1.0 / MathSqrt((double)InpErWindow);
      if(j < InpErWindow)
         g_ers[j] = er0;
      else
        {
         double path = g_a1[j] - g_a1[j - InpErWindow];
         double er = (path > 1e-15) ? MathAbs(g_r1[j] - g_r1[j - InpErWindow]) / path : 0.0;
         double alpha = 2.0 / (InpErSmooth + 1.0);
         g_ers[j] = alpha * er + (1.0 - alpha) * g_ers[j - 1];
        }
     }

   if(g_bazPairs == 0) return;

   // Baz et al. (2015): q = (EMA_S - EMA_L) / std(price, VolWin),
   // using the price std at this same bar.
   double priceStd = (j >= InpBazVolWin) ? WindowStd(g_p1, g_p2, j, InpBazVolWin) : 0.0;

   for(int k = 0; k < g_bazPairs; k++)
     {
      if(j == 0)
        {
         g_pairs[k].emaS[0] = p;
         g_pairs[k].emaL[0] = p;
        }
      else
        {
         g_pairs[k].emaS[j] = g_pairs[k].alphaS * p + (1.0 - g_pairs[k].alphaS) * g_pairs[k].emaS[j - 1];
         g_pairs[k].emaL[j] = g_pairs[k].alphaL * p + (1.0 - g_pairs[k].alphaL) * g_pairs[k].emaL[j - 1];
        }

      double q = (j >= g_bazQStart && priceStd > 1e-12)
                 ? (g_pairs[k].emaS[j] - g_pairs[k].emaL[j]) / priceStd
                 : 0.0;
      g_pairs[k].q[j]  = q;
      g_pairs[k].q1[j] = ((j > 0) ? g_pairs[k].q1[j - 1] : 0.0) + q;
      g_pairs[k].q2[j] = ((j > 0) ? g_pairs[k].q2[j - 1] : 0.0) + q * q;
     }
  }

//+------------------------------------------------------------------+
//| Lookback in use at local bar j. Adaptive mode maps the smoothed  |
//| efficiency ratio onto [min, max] geometrically:                  |
//|   ER at random-walk level (1/sqrt(window)) -> InpLookback        |
//|   ER rising to InpErStrong (clean trend)    -> InpLookbackMin    |
//|   ER falling to 0 (pure chop)               -> InpLookbackMax    |
//+------------------------------------------------------------------+
int LookbackAt(const int j)
  {
   if(!InpAdaptiveLookback) return(InpLookback);

   double er0 = 1.0 / MathSqrt((double)InpErWindow);
   double ers = g_ers[j];
   double n;
   if(ers >= er0)
     {
      double x = MathMin(1.0, (ers - er0) / (InpErStrong - er0));
      n = InpLookback * MathPow((double)InpLookbackMin / InpLookback, x);
     }
   else
     {
      double x = (er0 - ers) / er0;
      n = InpLookback * MathPow((double)InpLookbackMax / InpLookback, x);
     }
   int lb = (int)MathRound(n);
   if(lb < InpLookbackMin) lb = InpLookbackMin;
   if(lb > InpLookbackMax) lb = InpLookbackMax;
   return(lb);
  }

//+------------------------------------------------------------------+
//| Return-based trend t-stat: mean log return / its standard error  |
//| = lookback log return / (bar return std * sqrt(n)).             |
//+------------------------------------------------------------------+
double ReturnTStat(const int j, const int n)
  {
   double sd = WindowStd(g_r1, g_r2, j, n);
   if(sd < 1e-15) return(0.0);
   return((g_r1[j] - g_r1[j - n]) / (sd * MathSqrt((double)n)));
  }

//+------------------------------------------------------------------+
//| Legacy trend t-stat: OLS of log(price) on time over the lookback.|
//| Inflated (autocorrelated residuals); kept for A/B only. O(n).    |
//+------------------------------------------------------------------+
double LegacyTrendTStat(const int j, const int n)
  {
   if(j < n || n <= 2) return(0.0);

   double sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0;
   for(int k = 0; k < n; k++)
     {
      double price = g_price[j - (n - 1) + k];
      double y = (InpUseLogReturns && price > 0.0) ? MathLog(price) : price;
      double x = (double)k;
      sx += x; sy += y; sxx += x * x; sxy += x * y;
     }
   double dn = (double)n;
   double denom = (dn * sxx - sx * sx);
   if(MathAbs(denom) < 1e-12) return(0.0);

   double slope = (dn * sxy - sx * sy) / denom;
   double intercept = (sy - slope * sx) / dn;

   double sse = 0.0;
   for(int k = 0; k < n; k++)
     {
      double price = g_price[j - (n - 1) + k];
      double y = (InpUseLogReturns && price > 0.0) ? MathLog(price) : price;
      double e = y - (intercept + slope * (double)k);
      sse += e * e;
     }
   double s2 = sse / (dn - 2.0);
   double sxxc = sxx - (sx * sx) / dn;
   if(sxxc < 1e-12 || s2 <= 0.0) return(0.0);
   double seSlope = MathSqrt(s2 / sxxc);
   if(seSlope < 1e-15) return(0.0);

   return(slope / seSlope);
  }

//+------------------------------------------------------------------+
//| Baz et al. smooth response at local bar j, roughly in [-1,1].    |
//| y = q / std(q over SmoothWin); f(y) = y*exp(-y^2/4)/0.89;        |
//| averaged across the EMA pairs.                                   |
//+------------------------------------------------------------------+
double BazSignalAt(const int j)
  {
   if(j < g_bazNeeded) return(0.0);

   double accum = 0.0; int used = 0;
   for(int p = 0; p < g_bazPairs; p++)
     {
      double sd = WindowStd(g_pairs[p].q1, g_pairs[p].q2, j, InpBazSmoothWin);
      if(sd < 1e-12) continue;
      double y = g_pairs[p].q[j] / sd;
      // response function: dampens weak, saturates strong
      accum += y * MathExp(-(y * y) / 4.0) / 0.89;
      used++;
     }

   if(used == 0) return(0.0);
   double sig = accum / used;
   if(sig > 1.0)  sig = 1.0;
   if(sig < -1.0) sig = -1.0;
   return(sig);
  }

//+------------------------------------------------------------------+
bool MoveBigEnough(const double rawRet)
  {
   return(InpMinMovePct <= 0.0 || MathAbs(rawRet) * 100.0 >= InpMinMovePct);
  }

//+------------------------------------------------------------------+
//| Phase engine. Uses TStat/RawRet/Baz buffers at bar i plus the    |
//| phase history at earlier bars (computed sequentially).           |
//+------------------------------------------------------------------+
int ComputePhase(const int i)
  {
   double tstat  = TStatBuffer[i];
   double rawRet = RawRetBuffer[i];
   double conv   = InpUseBazSignal ? BazBuffer[i]
                                   : ((rawRet > 0.0) ? 1.0 : (rawRet < 0.0 ? -1.0 : 0.0));

   bool tSig        = (MathAbs(tstat) >= InpTStatThreshold);
   bool significant = (tSig && MoveBigEnough(rawRet));

   int prev = (i > 0) ? (int)PhaseBuffer[i - 1] : PHASE_NONE;

   //--- trend not significant -> NONE, via a short BREAKING DOWN window
   if(!significant)
     {
      bool wasActive = (prev == PHASE_EMERGING || prev == PHASE_HEALTHY ||
                        prev == PHASE_OVEREXT  || prev == PHASE_PULLBACK ||
                        prev == PHASE_REENTRY);
      if(wasActive)
         return(PHASE_BREAKDOWN);
      if(prev == PHASE_BREAKDOWN)
        {
         int run = 0;
         for(int k = 1; k <= InpBreakdownBars && i - k >= 0; k++)
           {
            if((int)PhaseBuffer[i - k] == PHASE_BREAKDOWN) run++;
            else break;
           }
         if(run < InpBreakdownBars)
            return(PHASE_BREAKDOWN);
        }
      return(PHASE_NONE);
     }

   int trendDir = (tstat > 0.0) ? 1 : -1;
   int convDir  = (conv >  InpBazDeadZone) ?  1 :
                  (conv < -InpBazDeadZone) ? -1 : 0;

   //--- pullback: conviction clearly against the trend
   if(convDir != 0 && convDir != trendDir)
      return(PHASE_PULLBACK);

   //--- re-entry: conviction back with the trend right after a pullback
   if(InpUseBazSignal)
     {
      if(prev == PHASE_PULLBACK && convDir == trendDir)
         return(PHASE_REENTRY);
      if(prev == PHASE_REENTRY)
        {
         int run = 0;
         for(int k = 1; k <= InpReentryWindow + 1 && i - k >= 0; k++)
           {
            if((int)PhaseBuffer[i - k] == PHASE_REENTRY) run++;
            else break;
           }
         if(run < InpReentryWindow)
            return(PHASE_REENTRY);
        }
     }

   //--- emerging vs established
   if(MathAbs(tstat) < InpHealthyTStat)
      return(PHASE_EMERGING);

   //--- overextended: conviction peaked high and is fading, price not turned
   if(InpUseBazSignal)
     {
      double peak = MathAbs(conv);
      for(int k = 1; k <= InpPeakWindow && i - k >= 0; k++)
        {
         double b = BazBuffer[i - k];
         int bd = (b > 0.0) ? 1 : (b < 0.0 ? -1 : 0);
         if(bd == trendDir)
            peak = MathMax(peak, MathAbs(b));
        }
      if(peak >= InpPeakLevel && MathAbs(conv) <= peak - InpFadeAmount)
         return(PHASE_OVEREXT);
     }

   return(PHASE_HEALTHY);
  }

//+------------------------------------------------------------------+
string PhaseName(const int ph, const int trendDir)
  {
   string dot = " " + ShortToString(0x00B7) + " ";
   string d = (trendDir > 0) ? dot + "UP" : (trendDir < 0 ? dot + "DOWN" : "");
   switch(ph)
     {
      case PHASE_EMERGING:  return("EMERGING" + d);
      case PHASE_HEALTHY:   return("HEALTHY" + d);
      case PHASE_OVEREXT:   return("OVEREXTENDED" + d);
      case PHASE_PULLBACK:  return("PULLBACK" + d);
      case PHASE_REENTRY:   return("RE-ENTRY WINDOW" + d);
      case PHASE_BREAKDOWN: return("BREAKING DOWN");
      default:              return("NO TREND");
     }
  }

//+------------------------------------------------------------------+
string PhaseHint(const int ph, const bool tSig, const bool bigEnuf)
  {
   switch(ph)
     {
      case PHASE_EMERGING:  return("young trend - keep size small");
      case PHASE_HEALTHY:   return("trade with the trend");
      case PHASE_OVEREXT:   return("stretched - don't chase");
      case PHASE_PULLBACK:  return("pullback - watch for re-entry");
      case PHASE_REENTRY:   return("pullback ending - entry window");
      case PHASE_BREAKDOWN: return("trend fading - tighten up");
      default:
         if(tSig && !bigEnuf) return("drift too small to trade");
         return("no edge - stand aside");
     }
  }

//+------------------------------------------------------------------+
color PhaseColor(const int ph, const int trendDir)
  {
   color trendClr = (trendDir > 0) ? InpLongColor :
                    (trendDir < 0) ? InpShortColor : InpFlatColor;
   switch(ph)
     {
      case PHASE_EMERGING:
      case PHASE_HEALTHY:
      case PHASE_REENTRY:   return(trendClr);
      case PHASE_OVEREXT:
      case PHASE_PULLBACK:
      case PHASE_BREAKDOWN: return(InpWarnColor);
      default:              return(InpFlatColor);
     }
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   bool full = (prev_calculated <= 0 || prev_calculated > rates_total);
   if(full)
      g_base = (InpMaxBars > 0) ? MathMax(0, rates_total - InpMaxBars - g_needed) : 0;

   int m = rates_total - g_base;
   if(m < g_needed + 2)
      return(0);

   ResizeState(m);

   int start;
   if(full)
     {
      ArrayInitialize(SignalBuffer, 0.0);
      ArrayInitialize(RawRetBuffer, 0.0);
      ArrayInitialize(TStatBuffer,  0.0);
      ArrayInitialize(BazBuffer,    0.0);
      ArrayInitialize(PhaseBuffer,  PHASE_NONE);
      ArrayInitialize(LookbackBuffer, 0.0);
      start = g_base;
      // Phase changes before this load were never seen live: don't
      // alert on them. The first check happens when the next bar opens.
      g_lastAlertBar = time[rates_total - 1];
      g_panelKey = "";   // force a full panel redraw
     }
   else
      start = prev_calculated - 1;

   for(int i = start; i < rates_total; i++)
     {
      int j = i - g_base;
      g_price[j] = AppliedPrice(i, open, high, low, close);
      UpdateState(j);

      if(j < g_needed)
        {
         SignalBuffer[i] = 0.0; RawRetBuffer[i] = 0.0;
         TStatBuffer[i]  = 0.0; BazBuffer[i]    = 0.0;
         PhaseBuffer[i]  = PHASE_NONE; LookbackBuffer[i] = 0.0;
         continue;
        }

      int lb = LookbackAt(j);
      LookbackBuffer[i] = lb;

      //--- raw lookback return
      double pNow  = g_price[j];
      double pPast = g_price[j - lb];
      double rawRet = 0.0;
      if(pPast > 0.0)
         rawRet = InpUseLogReturns ? MathLog(pNow / pPast)
                                   : (pNow / pPast - 1.0);
      RawRetBuffer[i] = rawRet;

      //--- volatility scaling (annualized, from 1-bar log returns)
      double barVol = WindowStd(g_r1, g_r2, j, InpVolLookback);
      double annualVol = barVol * MathSqrt(g_barsPerYear);
      double sizeScalar = 0.0;
      if(annualVol > 1e-12)
        {
         sizeScalar = InpTargetVol / annualVol;
         if(sizeScalar > 5.0) sizeScalar = 5.0;
        }

      //--- direction component: Baz smooth response OR binary sign
      double dirComponent;
      if(InpUseBazSignal)
        {
         double baz = BazSignalAt(j);
         BazBuffer[i] = baz;
         dirComponent = baz;                 // already in [-1,1]
        }
      else
        {
         BazBuffer[i] = 0.0;
         dirComponent = (rawRet > 0.0) ? 1.0 : (rawRet < 0.0 ? -1.0 : 0.0);
        }

      //--- trend t-stat and significance gate
      double tstat = (InpTStatMethod == TSTAT_OLS_LEGACY) ? LegacyTrendTStat(j, lb)
                                                          : ReturnTStat(j, lb);
      TStatBuffer[i] = tstat;

      bool passGate = true;
      if(InpUseTStatFilter)
         passGate = (MathAbs(tstat) >= InpTStatThreshold) && MoveBigEnough(rawRet);

      //--- final signal
      double signal = passGate ? (dirComponent * sizeScalar) : 0.0;

      // Direction and trend disagree (e.g. a pullback against the
      // lookback trend) -> mixed signals, stay flat.
      if(InpRequireAgreement && signal != 0.0 && dirComponent * tstat <= 0.0)
         signal = 0.0;

      SignalBuffer[i] = signal;

      //--- phase (needs the buffers above filled at bar i)
      PhaseBuffer[i] = (double)ComputePhase(i);
     }

   int last = rates_total - 1;

   //--- phase-change alerts, closed bars only, once per bar, live only
   if(!full)
      CheckPhaseAlert(time[last],
                      (int)PhaseBuffer[last - 1],
                      (int)PhaseBuffer[last - 2],
                      TStatBuffer[last - 1],
                      BazBuffer[last - 1]);

   if(InpShowPanel)
     {
      int pi = InpUseClosedBar ? last - 1 : last;
      UpdatePanel(SignalBuffer[pi], RawRetBuffer[pi],
                  TStatBuffer[pi], BazBuffer[pi],
                  (int)PhaseBuffer[pi], (int)LookbackBuffer[pi]);
     }

   return(rates_total);
  }

//+------------------------------------------------------------------+
//| Fire MT5 alerts when the closed-bar phase changed. Checked once  |
//| per new bar.                                                     |
//+------------------------------------------------------------------+
void CheckPhaseAlert(const datetime curBarTime,
                     const int phNew, const int phOld,
                     const double tstat, const double baz)
  {
   if(curBarTime == g_lastAlertBar) return;
   g_lastAlertBar = curBarTime;

   if(phNew == phOld) return;
   if(!InpAlertPopup && !InpAlertPush && !InpAlertSound) return;

   int trendDir = (tstat > 0.0) ? 1 : (tstat < 0.0 ? -1 : 0);
   string msg = StringFormat("%s %s: %s -> %s | t %+.2f baz %+.2f",
                             _Symbol, TFToStr(_Period),
                             PhaseName(phOld, trendDir),
                             PhaseName(phNew, trendDir),
                             tstat, baz);

   if(InpAlertPopup) Alert("TSM v4: " + msg);
   if(InpAlertPush)
     {
      if(!SendNotification("TSM v4: " + msg))
         Print("TSM v4: SendNotification failed (err ", GetLastError(),
               ") - check MetaQuotes ID in Options > Notifications");
     }
   if(InpAlertSound) PlaySound(InpAlertSoundFile);
  }

//+------------------------------------------------------------------+
//| Panel geometry. Layout is designed at 100% display scaling and   |
//| multiplied by g_scale, since MT5 grows fonts with DPI but not    |
//| object pixel distances.                                          |
//+------------------------------------------------------------------+
int Px(const double designPx)
  {
   return((int)MathRound(designPx * g_scale));
  }

int RowPx(const int fontPt)
  {
   // point -> pixel at 96 DPI is 4/3; 1.25 line spacing
   return((int)MathRound(fontPt * 4.0 / 3.0 * 1.25 * g_scale) + Px(2));
  }

bool IsRightCorner()
  {
   return(InpCorner == CORNER_RIGHT_UPPER || InpCorner == CORNER_RIGHT_LOWER);
  }

bool IsLowerCorner()
  {
   return(InpCorner == CORNER_LEFT_LOWER || InpCorner == CORNER_RIGHT_LOWER);
  }

//+------------------------------------------------------------------+
//| Background, sized to g_panelW x g_panelH. A rectangle label is   |
//| always positioned by its top-left point, whatever the corner,    |
//| so right/lower corners add the panel size to the distance.       |
//+------------------------------------------------------------------+
void PlacePanelBg()
  {
   string obj = g_objPrefix + "bg";
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, obj, OBJPROP_CORNER, InpCorner);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, obj, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, obj, OBJPROP_WIDTH, 1);
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, InpPanelX + (IsRightCorner() ? g_panelW : 0));
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, InpPanelY + (IsLowerCorner() ? g_panelH : 0));
   ObjectSetInteger(0, obj, OBJPROP_XSIZE, g_panelW);
   ObjectSetInteger(0, obj, OBJPROP_YSIZE, g_panelH);
   ObjectSetInteger(0, obj, OBJPROP_BGCOLOR, InpPanelBg);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, InpPanelBorder);
   ObjectSetInteger(0, obj, OBJPROP_ZORDER, 0);
  }

//+------------------------------------------------------------------+
//| Text at (xRel, yRel) measured from the panel's top-left, either  |
//| left-aligned at xRel or right-aligned ending at xRel.            |
//+------------------------------------------------------------------+
void PanelText(const string name, const string text,
               const int xRel, const int yRel, const color clr,
               const int fontPt, const string font,
               const bool alignRight = false)
  {
   string obj = g_objPrefix + name;
   if(ObjectFind(0, obj) < 0)
      ObjectCreate(0, obj, OBJ_LABEL, 0, 0, 0);
   int x = IsRightCorner() ? InpPanelX + g_panelW - xRel : InpPanelX + xRel;
   int y = IsLowerCorner() ? InpPanelY + g_panelH - yRel : InpPanelY + yRel;
   ObjectSetInteger(0, obj, OBJPROP_CORNER, InpCorner);
   ObjectSetInteger(0, obj, OBJPROP_ANCHOR, alignRight ? ANCHOR_RIGHT_UPPER : ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, obj, OBJPROP_ZORDER, 1);
   ObjectSetString (0, obj, OBJPROP_FONT, font);
   ObjectSetInteger(0, obj, OBJPROP_FONTSIZE, fontPt);
   ObjectSetInteger(0, obj, OBJPROP_COLOR, clr);
   ObjectSetString (0, obj, OBJPROP_TEXT, text);
  }

//+------------------------------------------------------------------+
string BlockMeter(const double frac01, const int cells = 10)
  {
   double f = frac01;
   if(f < 0.0) f = 0.0;
   if(f > 1.0) f = 1.0;
   int filled = (int)MathRound(f * cells);
   string s = "";
   for(int i = 0; i < cells; i++)
      s += (i < filled) ? ShortToString(0x2588)
                        : ShortToString(0x2591);
   return(s);
  }

//+------------------------------------------------------------------+
//| Trend quality bands. The returns t-stat lives on a ~N(0,1) scale;|
//| the legacy OLS t-stat runs several times larger.                 |
//+------------------------------------------------------------------+
string TrendQualityWord(const double absT)
  {
   bool legacy = (InpTStatMethod == TSTAT_OLS_LEGACY);
   if(absT < InpTStatThreshold) return("no clear trend");
   if(absT < (legacy ? 3.0 : 2.5)) return("forming");
   if(absT < (legacy ? 5.0 : 3.5)) return("solid");
   return("very strong");
  }

//+------------------------------------------------------------------+
double TrendMeterScale()
  {
   return((InpTStatMethod == TSTAT_OLS_LEGACY) ? 8.0 : 4.0);
  }

//+------------------------------------------------------------------+
string ConvictionWord(const double absB)
  {
   if(absB < 0.20) return("weak");
   if(absB < 0.50) return("moderate");
   if(absB < 0.80) return("strong");
   return("very strong");
  }

//+------------------------------------------------------------------+
//| Short phase names for the panel headline (alerts keep the long   |
//| PhaseName wording).                                              |
//+------------------------------------------------------------------+
string PanelPhaseName(const int ph)
  {
   switch(ph)
     {
      case PHASE_EMERGING:  return("EMERGING");
      case PHASE_HEALTHY:   return("HEALTHY");
      case PHASE_OVEREXT:   return("OVEREXTENDED");
      case PHASE_PULLBACK:  return("PULLBACK");
      case PHASE_REENTRY:   return("RE-ENTRY");
      case PHASE_BREAKDOWN: return("BREAKING DOWN");
      default:              return("NO TREND");
     }
  }

//+------------------------------------------------------------------+
//| One meter row: label | meter (or word) | value right-aligned.    |
//+------------------------------------------------------------------+
void MeterRow(const string id, const string label, const double frac01,
              const string word, const string value, const color clr,
              const int y, const int pad)
  {
   PanelText(id + "lbl", label, pad, y, InpDimColor, InpFontSize, InpFontName);
   if(InpShowMeters)
      PanelText(id + "bar", BlockMeter(frac01), Px(50), y, clr, InpFontSize, InpMeterFont);
   else
      PanelText(id + "bar", word, Px(50), y, clr, InpFontSize, InpFontName);
   if(InpShowRawNumbers)
      PanelText(id + "val", value, g_panelW - pad, y, clr, InpFontSize, InpFontName, true);
   else
      ObjectDelete(0, g_objPrefix + id + "val");
  }

//+------------------------------------------------------------------+
void DeleteMeterRow(const string id)
  {
   ObjectDelete(0, g_objPrefix + id + "lbl");
   ObjectDelete(0, g_objPrefix + id + "bar");
   ObjectDelete(0, g_objPrefix + id + "val");
  }

//+------------------------------------------------------------------+
//| Compact phase-first dashboard:                                   |
//|   GBPAUD H2                          BUY 0.85x                   |
//|   HEALTHY (up arrow)                                             |
//|   trade with the trend                                           |
//|   Trend  [meter]                         +2.71                   |
//|   Conv   [meter]                         +0.83                   |
//|   96 bars (arrow) 1.42%                  thr 1.5                 |
//| Skips all object work when nothing it would display has changed  |
//| (most ticks).                                                    |
//+------------------------------------------------------------------+
void UpdatePanel(const double signal, const double rawRet,
                 const double tstat, const double baz, const int phase,
                 const int lookback)
  {
   string key = StringFormat("%d|%+.2f|%.2f|%+.2f|%+.2f|%d",
                             phase, signal, MathAbs(rawRet) * 100.0, tstat, baz, lookback);
   if(key == g_panelKey && ObjectFind(0, g_objPrefix + "bg") >= 0)
      return;
   g_panelKey = key;

   double absT = MathAbs(tstat);
   double absB = MathAbs(baz);
   bool   tSig    = (absT >= InpTStatThreshold);
   bool   bigEnuf = MoveBigEnough(rawRet);
   bool   significant = (tSig && bigEnuf);
   int    trendDir = (tstat > 0.0) ? 1 : (tstat < 0.0 ? -1 : 0);

   int fSmall = MathMax(6, InpFontSize - 1);
   int pad    = Px(8);
   int rowS   = RowPx(fSmall);
   int rowN   = RowPx(InpFontSize);
   int rowH   = RowPx(InpHeadlineSize);
   int gap    = Px(4);

   g_panelW = Px(InpPanelWidth);
   g_panelH = pad + rowS + rowH + rowS + gap + rowN
              + (InpUseBazSignal ? rowN : 0) + rowS + pad - Px(2);
   PlacePanelBg();   // first, so the labels draw on top of it

   string up = ShortToString(0x25B2);
   string dn = ShortToString(0x25BC);
   int y = pad;

   //--- header: symbol / timeframe, signal
   PanelText("title", _Symbol + " " + TFToStr(_Period) + (InpUseClosedBar ? "" : "  live"),
             pad, y, InpDimColor, fSmall, InpFontName);
   string verdict; color vColor;
   if(signal == 0.0)     { verdict = "flat"; vColor = InpFlatColor;  }
   else if(signal > 0.0) { verdict = "BUY";  vColor = InpLongColor;  }
   else                  { verdict = "SELL"; vColor = InpShortColor; }
   if(InpShowRawNumbers && signal != 0.0)
      verdict += StringFormat(" %.2fx", MathAbs(signal));
   PanelText("signal", verdict, g_panelW - pad, y, vColor, fSmall, InpHeadlineFont, true);
   y += rowS;

   //--- phase headline
   int shownDir = significant ? trendDir : 0;
   string phaseText = PanelPhaseName(phase)
                      + (shownDir > 0 ? " " + up : (shownDir < 0 ? " " + dn : ""));
   PanelText("phase", phaseText, pad, y, PhaseColor(phase, trendDir),
             InpHeadlineSize, InpHeadlineFont);
   y += rowH;

   //--- action hint
   color hintClr = (phase == PHASE_OVEREXT || phase == PHASE_PULLBACK ||
                    phase == PHASE_BREAKDOWN) ? InpWarnColor : InpDimColor;
   PanelText("hint", PhaseHint(phase, tSig, bigEnuf), pad, y, hintClr, fSmall, InpFontName);
   y += rowS + gap;

   //--- meters
   color tColor = significant ? (tstat > 0 ? InpLongColor : InpShortColor) : InpFlatColor;
   MeterRow("t", "Trend", absT / TrendMeterScale(),
            significant ? TrendQualityWord(absT) : "none",
            StringFormat("%+.2f", tstat), tColor, y, pad);
   y += rowN;

   if(InpUseBazSignal)
     {
      color bColor = (baz > 0) ? InpLongColor : (baz < 0 ? InpShortColor : InpFlatColor);
      MeterRow("c", "Conv", absB, ConvictionWord(absB),
               StringFormat("%+.2f", baz), bColor, y, pad);
      y += rowN;
     }
   else
      DeleteMeterRow("c");

   //--- lookback drift, threshold
   string arrow = (rawRet > 0) ? up : (rawRet < 0 ? dn : "-");
   color  driftColor = (rawRet > 0) ? InpLongColor : (rawRet < 0 ? InpShortColor : InpFlatColor);
   PanelText("drift", StringFormat("%d bars%s  %s %.2f%%", lookback,
                                   InpAdaptiveLookback ? " (auto)" : "",
                                   arrow, MathAbs(rawRet) * 100.0),
             pad, y, driftColor, fSmall, InpFontName);
   if(InpShowRawNumbers)
      PanelText("thr", StringFormat("thr %.1f", InpTStatThreshold),
                g_panelW - pad, y, InpDimColor, fSmall, InpFontName, true);
   else
      ObjectDelete(0, g_objPrefix + "thr");

   ChartRedraw();
  }

//+------------------------------------------------------------------+
string TFToStr(const ENUM_TIMEFRAMES tf)
  {
   string s = EnumToString(tf);
   StringReplace(s, "PERIOD_", "");
   return(s);
  }

//+------------------------------------------------------------------+
int ParseIntCSV(const string src, int &out[])
  {
   string tmp[];
   int n = StringSplit(src, ',', tmp);
   ArrayResize(out, 0);
   int count = 0;
   for(int i = 0; i < n; i++)
     {
      string s = tmp[i];
      StringTrimLeft(s); StringTrimRight(s);
      if(StringLen(s) == 0) continue;
      ArrayResize(out, count + 1);
      out[count] = (int)StringToInteger(s);
      count++;
     }
   return(count);
  }

//+------------------------------------------------------------------+
int MaxIntArray(const int &arr[])
  {
   int n = ArraySize(arr);
   if(n == 0) return(1);
   int mx = arr[0];
   for(int i = 1; i < n; i++) if(arr[i] > mx) mx = arr[i];
   return(mx);
  }
//+------------------------------------------------------------------+
