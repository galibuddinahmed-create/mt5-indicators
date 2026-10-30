//+------------------------------------------------------------------+
//|                                              ZScoreReversion.mq5  |
//|   Top-right chart panel: how stretched price is from its 20 SMA,  |
//|   and how often this symbol got back to the SMA before:           |
//|    - z = (close - SMA) / std dev of the same closes, on the       |
//|      forming candle; +/-2 = the Bollinger Bands (20, 2)           |
//|    - of the past candles with a z like now's (same side, within   |
//|      InpBand), the % whose wick touched the SMA (the middle       |
//|      Bollinger band) within InpWindow candles                     |
//|   Insight only: no alerts, it never trades. Object prefix ZMR_.   |
//+------------------------------------------------------------------+
#property copyright   "Galib"
#property version     "1.00"
#property description "How far price is from its 20 SMA (z-score, +/-2 = Bollinger Bands 20, 2) and how often"
#property description "this symbol's past candles with a z like now's touched the SMA within 10 candles."
#property indicator_chart_window
#property indicator_plots 0

//--- z-score and likelihood inputs
input ENUM_TIMEFRAMES InpTimeframe   = PERIOD_CURRENT; // Timeframe (chart's by default)
input int             InpPeriod      = 20;             // SMA / std dev length (20 = middle Bollinger band)
input int             InpWindow      = 10;             // Back at the mean = a wick touches the SMA within this many candles
input int             InpHistory     = 5000;           // Past candles to count from
input double          InpBand        = 0.25;           // Similar past candles: z within +/- this of now's
input double          InpMinZ        = 1.0;            // Below this |z|: AT THE MEAN, no %
input int             InpMinSamples  = 30;             // Fewer similar candles than this: FEW CASES
//--- display inputs
input int             InpMarginX     = 10;             // Gap from chart's right edge (px)
input int             InpMarginY     = 0;              // Gap from chart's top edge (px; 0 = under the other top-right panel)
input int             InpFontSize    = 9;              // Font size
input color           InpBgColor     = C'17,19,26';    // Panel background
input color           InpAccentColor = C'86,156,255';  // Accent (title bar)

#define FONT_MONO     "Consolas"
#define FONT_BOLD     "Consolas Bold"
#define CLR_TEXT      C'226,229,237'
#define CLR_MUTED     C'128,134,152'
#define CLR_WARN      C'245,166,35'
#define CLR_POS       C'38,208,124'
#define CLR_NEG       C'240,84,84'
#define CLR_NEUTRAL   C'150,155,168'
#define CONTENT_CHARS 21.0
#define Z_FULL        2.5       // z colour full at +/- this
#define PCT_HIGH      70.0      // % at or above: green
#define PCT_MID       50.0      // % at or above: amber, below: red

string          g_prefix  = "ZMR_";
ENUM_TIMEFRAMES g_tf      = PERIOD_H1;
int             g_period  = 20;
int             g_window  = 10;
//--- history, oldest first, closed candles only (rebuilt when a candle opens)
double          g_z[];               // z of each candle, EMPTY_VALUE where the std dev is 0
int             g_rev[];             // candles until a wick touched the SMA (1..window), 0 none, -1 not scored
int             g_count   = 0;       // closed candles in g_z / g_rev
int             g_scored  = 0;       // of them, with a full window after them
datetime        g_barTime = 0;       // forming candle's open time at the last build
int             g_bars    = 0;       // Bars() at the last build
bool            g_short   = false;   // the last build got less history than asked for
bool            g_ready   = false;
//--- now
bool            g_zOk     = false;
double          g_zNow    = 0.0;
double          g_close   = 0.0, g_mean = 0.0, g_sd = 0.0;
int             g_n       = 0;       // similar past candles
int             g_hits    = 0;       // of them, back at the SMA within the window
int             g_median  = 0;       // median candles it took them

//--- font metrics (measured each draw: fits any font size / display scaling)
double g_cw  = 9.0;
int    g_lh  = 17, g_lhs = 14;
int    g_fsS = 10;

