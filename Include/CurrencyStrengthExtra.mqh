//+------------------------------------------------------------------+
//|                                      CurrencyStrengthExtra.mqh    |
//|   SGD, XAU (gold), since CSM 3.20 XAG (silver) and since 3.30     |
//|   MXN again (CSM 3.10 also had ZAR), for                          |
//|   CurrencyStrengthMatrix, PairStrengthSpread and (since its 1.40) |
//|   SmaEngulfScanner, kept outside the 8 currencies of              |
//|   CurrencyStrengthCore.mqh: the 8's values, and the lists         |
//|   SmaEngulfScanner and BandReversalScanner build from that core,  |
//|   don't change. Each extra is measured against the 8 alone, so    |
//|   adding one changes no other currency's value. Include it after  |
//|   CurrencyStrengthCore.mqh, call CSX_Init after CS_Init and       |
//|   CSX_Calculate after CalculateStrength.                          |
//|                                                                   |
//|   Each extra currency is measured against the same 8 currencies   |
//|   the core's are, one normalized InpROCPeriod-bar return each:    |
//|    - a real pair when the broker has one (EURSGD, XAUUSD...): the |
//|      core's PairReturnSeries, sign flipped when the extra is the  |
//|      quote currency;                                              |
//|    - else a filled pair from two real legs through a hub          |
//|      currency (USD first, then EUR, then the rest):               |
//|      ln(XAU/GBP) = ln XAUUSD - ln GBPUSD. The other leg's closes  |
//|      are lined up to the extra's leg's bar times (gold's daily    |
//|      break). A filled pair has no highs and lows, so its ATR% is  |
//|      its mean absolute close-to-close move times its two legs'    |
//|      average ratio of ATR% to that same measure.                  |
//|   Per bar: the mean of the (up to) 8 returns x 8/7, z-scored as   |
//|   if it were a 9th member (mean and SD of that bar's 8 core rows  |
//|   plus its own row; the 8's own z-scores don't change), capped,   |
//|   then EMA-smoothed across bars and blended over the two          |
//|   timeframes as the core does. The 8/7: a core currency is left   |
//|   out of its own basket, so its average is 8/7 x its move against |
//|   the 8's mean; a currency outside the basket gets 1 x.           |
//|   As a 9th member its z is bounded like the 8's (sqrt 8 vs        |
//|   sqrt 7). Against the 8's spread alone gold read beyond +/-2     |
//|   22% of the time on Fusion's 2025-26 H1 bars, the 8 2%; as a     |
//|   member 6% (research/csx_test/csx_check.js).                     |
//|                                                                   |
//|   CSX_MajorStats is a copy of StrengthOnTF's averaging (the core  |
//|   doesn't expose its per-bar rows). If StrengthOnTF changes,      |
//|   change it too.                                                  |
//+------------------------------------------------------------------+
#define CSX_COUNT       4    // extra currencies (SGD, XAU; XAG since CSM 3.20; MXN again since 3.30; 3.10 also had ZAR)
#define CSX_PAIRS       13   // real pairs with an extra currency
#define CSX_LINKS       32   // CSX_COUNT x CCY_COUNT comparisons
#define CCY_ALL         12   // CCY_COUNT + CSX_COUNT
#define CSX_PAIR_TOTAL  41   // PAIR_COUNT + CSX_PAIRS (unified pair index)
#define CSX_MIN_LINKS   4    // comparisons with data needed to show a value

string  g_ccyX[CSX_COUNT]   = {"SGD","XAU","XAG","MXN"};
// new pairs go at the end, so the unified index of the earlier ones stays put
string  g_pairsX[CSX_PAIRS] = {
   "AUDSGD","CHFSGD","EURSGD","GBPSGD","NZDSGD","SGDJPY","USDSGD",
   "XAUUSD","XAUEUR","XAUAUD",
   "XAGUSD",
   "USDMXN","EURMXN"
};

//--- cached per-pair state of the extra pairs
string  g_symX[CSX_PAIRS];
bool    g_resolvedX[CSX_PAIRS];
int     g_atrPrimX[CSX_PAIRS];
int     g_atrConfX[CSX_PAIRS];

