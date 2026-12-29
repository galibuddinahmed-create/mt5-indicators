//+------------------------------------------------------------------+
//|                                          IndexMomentumCore.mqh    |
//|   Shared momentum and move-state engine for IndexMomentumMatrix   |
//|   and IndexMomentumPanel, so both always show identical numbers.  |
//|   FxMomentumMatrix_M30 / _H1 use it too, with their own defaults: |
//|   a change here changes all of them.                              |
//|                                                                   |
//|   Momentum (VALUE): a port of CurrencyStrengthCore.mqh per symbol |
//|   (PairReturnSeries, StrengthOnTF), always ATR-normalized, no     |
//|   z-score. Move state (MOVE): a port of CurrencyStrengthMatrix's  |
//|   PairMoveState plus IMM-only rules and thresholds (the gate, the |
//|   DI check, EARLY <= 3 / EXT > 6 ATR), tested on Fusion's real    |
//|   data (docs/IndexMomentumMatrix.md).                             |
//|                                                                   |
//|   The including file must define ENUM_IMM_TF_MODE (IMM_TF_FIXED,  |
//|   IMM_TF_CHART) and declare these inputs before including:        |
//|   InpTFMode, InpROCPeriod, InpTimeframe, InpUseMTF, InpConfirmTF, |
//|   InpPrimaryWeight, InpATRPeriod, InpSmoothPeriod, InpMinValue,   |
//|   InpADXPeriod, InpADXTrend, InpADXSlope, InpExtEMA,              |
//|   InpStretchEarly, InpStretchMax.                                 |
//|   Don't include it together with CurrencyStrengthCore.mqh: both   |
//|   use g_tfPrim / g_tfConf / g_useMTF / g_chartTF.                 |
//+------------------------------------------------------------------+
#define IMC_EMA_WARMUP   4        // EMA warm-up length, in multiples of the smoothing period (CSM's CS_EMA_WARMUP)
#define IMC_STRETCH_PULL (-0.3)   // PULL below this stretch, as in CSM

//--- move states
#define MV_WAIT   0
#define MV_RANGE  1
#define MV_EXT    2
#define MV_PULL   3
#define MV_EARLY  4
#define MV_RUN    5
#define MV_FLAT   6               // |VALUE| below InpMinValue: no direction, no state

//--- momentum and move state of one symbol
struct IMC_State
  {
   int      hAtrP;         // ATR on the primary / confirmation timeframe
   int      hAtrC;
   int      hAdx;          // ADX and EMA on the primary timeframe (move state)
   int      hEma;
   bool     primOk;        // momentum computed on the primary / confirmation timeframe
   bool     confOk;
   double   vPrim;
   double   vConf;
   double   value;         // blended momentum (valid when primOk)
   double   rawPrim;       // debug: unsmoothed primary value on the forming bar
   double   c0, cN, atr0;  // debug: its close, the close g_roc bars back, its ATR
   int      move;          // MV_*
   double   adx;
   bool     adxRising;
   double   pdi;           // ADX's +DI / -DI
   double   ndi;
   bool     diPull;        // PULL because the DI lines point against the move
   double   ema;
   double   stretch;       // distance from the EMA in ATRs, in the value's direction
  };

//--- effective settings (set by IMC_Setup)
ENUM_TIMEFRAMES g_tfPrim  = PERIOD_M15;
ENUM_TIMEFRAMES g_tfConf  = PERIOD_H1;
bool            g_useMTF  = true;
bool            g_chartTF = false;
int             g_roc      = 14;
int             g_atrN     = 14;
int             g_smooth   = 3;
int             g_adxSlope = 3;
double          g_w        = 0.65;

//+------------------------------------------------------------------+
//| Timeframes, as CurrencyStrengthCore's CS_Init: the inputs (Fixed) |
//| or the chart's own timeframe with no blend (Chart).               |
//+------------------------------------------------------------------+
void IMC_Setup()
  {
   g_chartTF  = (InpTFMode == IMM_TF_CHART);
   g_tfPrim   = g_chartTF ? (ENUM_TIMEFRAMES)_Period : IMC_TfOrChart(InpTimeframe);
   g_tfConf   = IMC_TfOrChart(InpConfirmTF);
   g_useMTF   = g_chartTF ? false : InpUseMTF;
   g_roc      = (InpROCPeriod < 2) ? 2 : InpROCPeriod;
   g_atrN     = (InpATRPeriod < 1) ? 1 : InpATRPeriod;
   g_smooth   = (InpSmoothPeriod < 1) ? 1 : InpSmoothPeriod;
   g_adxSlope = (InpADXSlope < 1) ? 1 : InpADXSlope;
   g_w        = (InpPrimaryWeight < 0.0) ? 0.0 : (InpPrimaryWeight > 1.0) ? 1.0 : InpPrimaryWeight;
  }
