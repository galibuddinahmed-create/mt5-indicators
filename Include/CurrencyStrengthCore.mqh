//+------------------------------------------------------------------+
//|                                       CurrencyStrengthCore.mqh    |
//|   Shared strength engine for CurrencyStrengthMatrix and           |
//|   PairStrengthSpread, so both always show identical numbers.      |
//|                                                                   |
//|   The including file must declare these inputs before including:  |
//|   InpROCPeriod, InpTimeframe, InpUseMTF, InpConfirmTF,            |
//|   InpPrimaryWeight, InpVolNormalize, InpATRPeriod,                |
//|   InpZScoreScale, InpScaleCap, InpMinRawSd, InpSmoothPeriod,      |
//|   InpSuffix.                                                      |
//|                                                                   |
//|   Strength is a pure function of bar data: the EMA smoothing runs |
//|   across bars (not across timer ticks), and nothing is published  |
//|   until every pair has loaded. Reloading the indicator - which    |
//|   MT5 does on every chart timeframe change - gives the same       |
//|   values instead of a slightly different re-seeded EMA.           |
//|                                                                   |
//|   Timeframes are resolved once in CS_Init into g_tfPrim/g_tfConf/ |
//|   g_useMTF: either the inputs (fixed mode) or the chart's own     |
//|   timeframe with no blending (chart mode).                        |
//+------------------------------------------------------------------+
#define CCY_COUNT        8
#define PAIR_COUNT       28
#define CS_LOAD_TIMEOUT  60   // s; after this, publish from the pairs that did load
#define CS_EMA_WARMUP    4    // EMA warm-up length, in multiples of InpSmoothPeriod

string  g_ccy[CCY_COUNT] = {"USD","EUR","GBP","JPY","AUD","NZD","CAD","CHF"};

string  g_pairs[PAIR_COUNT] = {
   "EURUSD","GBPUSD","AUDUSD","NZDUSD","USDJPY","USDCAD","USDCHF",
   "EURGBP","EURJPY","EURCHF","EURAUD","EURNZD","EURCAD",
   "GBPJPY","GBPCHF","GBPAUD","GBPNZD","GBPCAD",
   "AUDJPY","AUDNZD","AUDCAD","AUDCHF",
   "NZDJPY","NZDCAD","NZDCHF",
   "CADJPY","CADCHF",
   "CHFJPY"
};

//--- cached per-pair state
string   g_sym[PAIR_COUNT];
bool     g_resolved[PAIR_COUNT];
int      g_bi[PAIR_COUNT];
int      g_qi[PAIR_COUNT];
int      g_atrPrim[PAIR_COUNT];
int      g_atrConf[PAIR_COUNT];

//--- effective timeframes (set by CS_Init)
ENUM_TIMEFRAMES g_tfPrim  = PERIOD_H1;
ENUM_TIMEFRAMES g_tfConf  = PERIOD_H4;
bool            g_useMTF  = true;
bool            g_chartTF = false;   // true = following the chart's timeframe

//--- strength output
double   g_strength[CCY_COUNT];
bool     g_valid[CCY_COUNT];
int      g_readyPairs    = 0;
int      g_resolvedPairs = 0;
bool     g_csLoading     = true;
bool     g_csEverLoaded  = false;
datetime g_csInitTime    = 0;

//+------------------------------------------------------------------+
bool ResolveSymbol(const string base, string &resolved)
  {
   resolved = base + InpSuffix;
   if(SymbolSelect(resolved, true) && SymbolInfoInteger(resolved, SYMBOL_SELECT))
      return(true);
   if(SymbolSelect(base, true) && SymbolInfoInteger(base, SYMBOL_SELECT))
     { resolved = base; return(true); }
   return(false);
  }
//+------------------------------------------------------------------+
int CcyIndex(const string c)
  {
   for(int i = 0; i < CCY_COUNT; i++)
      if(g_ccy[i] == c) return(i);
   return(-1);
  }