//--- one comparison of extra currency s with core currency j
struct CsxLink
  {
   int kind;   // 0 = none, 1 = real pair, 2 = filled
   int hub;    // filled: the core currency it goes through
   int pa;     // real: the pair; filled: the leg with s and the hub (unified index)
   int sa;     // real: ln(s/j) = sa x ln(pa); filled: ln(s/hub) = sa x ln(pa)
   int pb;     // filled: the leg with j and the hub
   int sb;     // filled: ln(j/hub) = sb x ln(pb)
  };
CsxLink g_xLink[CSX_LINKS];      // [s * CCY_COUNT + j]

//--- unified view: 0..7 the core's currencies, 8.. the extras (SGD, XAU, XAG, MXN)
string  g_ccyAll[CCY_ALL];
double  g_strAll[CCY_ALL];
bool    g_validAll[CCY_ALL];
bool    g_xOn            = false;
bool    g_xFound[CSX_COUNT];     // the broker has a pair with it
int     g_xLinksOk[CSX_COUNT];   // comparisons with data at the last calc
int     g_xLinksBuilt[CSX_COUNT];
int     g_xReadyPairs    = 0;
int     g_xResolvedPairs = 0;

//+------------------------------------------------------------------+
//| Unified pair index: 0..27 the core's g_pairs, 28..40 g_pairsX.    |
//+------------------------------------------------------------------+
string CSX_PairName(const int u)
  {
   return((u < PAIR_COUNT) ? g_pairs[u] : g_pairsX[u - PAIR_COUNT]);
  }
//+------------------------------------------------------------------+
string CSX_PairSym(const int u)
  {
   return((u < PAIR_COUNT) ? g_sym[u] : g_symX[u - PAIR_COUNT]);
  }
//+------------------------------------------------------------------+
bool CSX_PairResolved(const int u)
  {
   return((u < PAIR_COUNT) ? g_resolved[u] : g_resolvedX[u - PAIR_COUNT]);
  }
//+------------------------------------------------------------------+
int CSX_PairAtr(const int u, const bool conf)
  {
   if(u < PAIR_COUNT) return(conf ? g_atrConf[u] : g_atrPrim[u]);
   return(conf ? g_atrConfX[u - PAIR_COUNT] : g_atrPrimX[u - PAIR_COUNT]);
  }
//+------------------------------------------------------------------+
//| Index in g_ccyAll: 0..7 the core's, 8.. the extras (withExtra).   |
//+------------------------------------------------------------------+
int CSX_CcyIndex(const string c, const bool withExtra)
  {
   int i = CcyIndex(c);
   if(i >= 0 || !withExtra) return(i);
   for(int x = 0; x < CSX_COUNT; x++)
      if(g_ccyX[x] == c) return(CCY_COUNT + x);
   return(-1);
  }
//+------------------------------------------------------------------+
//| A resolved real pair of currencies a and b, either way round:     |
//| sign +1 when it is a/b, -1 when it is b/a. Unified pair index.    |
//+------------------------------------------------------------------+
bool CSX_FindPair(const string a, const string b, int &u, int &sign)
  {
   for(int i = 0; i < CSX_PAIR_TOTAL; i++)
     {
      if(!CSX_PairResolved(i)) continue;
      string n = CSX_PairName(i);
      if(n == a + b) { u = i; sign = +1; return(true); }
      if(n == b + a) { u = i; sign = -1; return(true); }
     }
   return(false);
  }