//+------------------------------------------------------------------+
int OnInit()
  {
   g_tf     = (InpTimeframe == PERIOD_CURRENT) ? (ENUM_TIMEFRAMES)_Period : InpTimeframe;
   g_period = MathMax(2, InpPeriod);
   g_window = MathMax(1, InpWindow);

   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   IndicatorSetString(INDICATOR_SHORTNAME, "Z-Score Reversion");
   EventSetTimer(1);
   Calc();
   DrawPanel();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, g_prefix);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],
                const double &high[],const double &low[],
                const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
  { return(rates_total); }
//+------------------------------------------------------------------+
void OnTimer()
  {
   Calc();
   DrawPanel();
  }
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE) DrawPanel();   // keep pinned to the right edge
   // a template swap can let the outgoing instance delete our panel
   if(id == CHARTEVENT_OBJECT_DELETE && sparam == g_prefix+"bg") DrawPanel();
  }
//+------------------------------------------------------------------+
//| History when a candle opens (or more history arrives), then z and |
//| the likelihood now.                                               |
//+------------------------------------------------------------------+
void Calc()
  {
   datetime t = iTime(_Symbol, g_tf, 0);
   int      b = Bars(_Symbol, g_tf);
   if(t != 0 && (t != g_barTime || (g_short && b != g_bars)))
      g_ready = BuildHistory();
   LiveZ();
   g_n = 0; g_hits = 0; g_median = 0;
   if(g_ready && g_zOk && MathAbs(g_zNow) >= InpMinZ)
      Likelihood();
  }
//+------------------------------------------------------------------+
//| Mean and population std dev of c[i-period+1 .. i], the formula of |
//| MT5's Bollinger Bands.                                            |
//+------------------------------------------------------------------+
void MeanSd(const double &c[], const int i, double &m, double &s)
  {
   double sum = 0.0;
   for(int k = i - g_period + 1; k <= i; k++) sum += c[k];
   m = sum / g_period;
   double sq = 0.0;
   for(int k = i - g_period + 1; k <= i; k++) sq += (c[k] - m) * (c[k] - m);
   s = MathSqrt(sq / g_period);
  }
//+------------------------------------------------------------------+
//| z of every closed candle and whether a wick touched the SMA in    |
//| the g_window candles after it: z > 0 when a low reached that      |
//| candle's SMA, z < 0 when a high did. Candles without a full       |
//| window of closed candles after them aren't scored, so the ones    |
//| that already got back early don't lift the %.                     |
//+------------------------------------------------------------------+
bool BuildHistory()
  {
   MqlRates r[];
   ArraySetAsSeries(r, false);
   int want = InpHistory + g_period + g_window;
   int got  = CopyRates(_Symbol, g_tf, 0, want, r);
   if(got < g_period + g_window + 2) return(false);
   int last = got - 1;                       // forming candle: not used here

   double c[], mean[];
   ArrayResize(c, got);
   ArrayResize(mean, got);
   ArrayResize(g_z, last);
   ArrayResize(g_rev, last);
   for(int i = 0; i < got; i++) c[i] = r[i].close;
   for(int i = 0; i < last; i++)
     {
      g_z[i]   = EMPTY_VALUE;
      g_rev[i] = -1;
      mean[i]  = 0.0;
      if(i < g_period - 1) continue;
      double m, s;
      MeanSd(c, i, m, s);
      mean[i] = m;
      if(s > 0.0) g_z[i] = (c[i] - m) / s;
     }

   g_scored = 0;
   for(int i = g_period - 1; i + g_window <= last - 1; i++)
     {
      if(g_z[i] == EMPTY_VALUE || g_z[i] == 0.0) continue;
      g_rev[i] = 0;
      g_scored++;
      for(int j = i + 1; j <= i + g_window; j++)
         if((g_z[i] > 0.0) ? r[j].low <= mean[j] : r[j].high >= mean[j])
           {
            g_rev[i] = j - i;
            break;
           }
     }

   g_count   = last;
   g_barTime = r[last].time;
   g_bars    = Bars(_Symbol, g_tf);
   g_short   = (got < want);
   return(true);
  }