//+------------------------------------------------------------------+
ENUM_TIMEFRAMES IMC_TfOrChart(const ENUM_TIMEFRAMES tf)
  {
   return((tf == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : tf);
  }
//+------------------------------------------------------------------+
string IMC_TFName(const ENUM_TIMEFRAMES tf)
  {
   return(StringSubstr(EnumToString(tf), 7));
  }
//+------------------------------------------------------------------+
//| "M15+H1" / "M5" - short label of the timeframes in use.           |
//+------------------------------------------------------------------+
string IMC_TFLabel()
  {
   string s = IMC_TFName(g_tfPrim);
   if(g_useMTF)
      s += "+" + IMC_TFName(g_tfConf);
   return(s);
  }
//+------------------------------------------------------------------+
void IMC_Reset(IMC_State &s)
  {
   s.hAtrP = INVALID_HANDLE; s.hAtrC = INVALID_HANDLE;
   s.hAdx  = INVALID_HANDLE; s.hEma  = INVALID_HANDLE;
   s.primOk = false; s.confOk = false;
   s.vPrim = 0.0; s.vConf = 0.0; s.value = 0.0;
   s.rawPrim = 0.0; s.c0 = 0.0; s.cN = 0.0; s.atr0 = 0.0;
   s.move = MV_WAIT; s.adx = 0.0; s.adxRising = false; s.ema = 0.0; s.stretch = 0.0;
   s.pdi = 0.0; s.ndi = 0.0; s.diPull = false;
  }
//+------------------------------------------------------------------+
//| ATR on both timeframes, ADX and EMA on the primary one, as CSM.   |
//| Touching the series starts the history download. False if a      |
//| handle could not be created.                                      |
//+------------------------------------------------------------------+
bool IMC_CreateHandles(IMC_State &s, const string sym, const bool needMoveState = true)
  {
   double tmp[];
   CopyClose(sym, g_tfPrim, 0, g_roc + 2, tmp);
   if(g_useMTF)
      CopyClose(sym, g_tfConf, 0, g_roc + 2, tmp);

   s.hAtrP = iATR(sym, g_tfPrim, g_atrN);
   if(g_useMTF)
      s.hAtrC = iATR(sym, g_tfConf, g_atrN);
   if(needMoveState)
     {
      s.hAdx = iADX(sym, g_tfPrim, InpADXPeriod);
      s.hEma = iMA(sym, g_tfPrim, InpExtEMA, 0, MODE_EMA, PRICE_CLOSE);
     }
   if(s.hAtrP == INVALID_HANDLE || (g_useMTF && s.hAtrC == INVALID_HANDLE) ||
      (needMoveState && (s.hAdx == INVALID_HANDLE || s.hEma == INVALID_HANDLE)))
     {
      IMC_Release(s);
      return(false);
     }
   return(true);
  }
//+------------------------------------------------------------------+
void IMC_Release(IMC_State &s)
  {
   if(s.hAtrP != INVALID_HANDLE) IndicatorRelease(s.hAtrP);
   if(s.hAtrC != INVALID_HANDLE) IndicatorRelease(s.hAtrC);
   if(s.hAdx  != INVALID_HANDLE) IndicatorRelease(s.hAdx);
   if(s.hEma  != INVALID_HANDLE) IndicatorRelease(s.hEma);
   s.hAtrP = INVALID_HANDLE; s.hAtrC = INVALID_HANDLE;
   s.hAdx  = INVALID_HANDLE; s.hEma  = INVALID_HANDLE;
  }

//+------------------------------------------------------------------+
//| Momentum. Ported from Include/CurrencyStrengthCore.mqh: per       |
//| symbol instead of per currency, always ATR-normalized, no         |
//| z-score. Like CSM it includes the forming bar (shift 0); the EMA  |
//| runs across bars, so a reload gives the same values.              |
//+------------------------------------------------------------------+
bool IMC_SeriesReady(const string sym, const ENUM_TIMEFRAMES tf, const int bars)
  {
   if(!(bool)SymbolInfoInteger(sym, SYMBOL_SELECT))
      return(false);
   long have = SeriesInfoInteger(sym, tf, SERIES_BARS_COUNT);
   return(have >= MathMax(bars, g_roc + 1));
  }
//+------------------------------------------------------------------+
int IMC_SmoothBars()
  {
   return((g_smooth > 1) ? g_smooth * IMC_EMA_WARMUP : 1);
  }
//+------------------------------------------------------------------+
//| CSM's PairReturnSeries: log return over g_roc bars /              |
//| ((ATR / price) * sqrt(g_roc)), the move in "expected moves", at   |
//| bar shifts 0..m-1. All or nothing. c0, cN, atr0 are shift 0's     |
//| inputs, for the debug log.                                        |
//+------------------------------------------------------------------+
bool IMC_ReturnSeries(const string sym, const ENUM_TIMEFRAMES tf, const int atrHandle,
                      const int m, double &ret[], double &c0, double &cN, double &atr0)
  {
   int need = g_roc + m;
   if(!IMC_SeriesReady(sym, tf, need))
      return(false);

   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, need, c) < need)
      return(false);

   double a[];
   ArraySetAsSeries(a, true);
   if(atrHandle == INVALID_HANDLE)
      return(false);
   if(BarsCalculated(atrHandle) < g_atrN + m)
      return(false);
   if(CopyBuffer(atrHandle, 0, 0, m, a) < m)
      return(false);

   ArrayResize(ret, m);
   double sqrtN = MathSqrt((double)g_roc);
   for(int k = 0; k < m; k++)
     {
      double x0 = c[k], xN = c[k + g_roc];
      if(x0 <= 0.0 || xN <= 0.0)
         return(false);
      if(a[k] <= 0.0 || a[k] == EMPTY_VALUE)
         return(false);
      ret[k] = MathLog(x0 / xN) / ((a[k] / x0) * sqrtN);
     }
   c0   = c[0];
   cN   = c[g_roc];
   atr0 = a[0];
   return(true);
  }