//+------------------------------------------------------------------+
//| Resolve the extra pairs, create their ATR handles and work out    |
//| each extra currency's 8 comparisons. Call after CS_Init.          |
//| enabled false: the core's 8 only (g_ccyAll etc. are still set).   |
//+------------------------------------------------------------------+
void CSX_Init(const bool enabled, const bool needPrimATR)
  {
   g_xOn = enabled;
   for(int i = 0; i < CCY_ALL; i++)
     {
      g_ccyAll[i]   = (i < CCY_COUNT) ? g_ccy[i] : g_ccyX[i - CCY_COUNT];
      g_strAll[i]   = 0.0;
      g_validAll[i] = false;
     }

   g_xResolvedPairs = 0;
   g_xReadyPairs    = 0;
   for(int x = 0; x < CSX_PAIRS; x++)
     {
      g_symX[x]      = g_pairsX[x];
      g_resolvedX[x] = false;
      g_atrPrimX[x]  = INVALID_HANDLE;
      g_atrConfX[x]  = INVALID_HANDLE;
      if(!enabled) continue;

      string sym;
      if(!ResolveSymbol(g_pairsX[x], sym)) continue;
      g_symX[x]      = sym;
      g_resolvedX[x] = true;
      g_xResolvedPairs++;

      // touch the series so the terminal starts loading history
      double tmp[];
      CopyClose(sym, g_tfPrim, 0, InpROCPeriod + 2, tmp);
      if(g_useMTF) CopyClose(sym, g_tfConf, 0, InpROCPeriod + 2, tmp);

      if(InpVolNormalize || needPrimATR)
         g_atrPrimX[x] = iATR(sym, g_tfPrim, InpATRPeriod);
      if(InpVolNormalize && g_useMTF)
         g_atrConfX[x] = iATR(sym, g_tfConf, InpATRPeriod);
     }

   for(int s = 0; s < CSX_COUNT; s++)
     {
      g_xFound[s]      = false;
      g_xLinksOk[s]    = 0;
      g_xLinksBuilt[s] = 0;
      for(int x = 0; x < CSX_PAIRS; x++)
         if(g_resolvedX[x] && StringFind(g_pairsX[x], g_ccyX[s]) >= 0) g_xFound[s] = true;

      for(int j = 0; j < CCY_COUNT; j++)
        {
         CsxLink L;
         L.kind = 0; L.hub = -1; L.pa = -1; L.sa = 0; L.pb = -1; L.sb = 0;
         int u = -1, sg = 0;
         if(g_xFound[s] && CSX_FindPair(g_ccyX[s], g_ccy[j], u, sg))
           {
            L.kind = 1; L.pa = u; L.sa = sg;
           }
         else if(g_xFound[s])
           {
            for(int h = 0; h < CCY_COUNT; h++)          // g_ccy starts USD, EUR
              {
               if(h == j) continue;
               int ua = -1, sa = 0, ub = -1, sb = 0;
               if(!CSX_FindPair(g_ccyX[s], g_ccy[h], ua, sa)) continue;
               if(!CSX_FindPair(g_ccy[j],  g_ccy[h], ub, sb)) continue;
               L.kind = 2; L.hub = h; L.pa = ua; L.sa = sa; L.pb = ub; L.sb = sb;
               break;
              }
           }
         if(L.kind != 0) g_xLinksBuilt[s]++;
         g_xLink[s * CCY_COUNT + j] = L;
        }
     }
  }
//+------------------------------------------------------------------+
void CSX_Release()
  {
   for(int x = 0; x < CSX_PAIRS; x++)
     {
      if(g_atrPrimX[x] != INVALID_HANDLE) IndicatorRelease(g_atrPrimX[x]);
      if(g_atrConfX[x] != INVALID_HANDLE) IndicatorRelease(g_atrConfX[x]);
      g_atrPrimX[x] = INVALID_HANDLE;
      g_atrConfX[x] = INVALID_HANDLE;
     }
  }
//+------------------------------------------------------------------+
//| Per-bar mean and SD of the core's 8 raw rows (sum / count of the  |
//| pair returns, before its z-score), at shifts 0..m-1. A copy of    |
//| StrengthOnTF's averaging: keep the two in step. nCcy = currencies |
//| with data. Returns the pairs that contributed, as StrengthOnTF.   |
//+------------------------------------------------------------------+
int CSX_MajorStats(const ENUM_TIMEFRAMES tf, const bool useConfHandle, const int m,
                   double &mean[], double &sd[], int &nCcy)
  {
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

   nCcy = 0;
   for(int i = 0; i < CCY_COUNT; i++) if(cnt[i] > 0) nCcy++;

   ArrayResize(mean, m);
   ArrayResize(sd, m);
   for(int k = 0; k < m; k++)
     {
      mean[k] = 0.0;
      sd[k]   = 0.0;
      int    n  = 0;
      double mu = 0.0;
      for(int i = 0; i < CCY_COUNT; i++)
         if(cnt[i] > 0) { mu += sum[k][i] / cnt[i]; n++; }
      if(n == 0) continue;
      mu /= n;

      double var = 0.0;
      for(int i = 0; i < CCY_COUNT; i++)
         if(cnt[i] > 0)
           {
            double d = sum[k][i] / cnt[i] - mu;
            var += d * d;
           }
      mean[k] = mu;
      sd[k]   = MathSqrt(var / n);
     }
   return(contributed);
  }