//+------------------------------------------------------------------+
//| z on the forming candle.                                          |
//+------------------------------------------------------------------+
void LiveZ()
  {
   g_zOk = false;
   double c[];
   ArraySetAsSeries(c, false);
   if(CopyClose(_Symbol, g_tf, 0, g_period, c) != g_period) return;
   MeanSd(c, g_period - 1, g_mean, g_sd);
   if(g_sd <= 0.0) return;
   g_close = c[g_period - 1];
   g_zNow  = (g_close - g_mean) / g_sd;
   g_zOk   = true;
  }
//+------------------------------------------------------------------+
//| Scored past candles on the same side with z within InpBand of     |
//| now's: how many, how many got back to the SMA, median candles.    |
//+------------------------------------------------------------------+
void Likelihood()
  {
   int took[];
   ArrayResize(took, g_window + 1);
   ArrayInitialize(took, 0);
   for(int i = 0; i < g_count; i++)
     {
      if(g_rev[i] < 0) continue;
      double z = g_z[i];
      if((z > 0.0) != (g_zNow > 0.0) || MathAbs(z - g_zNow) > InpBand) continue;
      g_n++;
      if(g_rev[i] > 0)
        {
         g_hits++;
         took[g_rev[i]]++;
        }
     }
   int sum = 0;
   for(int k = 1; k <= g_window && g_hits > 0; k++)
     {
      sum += took[k];
      if(2 * sum >= g_hits)
        {
         g_median = k;
         break;
        }
     }
  }
//+------------------------------------------------------------------+
//| Panel top: InpMarginY, or (0) just below a PairStrengthSpread,    |
//| FxMomentumPanel or IndexMomentumPanel on this chart, else 20.     |
//+------------------------------------------------------------------+
int PanelTop()
  {
   if(InpMarginY > 0) return(InpMarginY);
   int top = 20;
   top = MathMax(top, BelowPanel("PSS_bg"));
   top = MathMax(top, BelowPanel("FMP_bg"));
   top = MathMax(top, BelowPanel("IMP_bg"));
   return(top);
  }
//+------------------------------------------------------------------+
int BelowPanel(const string bg)
  {
   if(ObjectFind(0, bg) < 0) return(0);
   return((int)ObjectGetInteger(0, bg, OBJPROP_YDISTANCE)
          + (int)ObjectGetInteger(0, bg, OBJPROP_YSIZE) + 6);
  }
//+------------------------------------------------------------------+
void MeasureFont()
  {
   g_fsS = MathMax(7, InpFontSize - 2);
   uint w = 0, h = 0;
   double px = InpFontSize * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;

   TextSetFont(FONT_MONO, -InpFontSize * 10);
   if(TextGetSize("0000000000", w, h) && w > 0) { g_cw = w / 10.0; g_lh = (int)h; }
   else { g_cw = px * 0.55; g_lh = (int)MathRound(px * 1.25); }

   TextSetFont(FONT_MONO, -g_fsS * 10);
   g_lhs = (TextGetSize("0", w, h) && h > 0) ? (int)h : (int)MathRound(g_lh * 0.8);
  }
//+------------------------------------------------------------------+
int CX(const double chars) { return((int)MathRound(chars * g_cw)); }
//+------------------------------------------------------------------+
color Mix(const color a, const color b, double t)
  {
   if(t < 0.0) t = 0.0; if(t > 1.0) t = 1.0;
   int ia = (int)a, ib = (int)b;
   int r  = (int)MathRound(( ia      &0xFF) + ((( ib      &0xFF) - ( ia      &0xFF)) * t));
   int g  = (int)MathRound(((ia>>8 ) &0xFF) + ((((ib>>8 ) &0xFF) - ((ia>>8 ) &0xFF)) * t));
   int bl = (int)MathRound(((ia>>16) &0xFF) + ((((ib>>16) &0xFF) - ((ia>>16) &0xFF)) * t));
   return((color)(r | (g<<8) | (bl<<16)));
  }
//+------------------------------------------------------------------+
//| Grey at 0 -> green (+) / red (-); full colour at |v| >= full.     |
//+------------------------------------------------------------------+
color ValueColor(const double v, const double full)
  {
   double norm = (full > 0.0) ? v / full : 0.0;
   if(norm > 1.0) norm = 1.0; if(norm < -1.0) norm = -1.0;
   return(Mix(CLR_NEUTRAL, (norm >= 0.0) ? CLR_POS : CLR_NEG, MathPow(MathAbs(norm), 0.7)));
  }