//+------------------------------------------------------------------+
//| CSM's StrengthOnTF smoothing: EMA from the oldest bar to the      |
//| current one.                                                      |
//+------------------------------------------------------------------+
double IMC_SmoothSeries(const double &ret[], const int m)
  {
   double alpha = (g_smooth > 1) ? 2.0 / (g_smooth + 1.0) : 1.0;
   double out = 0.0;
   for(int k = m - 1; k >= 0; k--)               // oldest bar -> current bar
      out = (k == m - 1) ? ret[k] : out + alpha * (ret[k] - out);
   return(out);
  }
//+------------------------------------------------------------------+
//| Value = w * primary + (1 - w) * confirmation, or the primary      |
//| alone when there is no confirmation value (CSM's blend).          |
//+------------------------------------------------------------------+
void IMC_CalcMomentum(IMC_State &s, const string sym)
  {
   int m = IMC_SmoothBars();
   double ret[];
   double c0 = 0.0, cN = 0.0, a0 = 0.0;
   bool okP = IMC_ReturnSeries(sym, g_tfPrim, s.hAtrP, m, ret, c0, cN, a0);
   if(okP)
     {
      s.primOk  = true;
      s.vPrim   = IMC_SmoothSeries(ret, m);
      s.rawPrim = ret[0];
      s.c0      = c0;
      s.cN      = cN;
      s.atr0    = a0;
     }

   bool okC = false;
   if(g_useMTF)
     {
      double rc[];
      double d0 = 0.0, dN = 0.0, b0 = 0.0;
      okC = IMC_ReturnSeries(sym, g_tfConf, s.hAtrC, m, rc, d0, dN, b0);
      if(okC)
        {
         s.confOk = true;
         s.vConf  = IMC_SmoothSeries(rc, m);
        }
     }
   else
      s.confOk = false;

   if(s.primOk && (okP || okC))
      s.value = (g_useMTF && s.confOk) ? g_w * s.vPrim + (1.0 - g_w) * s.vConf : s.vPrim;
  }