//+------------------------------------------------------------------+
//| Mean |y[i] - y[i+1]| for i = k .. k+P-1 (y newest first).         |
//+------------------------------------------------------------------+
double CSX_MeanMove(const double &y[], const int k, const int P)
  {
   double s = 0.0;
   for(int i = k; i < k + P; i++) s += MathAbs(y[i] - y[i + 1]);
   return(s / P);
  }
//+------------------------------------------------------------------+
//| A real leg's ATR% / mean close-to-close move (log), averaged over |
//| its last m bars: how its high-low range compares with its close   |
//| moves. 0 = no data.                                               |
//+------------------------------------------------------------------+
double CSX_LegRatio(const int u, const ENUM_TIMEFRAMES tf, const bool conf,
                    const int m, const int P)
  {
   string sym = CSX_PairSym(u);
   int    h   = CSX_PairAtr(u, conf);
   if(h == INVALID_HANDLE || BarsCalculated(h) < P + m) return(0.0);
   double a[];
   ArraySetAsSeries(a, true);
   if(CopyBuffer(h, 0, 0, m, a) < m) return(0.0);

   int need = m + P + 1;
   if(!SeriesReady(sym, tf, need)) return(0.0);
   double c[];
   ArraySetAsSeries(c, true);
   if(CopyClose(sym, tf, 0, need, c) < need) return(0.0);

   double y[];
   ArrayResize(y, need);
   for(int i = 0; i < need; i++)
     {
      if(c[i] <= 0.0) return(0.0);
      y[i] = MathLog(c[i]);
     }

   double atrPct = 0.0, move = 0.0;
   for(int k = 0; k < m; k++)
     {
      if(a[k] <= 0.0 || a[k] == EMPTY_VALUE) return(0.0);
      atrPct += a[k] / c[k];
      move   += CSX_MeanMove(y, k, P);
     }
   return((move > 0.0) ? atrPct / move : 0.0);
  }
//+------------------------------------------------------------------+
//| Normalized return of a filled pair s/j at shifts 0..m-1 of the s  |
//| leg's bars: y = sa x ln(pa) - sb x ln(pb) = ln(s/hub) - ln(j/hub) |
//| = ln(s/j), pb's close taken from its last bar opening at or       |
//| before each pa bar.                                               |
//+------------------------------------------------------------------+
bool CSX_FilledSeries(const CsxLink &L, const ENUM_TIMEFRAMES tf, const bool conf,
                      const int m, double &ret[])
  {
   int    N    = InpROCPeriod;
   int    P    = MathMax(1, InpATRPeriod);
   int    need = m + MathMax(N, InpVolNormalize ? P : 0) + 1;
   string symA = CSX_PairSym(L.pa);
   string symB = CSX_PairSym(L.pb);
   if(!SeriesReady(symA, tf, need) || !SeriesReady(symB, tf, need)) return(false);

   MqlRates ra[], rb[];
   ArraySetAsSeries(ra, true);
   ArraySetAsSeries(rb, true);
   if(CopyRates(symA, tf, 0, need, ra) < need) return(false);
   int nb = CopyRates(symB, tf, 0, need * 2, rb);
   if(nb < need) return(false);

   double y[];
   ArrayResize(y, need);
   int jb = 0;
   for(int i = 0; i < need; i++)
     {
      while(jb < nb && rb[jb].time > ra[i].time) jb++;   // both newest first
      if(jb >= nb) return(false);                        // pb doesn't reach back that far
      if(ra[i].close <= 0.0 || rb[jb].close <= 0.0) return(false);
      y[i] = L.sa * MathLog(ra[i].close) - L.sb * MathLog(rb[jb].close);
     }

   ArrayResize(ret, m);
   if(!InpVolNormalize)
     {
      for(int k = 0; k < m; k++) ret[k] = (y[k] - y[k + N]) * 100.0;
      return(true);
     }

   double qa = CSX_LegRatio(L.pa, tf, conf, m, P);
   double qb = CSX_LegRatio(L.pb, tf, conf, m, P);
   if(qa <= 0.0 || qb <= 0.0) return(false);
   double q     = (qa + qb) / 2.0;
   double sqrtN = MathSqrt((double)N);
   for(int k = 0; k < m; k++)
     {
      double atrPct = CSX_MeanMove(y, k, P) * q;   // estimated ATR / price
      if(atrPct <= 0.0) return(false);
      ret[k] = (y[k] - y[k + N]) / (atrPct * sqrtN);
     }
   return(true);
  }