//+------------------------------------------------------------------+
//| Resolve the 28 pairs and create the ATR handles.                  |
//| needPrimATR: primary-TF ATR is also wanted by the caller (e.g.    |
//| the scanner) even when returns are not ATR-normalized.            |
//| chartTF: measure on the chart's timeframe only (no MTF blend);    |
//| MT5 reloads the indicator on a TF change, so it follows the chart.|
//+------------------------------------------------------------------+
void CS_Init(const bool needPrimATR, const bool chartTF = false)
  {
   g_chartTF = chartTF;
   g_tfPrim  = chartTF ? (ENUM_TIMEFRAMES)_Period : InpTimeframe;
   g_useMTF  = chartTF ? false : InpUseMTF;
   g_tfConf  = InpConfirmTF;

   ArrayInitialize(g_strength, 0.0);
   ArrayInitialize(g_valid, false);
   g_csLoading     = true;
   g_csEverLoaded  = false;
   g_csInitTime    = TimeLocal();
   g_resolvedPairs = 0;

   for(int p = 0; p < PAIR_COUNT; p++)
     {
      g_atrPrim[p] = INVALID_HANDLE;
      g_atrConf[p] = INVALID_HANDLE;
      g_bi[p] = CcyIndex(StringSubstr(g_pairs[p], 0, 3));
      g_qi[p] = CcyIndex(StringSubstr(g_pairs[p], 3, 3));

      string sym;
      g_resolved[p] = ResolveSymbol(g_pairs[p], sym);
      g_sym[p] = sym;
      if(!g_resolved[p] || g_bi[p] < 0 || g_qi[p] < 0)
        { g_resolved[p] = false; continue; }

      g_resolvedPairs++;

      // touch the series so the terminal starts loading history
      double tmp[];
      CopyClose(sym, g_tfPrim, 0, InpROCPeriod + 2, tmp);
      if(g_useMTF) CopyClose(sym, g_tfConf, 0, InpROCPeriod + 2, tmp);

      if(InpVolNormalize || needPrimATR)
         g_atrPrim[p] = iATR(sym, g_tfPrim, InpATRPeriod);
      if(InpVolNormalize && g_useMTF)
         g_atrConf[p] = iATR(sym, g_tfConf, InpATRPeriod);
     }
  }
//+------------------------------------------------------------------+
//| "H1+H4" / "M15" - short label of the timeframes in use.           |
//+------------------------------------------------------------------+
string CS_TFLabel()
  {
   string s = StringSubstr(EnumToString(g_tfPrim), 7);
   if(g_useMTF) s += "+" + StringSubstr(EnumToString(g_tfConf), 7);
   return(s);
  }
//+------------------------------------------------------------------+
void CS_Release()
  {
   for(int p = 0; p < PAIR_COUNT; p++)
     {
      if(g_atrPrim[p] != INVALID_HANDLE) IndicatorRelease(g_atrPrim[p]);
      if(g_atrConf[p] != INVALID_HANDLE) IndicatorRelease(g_atrConf[p]);
      g_atrPrim[p] = INVALID_HANDLE;
      g_atrConf[p] = INVALID_HANDLE;
     }
  }
//+------------------------------------------------------------------+
bool SeriesReady(const string sym, const ENUM_TIMEFRAMES tf, const int bars = 0)
  {
   if(!(bool)SymbolInfoInteger(sym, SYMBOL_SELECT)) return(false);
   long have = SeriesInfoInteger(sym, tf, SERIES_BARS_COUNT);
   return(have >= MathMax(bars, InpROCPeriod + 1));
  }
//+------------------------------------------------------------------+
int CS_SmoothBars()
  {
   return((InpSmoothPeriod > 1) ? InpSmoothPeriod * CS_EMA_WARMUP : 1);
  }