//+------------------------------------------------------------------+
color PctColor(const double pct)
  {
   if(pct >= PCT_HIGH) return(CLR_POS);
   if(pct >= PCT_MID)  return(CLR_WARN);
   return(CLR_NEG);
  }
//+------------------------------------------------------------------+
string TfName(const ENUM_TIMEFRAMES tf) { return(StringSubstr(EnumToString(tf), 7)); }
//+------------------------------------------------------------------+
void MakeLabel(const string name,const int x,const int y,
               const string text,const color clr,const int fontSize,
               const string font = FONT_MONO,
               const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER,
               const string tip = "")
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, (tip == "") ? "\n" : tip);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
  }
//+------------------------------------------------------------------+
void MakeRect(const string name,const int x,const int y,
              const int w,const int h,const color bg,
              const color border = clrNONE)
  {
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, MathMax(1, w));
   ObjectSetInteger(0, name, OBJPROP_YSIZE, MathMax(1, h));
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_COLOR, (border == clrNONE) ? bg : border);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, "\n");
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
  }
//+------------------------------------------------------------------+
//| Layout (main-font chars), as PairStrengthSpread:                  |
//|   title strip : symbol bold @0          TF + window small right@21|
//|   z row       : z @0 value right@9       n @12 value right@21     |
//|   status chip : arrow + TO MEAN bold @0.6    % bold right@20.6    |
//+------------------------------------------------------------------+
void DrawPanel()
  {
   MeasureFont();

   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cBorder = Mix(cBg, clrWhite, 0.16);

   int pad   = MathMax(5, CX(0.8));
   int vpad  = MathMax(2, g_lh / 4);
   int gap   = MathMax(3, g_lh / 3);
   int W     = CX(CONTENT_CHARS);
   int pw    = W + 2 * pad;
   int chartW= (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   if(chartW <= 0) return;                // chart not laid out yet (template load)
   int x0    = MathMax(0, chartW - InpMarginX - pw);
   int y0    = PanelTop();
   int cx    = x0 + pad;
   int right = cx + W;
   string P  = g_prefix;
   string tf = TfName(g_tf);

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, P+"bg") < 0) ObjectsDeleteAll(0, P);
   MakeRect(P+"bg", x0, y0, pw, 10, cBg, cBorder);   // height set at end

   //--- title strip: symbol, timeframe and window -------------------
   string hdTip = StringFormat("z = (close - SMA %d) / std dev of the same %d closes, on %s; +/-2 = the Bollinger Bands (%d, 2). "
                               "The %% is how many past candles with a z like now's had a wick touch the SMA "
                               "(the middle band) within %d candles.",
                               g_period, g_period, tf, g_period, g_window);
   double small = (double)g_fsS / InpFontSize;       // small-font width in main-font chars
   string rText = StringFormat("%s \x00B7 %d bars", tf, g_window);
   if(StringLen(_Symbol) + 1 + StringLen(rText) * small > CONTENT_CHARS)
      rText = tf;                                    // long broker names (EURUSD.ecn ...)
   int titleY = y0 + vpad;
   int hdrH   = g_lh + 2 * vpad;
   MakeRect(P+"hd_strip", x0+1, y0+1, pw-2, hdrH-1, cHead);
   MakeRect(P+"hd_acc",   x0+1, y0+1, 3,    hdrH-1, InpAccentColor);
   MakeLabel(P+"hd_sym", cx, titleY, _Symbol, clrWhite, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, hdTip);
   MakeLabel(P+"hd_tf",  right, titleY + (g_lh - g_lhs) * 3 / 4,
             rText, CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER, hdTip);
   int y = y0 + hdrH + gap;

   //--- z and likelihood --------------------------------------------
   if(!g_ready || !g_zOk)
     {
      MakeLabel(P+"msg", cx, y, "loading data\x2026", CLR_MUTED, InpFontSize, FONT_MONO,
                ANCHOR_LEFT_UPPER, "Waiting for the " + tf + " history of " + _Symbol);
      ObjectsDeleteAll(0, P+"st_");
      y += g_lh;
     }
   else
     {
      ObjectDelete(0, P+"msg");
      int    dg     = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      bool   atMean = (MathAbs(g_zNow) < InpMinZ);
      bool   few    = (!atMean && g_n < InpMinSamples);
      double pct    = (g_n > 0) ? 100.0 * g_hits / g_n : 0.0;
      double zLo    = g_zNow - InpBand, zHi = g_zNow + InpBand;     // the past candles counted
      if(g_zNow > 0.0) zLo = MathMax(0.0, zLo); else zHi = MathMin(0.0, zHi);

      // z row (PairStrengthSpread's base / quote row)
      string zTip = StringFormat("z %+.2f on the forming candle: close %s, SMA %d %s, std dev %s. "
                                 "+/-2 = the Bollinger Bands (%d, 2), 0 = the middle band.",
                                 g_zNow, DoubleToString(g_close, dg), g_period, DoubleToString(g_mean, dg),
                                 DoubleToString(g_sd, dg + 1), g_period);
      string nTip = atMean
                    ? StringFormat("Counted from |z| %.1f (\"Below this |z|\")", InpMinZ)
                    : StringFormat("%d past %s candles (of %d) had z between %+.2f and %+.2f and %d closed candles after them. "
                                   "Neighbouring candles overlap, so they aren't all independent cases.",
                                   g_n, tf, g_scored, zLo, zHi, g_window);
      MakeLabel(P+"st_zn", cx,        y, "z", CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, zTip);
      MakeLabel(P+"st_zv", cx+CX(9),  y, StringFormat("%+.2f", g_zNow), ValueColor(g_zNow, Z_FULL),
                InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, zTip);
      MakeLabel(P+"st_nn", cx+CX(12), y, "n", CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, nTip);
      MakeLabel(P+"st_nv", right,     y, atMean ? "--" : (string)g_n, few ? CLR_WARN : CLR_TEXT,
                InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, nTip);
      y += g_lh + gap;

      // status chip: arrow toward the SMA and the %
      string arrow = (g_zNow > 0.0) ? "\x2193 " : "\x2191 ";
      string status, pText, tip;
      color  sCol, pCol;
      if(atMean)
        {
         status = "AT THE MEAN";
         pText  = "\x2014";
         sCol   = CLR_MUTED;
         pCol   = CLR_MUTED;
         tip    = StringFormat("Price is within %.1f std dev of the %d SMA; the %% starts from |z| %.1f.",
                               InpMinZ, g_period, InpMinZ);
        }
      else if(few)
        {
         status = arrow + "FEW CASES";
         pText  = (g_n > 0) ? StringFormat("%.0f%%", pct) : "--";
         sCol   = CLR_MUTED;
         pCol   = CLR_MUTED;
         tip    = StringFormat("Only %d past %s candles had a z like now's (%d wanted); %d of them touched the %d SMA "
                               "within %d candles. Too few to go by.",
                               g_n, tf, InpMinSamples, g_hits, g_period, g_window);
        }
      else
        {
         status = arrow + "TO MEAN";
         pText  = StringFormat("%.0f%%", pct);
         sCol   = PctColor(pct);
         pCol   = sCol;
         tip    = StringFormat("Of %d past %s candles with a z like now's, %d (%.0f%%) touched the %d SMA "
                               "(the middle Bollinger band) within %d candles, after a median %d. "
                               "History, not a forecast.",
                               g_n, tf, g_hits, pct, g_period, g_window, g_median);
        }

      int chipH = g_lh + 4;
      int ty    = y + (chipH - g_lh) / 2;
      MakeRect(P+"st_cb", cx - CX(0.4), y, W + CX(0.8), chipH, Mix(cBg, sCol, (atMean || few) ? 0.10 : 0.18));
      MakeRect(P+"st_ca", cx - CX(0.4), y, 3, chipH, sCol);
      MakeLabel(P+"st_ct", cx + CX(0.6), ty, status, sCol, InpFontSize,
                (atMean || few) ? FONT_MONO : FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(P+"st_pv", right - CX(0.4), ty, pText, pCol, InpFontSize, FONT_BOLD, ANCHOR_RIGHT_UPPER, tip);
      y += chipH;
     }

   ObjectSetInteger(0, P+"bg", OBJPROP_YSIZE, y + pad - y0);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