//+------------------------------------------------------------------+
//| Normalized return of s against j at shifts 0..m-1: a real pair    |
//| (the core's PairReturnSeries) or a filled one.                    |
//+------------------------------------------------------------------+
bool CSX_LinkSeries(const CsxLink &L, const ENUM_TIMEFRAMES tf, const bool conf,
                    const int m, double &ret[])
  {
   if(L.kind == 2) return(CSX_FilledSeries(L, tf, conf, m, ret));
   if(L.kind != 1) return(false);

   double r[];
   if(!PairReturnSeries(CSX_PairSym(L.pa), tf, CSX_PairAtr(L.pa, conf), m, r)) return(false);
   ArrayResize(ret, m);
   for(int k = 0; k < m; k++) ret[k] = L.sa * r[k];
   return(true);
  }
//+------------------------------------------------------------------+
//| The extras on one timeframe, on the core's scale: per bar the mean|
//| of the comparisons x 8/7, z-scored as a 9th member (the core      |
//| rows plus its own), then EMA-smoothed across bars like            |
//| StrengthOnTF. Returns the core pairs that contributed.            |
//+------------------------------------------------------------------+
int CSX_OnTF(const ENUM_TIMEFRAMES tf, const bool conf,
             double &out[], bool &has[], int &linksOk[])
  {
   int    m = CS_SmoothBars();
   double mean[], sd[];
   int    nCcy = 0;
   int    contributed = CSX_MajorStats(tf, conf, m, mean, sd, nCcy);
   double alpha = (InpSmoothPeriod > 1) ? 2.0/(InpSmoothPeriod+1.0) : 1.0;
   double scale = CCY_COUNT / (CCY_COUNT - 1.0);   // 8/7, see the header

   double sum[], r[];
   ArrayResize(sum, m);
   for(int s = 0; s < CSX_COUNT; s++)
     {
      out[s]     = 0.0;
      has[s]     = false;
      linksOk[s] = 0;
      ArrayInitialize(sum, 0.0);
      for(int j = 0; j < CCY_COUNT; j++)
        {
         CsxLink L = g_xLink[s * CCY_COUNT + j];
         if(L.kind == 0) continue;
         if(!CSX_LinkSeries(L, tf, conf, m, r)) continue;
         for(int k = 0; k < m; k++) sum[k] += r[k];
         linksOk[s]++;
        }
      if(linksOk[s] < CSX_MIN_LINKS || contributed < 3) continue;

      has[s] = true;
      for(int k = m-1; k >= 0; k--)               // oldest bar -> current bar
        {
         double row = scale * sum[k] / linksOk[s];
         if(InpZScoreScale)
           {
            // mean and SD of the nCcy core rows plus this one
            double s1  = nCcy * mean[k] + row;
            double s2  = nCcy * (sd[k]*sd[k] + mean[k]*mean[k]) + row*row;
            double mu  = s1 / (nCcy + 1);
            double var = s2 / (nCcy + 1) - mu*mu;
            double sdv = (var > 0.0) ? MathSqrt(var) : 0.0;
            double denom = (InpMinRawSd > 0.0) ? MathMax(sdv, InpMinRawSd) : sdv;
            row = (denom > 0.0) ? (row - mu) / denom : 0.0;
            if(row >  InpScaleCap) row =  InpScaleCap;
            if(row < -InpScaleCap) row = -InpScaleCap;
           }
         out[s] = (k == m-1) ? row : out[s] + alpha*(row - out[s]);
        }
     }
   return(contributed);
  }