//+------------------------------------------------------------------+
//| Normalized log-return of one pair at bar shifts 0..m-1.           |
//| All-or-nothing: false if any shift lacks data.                    |
//+------------------------------------------------------------------+
bool PairReturnSeries(const string sym, const ENUM_TIMEFRAMES tf,
                      const int atrHandle, const int m, double &ret[])
  {
   int need = InpROCPeriod + m;
   if(!SeriesReady(sym, tf, need)) return(false);

   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, need, c) < need) return(false);

   double a[];
   ArraySetAsSeries(a, true);
   if(InpVolNormalize)
     {
      if(atrHandle == INVALID_HANDLE) return(false);
      if(BarsCalculated(atrHandle) < InpATRPeriod + m) return(false);
      if(CopyBuffer(atrHandle, 0, 0, m, a) < m) return(false);
     }

   ArrayResize(ret, m);
   double sqrtN = MathSqrt((double)InpROCPeriod);
   for(int k = 0; k < m; k++)
     {
      double c0 = c[k], cN = c[k + InpROCPeriod];
      if(c0 <= 0.0 || cN <= 0.0) return(false);
      double logret = MathLog(c0 / cN);
      if(InpVolNormalize)
        {
         if(a[k] <= 0.0 || a[k] == EMPTY_VALUE) return(false);
         ret[k] = logret / ((a[k] / c0) * sqrtN);   // return in "expected moves"
        }
      else
         ret[k] = logret * 100.0;
     }
   return(true);
  }
//+------------------------------------------------------------------+
void ZScoreSubset(double &v[], const bool &has[], const double cap)
  {
   int n = 0; double mean = 0.0;
   for(int i = 0; i < CCY_COUNT; i++) if(has[i]) { mean += v[i]; n++; }
   if(n == 0) return;
   mean /= n;

   double var = 0.0;
   for(int i = 0; i < CCY_COUNT; i++) if(has[i]) var += (v[i]-mean)*(v[i]-mean);
   var /= n;
   double sd = MathSqrt(var);
   double denom = (InpMinRawSd > 0.0) ? MathMax(sd, InpMinRawSd) : sd;
   if(denom <= 0.0) { for(int i = 0; i < CCY_COUNT; i++) if(has[i]) v[i] = 0.0; return; }

   for(int i = 0; i < CCY_COUNT; i++)
      if(has[i])
        {
         double z = (v[i]-mean)/denom;
         if(z >  cap) z =  cap;
         if(z < -cap) z = -cap;
         v[i] = z;
        }
  }
//+------------------------------------------------------------------+
//| Per-currency strength on one timeframe: averaged pair returns,    |
//| z-scored per bar, then EMA-smoothed across the last bars.         |
//| Returns the number of pairs that contributed.                     |
//+------------------------------------------------------------------+
int StrengthOnTF(const ENUM_TIMEFRAMES tf, const bool useConfHandle,
                 double &out[], bool &has[])
  {
   int m = CS_SmoothBars();
   double sum[][CCY_COUNT];
   ArrayResize(sum, m);
   ArrayInitialize(sum, 0.0);
   int cnt[CCY_COUNT];
   ArrayInitialize(cnt, 0);
   int contributed = 0;

   double r[];
   for(int p = 0; p < PAIR_COUNT; p++)
     {
      if(!g_resolved[p]) continue;
      int handle = useConfHandle ? g_atrConf[p] : g_atrPrim[p];
      if(!PairReturnSeries(g_sym[p], tf, handle, m, r)) continue;

      for(int k = 0; k < m; k++)
        {
         sum[k][g_bi[p]] += r[k];
         sum[k][g_qi[p]] -= r[k];
        }
      cnt[g_bi[p]]++;
      cnt[g_qi[p]]++;
      contributed++;
     }

   for(int i = 0; i < CCY_COUNT; i++)
     { has[i] = (cnt[i] > 0); out[i] = 0.0; }

   double alpha = (InpSmoothPeriod > 1) ? 2.0/(InpSmoothPeriod+1.0) : 1.0;
   double row[CCY_COUNT];
   for(int k = m-1; k >= 0; k--)               // oldest bar -> current bar
     {
      for(int i = 0; i < CCY_COUNT; i++)
         row[i] = has[i] ? sum[k][i] / cnt[i] : 0.0;
      if(InpZScoreScale) ZScoreSubset(row, has, InpScaleCap);
      for(int i = 0; i < CCY_COUNT; i++)
         out[i] = (k == m-1) ? row[i] : out[i] + alpha*(row[i] - out[i]);
     }
   return(contributed);
  }