//+------------------------------------------------------------------+
//| CSM's PairMoveState on the primary timeframe, oriented to the     |
//| value's direction, with IMM-only rules:                           |
//| - MV_FLAT below |VALUE| InpMinValue. CSM only classifies pairs    |
//|   with a strength gap >= 1.0; without this every flat row would   |
//|   get a direction from noise.                                     |
//| - EARLY / RUN need +DI / -DI to point the same way as the value;  |
//|   otherwise the last bars push against the move: PULL.            |
//| MV_WAIT while the data loads.                                     |
//+------------------------------------------------------------------+
void IMC_CalcMove(IMC_State &s, const string sym)
  {
   if(!s.primOk)
     {
      s.move   = MV_WAIT;
      s.diPull = false;
      return;
     }
   ENUM_TIMEFRAMES tf = g_tfPrim;
   if(!IMC_SeriesReady(sym, tf, 0))
      return;

   if(s.hAdx == INVALID_HANDLE || BarsCalculated(s.hAdx) < g_adxSlope + 1)
      return;
   double adx[], pdi[], ndi[];
   ArraySetAsSeries(adx, true);
   if(CopyBuffer(s.hAdx, MAIN_LINE, 0, g_adxSlope + 1, adx) < g_adxSlope + 1)
      return;
   if(adx[0] == EMPTY_VALUE || adx[g_adxSlope] == EMPTY_VALUE)
      return;
   if(CopyBuffer(s.hAdx, PLUSDI_LINE, 0, 1, pdi) < 1 || CopyBuffer(s.hAdx, MINUSDI_LINE, 0, 1, ndi) < 1)
      return;
   if(pdi[0] == EMPTY_VALUE || ndi[0] == EMPTY_VALUE)
      return;

   if(s.hEma == INVALID_HANDLE || BarsCalculated(s.hEma) < 1)
      return;
   double ema[];
   ArraySetAsSeries(ema, true);
   if(CopyBuffer(s.hEma, 0, 0, 1, ema) < 1 || ema[0] == EMPTY_VALUE || ema[0] <= 0.0)
      return;

   if(s.hAtrP == INVALID_HANDLE || BarsCalculated(s.hAtrP) < 1)
      return;
   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(s.hAtrP, 0, 0, 1, atr) < 1 || atr[0] == EMPTY_VALUE || atr[0] <= 0.0)
      return;

   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, 1, c) < 1 || c[0] <= 0.0)
      return;

   int dir     = (s.value >= 0.0) ? 1 : -1;
   s.diPull    = false;
   s.adx       = adx[0];
   s.adxRising = (adx[0] > adx[g_adxSlope]);
   s.pdi       = pdi[0];
   s.ndi       = ndi[0];
   s.ema       = ema[0];
   double st   = (c[0] - ema[0]) / atr[0];       // signed stretch in ATR
   s.stretch   = (dir >= 0) ? st : -st;          // oriented to the move
   bool diWith = (dir > 0) ? (s.pdi > s.ndi) : (s.ndi > s.pdi);

   if(MathAbs(s.value) < InpMinValue)
      s.move = MV_FLAT;
   else if(s.adx < InpADXTrend)
      s.move = MV_RANGE;
   else if(s.stretch > InpStretchMax)
      s.move = MV_EXT;
   else if(s.stretch < IMC_STRETCH_PULL)
      s.move = MV_PULL;
   else if(!diWith)
     {
      s.move   = MV_PULL;                        // trend labels need the DI lines on its side
      s.diPull = true;
     }
   else if(s.adxRising && s.stretch <= InpStretchEarly)
      s.move = MV_EARLY;
   else
      s.move = MV_RUN;
  }
//+------------------------------------------------------------------+
string IMC_MoveName(const int mv)
  {
   switch(mv)
     {
      case MV_EARLY: return("EARLY");
      case MV_RUN:   return("RUN");
      case MV_PULL:  return("PULL");
      case MV_EXT:   return("EXT");
      case MV_RANGE: return("RANGE");
      case MV_FLAT:  return("\x2014");
     }
   return("WAIT");
  }
//+------------------------------------------------------------------+
string IMC_StateLegend()
  {
   return(StringFormat("EARLY trend starting, room to run | RUN mid-trend | "
                       "PULL pulled back against trend (price back across EMA%d, or -DI / +DI against the move) | "
                       "EXT > %.1f ATR stretched, revert risk | RANGE ADX < %.0f, no trend | "
                       "\x2014 |VALUE| below %.1f, no clear move", InpExtEMA, InpStretchMax, InpADXTrend, InpMinValue));
  }
//+------------------------------------------------------------------+
//| Tooltip for a move state: what it means and the numbers behind it.|
//+------------------------------------------------------------------+
string IMC_MoveTip(const IMC_State &s, const string name)
  {
   int mv = s.move;
   bool up = (s.value >= 0.0);
   if(mv == MV_FLAT)
      return(StringFormat("%s: |VALUE| %.2f is below %.1f, no clear move, so no direction or state "
                          "(CurrencyStrengthMatrix only labels pairs with a strength gap of at least 1.0). ADX %.0f.",
                          name, MathAbs(s.value), InpMinValue, s.adx));
   string why;
   if(mv == MV_EARLY)      why = StringFormat("ADX rising, stretch <= %.1f ATR: move starting", InpStretchEarly);
   else if(mv == MV_RUN)   why = "trending, mid-move";
   else if(mv == MV_PULL && s.diPull)
      why = StringFormat("trending, but %s is above %s: the last bars push against the move", up ? "-DI" : "+DI", up ? "+DI" : "-DI");
   else if(mv == MV_PULL)  why = StringFormat("trending, price pulled back across EMA%d", InpExtEMA);
   else if(mv == MV_EXT)   why = StringFormat("stretched > %.1f ATR from EMA%d: revert risk", InpStretchMax, InpExtEMA);
   else if(mv == MV_RANGE) why = StringFormat("ADX < %.0f: no trend", InpADXTrend);
   else                    return(name + ": ADX / EMA data still loading");
   return(StringFormat("%s %s %s: %s (ADX %.0f%s, +DI %.0f, -DI %.0f, stretch %+.1f ATR)", name,
                       up ? "up" : "down", IMC_MoveName(mv), why, s.adx,
                       s.adxRising ? " rising" : "", s.pdi, s.ndi, s.stretch));
  }
//+------------------------------------------------------------------+