//+------------------------------------------------------------------+
//| Fill g_strAll / g_validAll: the core's 8 as CalculateStrength     |
//| left them, then the extras. Call right after CalculateStrength.   |
//| An extra currency waits until every comparison has data, or       |
//| CS_LOAD_TIMEOUT, as the core does.                                |
//+------------------------------------------------------------------+
void CSX_Calculate()
  {
   for(int i = 0; i < CCY_COUNT; i++)
     {
      g_strAll[i]   = g_strength[i];
      g_validAll[i] = g_valid[i];
     }
   g_xReadyPairs = 0;
   if(!g_xOn || g_csLoading)
     {
      for(int s = 0; s < CSX_COUNT; s++)
        {
         g_strAll[CCY_COUNT + s]   = 0.0;
         g_validAll[CCY_COUNT + s] = false;
        }
      return;
     }

   int m = CS_SmoothBars();
   for(int x = 0; x < CSX_PAIRS; x++)
      if(g_resolvedX[x] && SeriesReady(g_symX[x], g_tfPrim, InpROCPeriod + m)
         && (!g_useMTF || SeriesReady(g_symX[x], g_tfConf, InpROCPeriod + m)))
         g_xReadyPairs++;

   double prim[CSX_COUNT], conf[CSX_COUNT];
   bool   primHas[CSX_COUNT], confHas[CSX_COUNT];
   int    primOk[CSX_COUNT], confOk[CSX_COUNT];
   ArrayInitialize(conf, 0.0);
   ArrayInitialize(confHas, false);
   ArrayInitialize(confOk, 0);
   int primN = CSX_OnTF(g_tfPrim, false, prim, primHas, primOk);
   int confN = 0;
   if(g_useMTF) confN = CSX_OnTF(g_tfConf, true, conf, confHas, confOk);
   if(primN < 3) return;

   bool   timedOut = (TimeLocal() - g_csInitTime >= CS_LOAD_TIMEOUT);
   double w = InpPrimaryWeight;
   if(w < 0.0) w = 0.0;
   if(w > 1.0) w = 1.0;
   bool blend = (g_useMTF && confN >= 3);

   for(int s = 0; s < CSX_COUNT; s++)
     {
      g_xLinksOk[s] = g_useMTF ? MathMin(primOk[s], confOk[s]) : primOk[s];
      int i = CCY_COUNT + s;
      bool complete = (g_xLinksOk[s] >= g_xLinksBuilt[s]);
      if(!primHas[s] || (!g_validAll[i] && !complete && !timedOut)) continue;

      g_validAll[i] = true;
      g_strAll[i]   = (blend && confHas[s]) ? w*prim[s] + (1.0-w)*conf[s] : prim[s];
     }
  }
//+------------------------------------------------------------------+
//| The usual name of a pair of two currencies (display only).        |
//+------------------------------------------------------------------+
string CSX_PairLabel(const string a, const string b)
  {
   string order = "XAU XAG EUR GBP AUD NZD USD CAD CHF SGD MXN JPY";
   return((StringFind(order, a) <= StringFind(order, b)) ? a + b : b + a);
  }
//+------------------------------------------------------------------+
//| How extra currency s (g_ccyX index) is measured, for tooltips.    |
//+------------------------------------------------------------------+
string CSX_Tip(const int s)
  {
   string c = g_ccyX[s];
   if(!g_xFound[s]) return(StringFormat("No %s pair on this broker", c));

   string real = "";
   int nReal = 0;
   for(int j = 0; j < CCY_COUNT; j++)
     {
      CsxLink L = g_xLink[s * CCY_COUNT + j];
      if(L.kind == 1) { real += " " + CSX_PairName(L.pa); nReal++; }
     }
   string tip = StringFormat("%s vs the 8: %d real pair%s (%s)", c, nReal,
                             (nReal == 1) ? "" : "s", StringSubstr(real, 1));
   for(int h = 0; h < CCY_COUNT; h++)
     {
      string fill = "";
      int n = 0;
      for(int j = 0; j < CCY_COUNT; j++)
        {
         CsxLink L = g_xLink[s * CCY_COUNT + j];
         if(L.kind == 2 && L.hub == h) { fill += " " + CSX_PairLabel(c, g_ccy[j]); n++; }
        }
      if(n > 0) tip += StringFormat(", %d filled through %s (%s)", n, g_ccy[h], StringSubstr(fill, 1));
     }
   if(g_xLinksBuilt[s] < CCY_COUNT)
      tip += StringFormat(", %d missing", CCY_COUNT - g_xLinksBuilt[s]);
   if(g_xLinksOk[s] < g_xLinksBuilt[s])
      tip += StringFormat("; data on %d of %d so far", g_xLinksOk[s], g_xLinksBuilt[s]);
   return(tip + ". Not part of the 8's average.");
  }
//+------------------------------------------------------------------+