//+------------------------------------------------------------------+
//| Recompute g_strength / g_valid. Values stay hidden (g_csLoading)  |
//| until every resolved pair has data on every timeframe, or until   |
//| CS_LOAD_TIMEOUT passes, so a half-loaded first pass never shows.  |
//+------------------------------------------------------------------+
void CalculateStrength()
  {
   double prim[CCY_COUNT]; bool primHas[CCY_COUNT];
   int primN = StrengthOnTF(g_tfPrim, false, prim, primHas);

   double conf[CCY_COUNT]; bool confHas[CCY_COUNT]; int confN = 0;
   ArrayInitialize(confHas, false);
   if(g_useMTF) confN = StrengthOnTF(g_tfConf, true, conf, confHas);

   g_readyPairs = g_useMTF ? MathMin(primN, confN) : primN;

   bool complete = (g_readyPairs >= g_resolvedPairs);
   bool timedOut = (TimeLocal() - g_csInitTime >= CS_LOAD_TIMEOUT);
   if(!g_csEverLoaded)
     {
      if(primN < 3 || (!complete && !timedOut))
        {
         g_csLoading = true;
         ArrayInitialize(g_valid, false);
         return;
        }
      g_csEverLoaded = true;
     }
   else if(primN < 3)
     {
      // transient BarsCalculated(-1) hiccup on a tick: keep last valid readings
      g_csLoading = false;
      return;
     }
   g_csLoading = false;

   double w = InpPrimaryWeight;
   if(w < 0.0) w = 0.0; if(w > 1.0) w = 1.0;
   bool blend = (g_useMTF && confN >= 3);

   for(int i = 0; i < CCY_COUNT; i++)
     {
      if(!primHas[i])
        {
         if(!g_valid[i]) g_strength[i] = 0.0;
         continue;
        }
      g_valid[i] = true;
      g_strength[i] = (blend && confHas[i]) ? w*prim[i] + (1.0-w)*conf[i] : prim[i];
     }
  }
//+------------------------------------------------------------------+
void RankOrder(int &order[], int &validCount)
  {
   ArrayResize(order, CCY_COUNT);
   validCount = 0;
   int idx = 0;
   for(int i = 0; i < CCY_COUNT; i++) if(g_valid[i])  { order[idx++] = i; validCount++; }
   for(int i = 0; i < CCY_COUNT; i++) if(!g_valid[i]) order[idx++] = i;

   for(int i = 1; i < validCount; i++)
     {
      int key = order[i]; int j = i-1;
      while(j >= 0 && g_strength[order[j]] < g_strength[key])
        { order[j+1] = order[j]; j--; }
      order[j+1] = key;
     }
  }
//+------------------------------------------------------------------+
//| Find the tradable pair for "long strong vs weak".                 |
//| dir=+1 means BUY g_pairs[idx]; dir=-1 means SELL g_pairs[idx].    |
//+------------------------------------------------------------------+
bool FindTradablePair(const string strong, const string weak, int &pIdx, int &dir)
  {
   string a = strong + weak;
   string b = weak + strong;
   for(int p = 0; p < PAIR_COUNT; p++)
      if(g_resolved[p] && g_pairs[p] == a) { pIdx = p; dir = +1; return(true); }
   for(int p = 0; p < PAIR_COUNT; p++)
      if(g_resolved[p] && g_pairs[p] == b) { pIdx = p; dir = -1; return(true); }
   return(false);
  }
//+------------------------------------------------------------------+
