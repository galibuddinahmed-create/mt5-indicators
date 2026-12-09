//+------------------------------------------------------------------+
//|                                              FxMomentumPanel.mq5  |
//|   Top-right chart panel for the chart's own FX pair, the          |
//|   PairStrengthSpread / IndexMomentumPanel design for              |
//|   FxMomentumMatrix's M15+H1 version (originally H1+H2; 1.01 M15+  |
//|   H1 to match FxMomentumMatrix_H1 1.17):                          |
//|    - momentum on the primary and confirmation timeframe (M15, H1) |
//|    - a status chip with the move state (EARLY / RUN / PULL / EXT /|
//|      RANGE, or NO CLEAR MOVE) and the blended momentum value      |
//|    - in the title strip, the furthest daily Fibonacci pivot hit   |
//|      today in the momentum's direction (R1-R3 / S1-S3), as        |
//|      FxMomentumMatrix's PIVOT column                              |
//|   Same engine and numbers as FxMomentumMatrix_H1                  |
//|   (Include/IndexMomentumCore.mqh, Include/DailyPivotHit.mqh).     |
//|   Keep the inputs equal to FxMomentumMatrix_H1's to see identical |
//|   values. Insight only: it never trades. Object prefix FMP_.      |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.01"
#property indicator_chart_window
#property indicator_plots 0

//--- the core reads these; this panel always uses fixed timeframes, as FxMomentumMatrix
enum ENUM_IMM_TF_MODE
  {
   IMM_TF_FIXED = 0,   // Fixed: Primary (+ Confirmation) timeframe settings
   IMM_TF_CHART = 1    // Chart timeframe (follows the chart)
  };

//--- momentum inputs (same names and defaults as FxMomentumMatrix_H1 1.17)
input int              InpROCPeriod     = 14;           // Return lookback (bars)
// renamed from InpTimeframe / InpConfirmTF in 1.01 so charts and templates switch to M15+H1
input ENUM_TIMEFRAMES  InpPrimTF        = PERIOD_M15;   // Primary timeframe (also the move state's)
input bool             InpUseMTF        = true;         // Blend a confirmation timeframe
input ENUM_TIMEFRAMES  InpConfTF        = PERIOD_H1;    // Confirmation timeframe
input double           InpPrimaryWeight = 0.65;         // Weight on primary TF (0..1)
input int              InpATRPeriod     = 14;           // ATR period for normalization
input int              InpSmoothPeriod  = 3;            // EMA smoothing on momentum (bars)
//--- move-state inputs (same names and defaults as FxMomentumMatrix_H1)
input double           InpMinValue      = 0.5;          // MOVE only from this |VALUE|
input int              InpADXPeriod     = 14;           // ADX period (trend strength)
input double           InpADXTrend      = 23.0;         // ADX >= this = trending
input int              InpADXSlope      = 3;            // Bars to gauge ADX rising
input int              InpExtEMA        = 50;           // EMA period (extension anchor)
input double           InpStretchEarly  = 3.0;          // <= ATR-stretch = early/room
input double           InpStretchMax    = 5.5;          // > ATR-stretch = extended
//--- display inputs
input int              InpRefreshSeconds = 5;           // Recalc throttle (seconds)
input int              InpMarginX       = 10;           // Gap from chart's right edge (px)
input int              InpMarginY       = 20;           // Gap from chart's top edge (px)
input int              InpFontSize      = 9;            // Font size
input color            InpBgColor       = C'17,19,26';  // Panel background
input color            InpAccentColor   = C'86,156,255'; // Accent (title bar)

ENUM_IMM_TF_MODE InpTFMode = IMM_TF_FIXED;   // fixed timeframes (read by IndexMomentumCore.mqh)

#define InpTimeframe InpPrimTF
#define InpConfirmTF InpConfTF
#include <IndexMomentumCore.mqh>   // momentum and move state, shared with FxMomentumMatrix and IMM
#include <DailyPivotHit.mqh>       // today's pivot level, shared with FxMomentumMatrix

#define FONT_MONO     "Consolas"
#define FONT_BOLD     "Consolas Bold"
#define CLR_TEXT      C'226,229,237'
#define CLR_MUTED     C'128,134,152'
#define CLR_DIM       C'82,86,102'
#define CLR_WARN      C'245,166,35'
#define CLR_POS       C'38,208,124'
#define CLR_NEG       C'240,84,84'
#define CLR_NEUTRAL   C'150,155,168'
#define CLR_PIV2      C'230,200,90'     // CurrencyStrengthMatrix's pivot level 2
//--- move-state colours, as CurrencyStrengthMatrix and FxMomentumMatrix
#define CLR_EARLY     C'38,208,124'
#define CLR_RUN       C'130,190,140'
#define CLR_PULL      C'64,196,220'
#define CLR_EXT       C'245,166,35'
#define CLR_RANGE     C'125,130,145'
#define CONTENT_CHARS 21.0
#define VALUE_FULL    2.0       // colour full at +/- this, as FxMomentumMatrix's "Bar full at"
#define LOAD_TIMEOUT  60        // s; after this, show the primary timeframe alone (as FMM)

string    g_prefix   = "FMP_";
IMC_State g_s;                  // momentum and move state of the chart's symbol
int       g_pivDir   = 1;       // pivots taken in VALUE's direction: +1 R levels, -1 S levels
int       g_pivLevel = -1;      // furthest R / S level hit today: 1..3, 0 = none, -1 = loading
double    g_pivPP    = 0.0;
double    g_pivLv[3];
double    g_pivExt   = 0.0;     // today's high (up) or low (down)
int       g_tick     = 0;       // 1-second timer ticks since last calc
datetime  g_initTime = 0;

//--- font metrics (measured each draw: fits any font size / display scaling)
double g_cw  = 9.0;
int    g_lh  = 17, g_lhs = 14;
int    g_fsS = 10;

//+------------------------------------------------------------------+
int OnInit()
  {
   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   IMC_Setup();
   IMC_Reset(g_s);
   if(!IMC_CreateHandles(g_s, _Symbol))
      PrintFormat("FMP: indicator handles for %s could not all be created (error %d)", _Symbol, GetLastError());
   double tmp[];
   CopyClose(_Symbol, PERIOD_D1, 0, 2, tmp);    // start the D1 download for the pivots
   ArrayInitialize(g_pivLv, 0.0);
   g_initTime = TimeLocal();

   IndicatorSetString(INDICATOR_SHORTNAME, "FX Momentum Panel");
   EventSetTimer(1);
   Calc();
   DrawPanel();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   IMC_Release(g_s);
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
   // poll every second while loading, then on the InpRefreshSeconds throttle
   if(++g_tick < MathMax(1, InpRefreshSeconds) && Ready() && g_pivLevel >= 0) return;
   g_tick = 0;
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
//| Momentum, move state and today's pivot level in VALUE's direction |
//| (FxMomentumMatrix's rule).                                        |
//+------------------------------------------------------------------+
void Calc()
  {
   IMC_CalcMomentum(g_s, _Symbol);
   IMC_CalcMove(g_s, _Symbol);
   g_pivDir = (g_s.value >= 0.0) ? 1 : -1;
   if(!g_s.primOk || !PivotHit(_Symbol, g_pivDir, g_pivLevel, g_pivPP, g_pivLv, g_pivExt))
      g_pivLevel = -1;
  }
//+------------------------------------------------------------------+
//| Momentum on every timeframe in use (or, after LOAD_TIMEOUT, on    |
//| the primary one alone, as FxMomentumMatrix shows it).             |
//+------------------------------------------------------------------+
bool Ready()
  {
   if(!g_s.primOk) return(false);
   return(!g_useMTF || g_s.confOk || TimeLocal() - g_initTime >= LOAD_TIMEOUT);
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
color MoveColor(const int mv)
  {
   switch(mv)
     {
      case MV_EARLY: return(CLR_EARLY);
      case MV_RUN:   return(CLR_RUN);
      case MV_PULL:  return(CLR_PULL);
      case MV_EXT:   return(CLR_EXT);
      case MV_RANGE: return(CLR_RANGE);
     }
   return(CLR_MUTED);
  }
//+------------------------------------------------------------------+
//| Chip text: arrow and state for a directional move, else a word.   |
//+------------------------------------------------------------------+
string StatusText(const int mv)
  {
   if(mv == MV_EARLY || mv == MV_RUN || mv == MV_PULL || mv == MV_EXT)
      return(((g_s.value >= 0.0) ? "\x2191 " : "\x2193 ") + IMC_MoveName(mv));
   if(mv == MV_RANGE) return("RANGE");
   if(mv == MV_FLAT)  return("NO CLEAR MOVE");
   return("WAIT");
  }
//+------------------------------------------------------------------+
//| Title-strip pivot, as FxMomentumMatrix's PIVOT: R1-R3 / S1-S3 hit |
//| today, "—" none yet, "--" while D1 data loads.                    |
//+------------------------------------------------------------------+
string PivotText()
  {
   if(g_pivLevel < 0)  return("--");
   if(g_pivLevel == 0) return("\x2014");
   return(((g_pivDir >= 0) ? "R" : "S") + (string)g_pivLevel);
  }
//+------------------------------------------------------------------+
color PivotColor()
  {
   if(g_pivLevel == 1) return(CLR_POS);
   if(g_pivLevel == 2) return(CLR_PIV2);
   if(g_pivLevel == 3) return(CLR_WARN);
   return(CLR_DIM);
  }
//+------------------------------------------------------------------+
string PivotTip()
  {
   string legend = "Furthest daily Fibonacci pivot reached today in the momentum's direction: R1 / R2 / R3 "
                   "when VALUE is up (today's high), S1 / S2 / S3 when down (today's low). Same levels as "
                   "DailyPivots and FxMomentumMatrix's PIVOT: yesterday's PP +/- 0.382 / 0.618 / 1.000 x its range.";
   if(g_pivLevel < 0)
      return("Pivots: daily data still loading. " + legend);
   int    dg   = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   bool   up   = (g_pivDir >= 0);
   string side = up ? "R" : "S";
   return(StringFormat("Pivots: today's %s %s %s (PP %s, %s1 %s, %s2 %s, %s3 %s). %s",
                       up ? "high" : "low", DoubleToString(g_pivExt, dg),
                       (g_pivLevel > 0) ? "hit " + side + (string)g_pivLevel : "has not reached " + side + "1",
                       DoubleToString(g_pivPP, dg),
                       side, DoubleToString(g_pivLv[0], dg),
                       side, DoubleToString(g_pivLv[1], dg),
                       side, DoubleToString(g_pivLv[2], dg), legend));
  }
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
//|   title strip : symbol bold @0           pivot right@21           |
//|   timeframes  : PRIM @0 value right@9     CONF @12 value right@21 |
//|                 (ADX instead of CONF without a confirmation TF)   |
//|   status chip : arrow + state bold @0.6  VALUE bold right@20.6    |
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
   int y0    = InpMarginY;
   int cx    = x0 + pad;
   int right = cx + W;
   string P  = g_prefix;

   // objects draw in creation order: if the background has to be
   // (re)created, rebuild everything so text never ends up beneath it
   if(ObjectFind(0, P+"bg") < 0) ObjectsDeleteAll(0, P);
   MakeRect(P+"bg", x0, y0, pw, 10, cBg, cBorder);   // height set at end

   //--- title strip: symbol, and today's pivot level ---------------
   string tfTip  = StringFormat("Momentum on %s, %d-bar return in ATR(%d) units - same engine as FxMomentumMatrix_H1",
                                IMC_TFLabel(), g_roc, g_atrN);
   double small  = (double)g_fsS / InpFontSize;      // small-font width in main-font chars
   string rText  = "pivot " + PivotText();
   if(StringLen(_Symbol) + 1 + StringLen(rText) * small > CONTENT_CHARS)
      rText = PivotText();                           // long broker names (EURUSD.ecn ...)
   int titleY = y0 + vpad;
   int hdrH   = g_lh + 2 * vpad;
   MakeRect(P+"hd_strip", x0+1, y0+1, pw-2, hdrH-1, cHead);
   MakeRect(P+"hd_acc",   x0+1, y0+1, 3,    hdrH-1, InpAccentColor);
   MakeLabel(P+"hd_sym", cx, titleY, _Symbol, clrWhite, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, tfTip);
   MakeLabel(P+"hd_tf",  right, titleY + (g_lh - g_lhs) * 3 / 4,
             rText, PivotColor(), g_fsS, (g_pivLevel > 0) ? FONT_BOLD : FONT_MONO, ANCHOR_RIGHT_UPPER,
             PivotTip());
   int y = y0 + hdrH + gap;

   //--- momentum block ---------------------------------------------
   if(!Ready())
     {
      MakeLabel(P+"msg", cx, y, "loading data\x2026", CLR_MUTED, InpFontSize, FONT_MONO,
                ANCHOR_LEFT_UPPER, "Waiting for the history of " + _Symbol);
      ObjectsDeleteAll(0, P+"st_");
      y += g_lh;
     }
   else
     {
      ObjectDelete(0, P+"msg");
      string pName = IMC_TFName(g_tfPrim);
      string pTip  = StringFormat("%s momentum: %d-bar log return / (ATR(%d) / price x sqrt %d), EMA(%d) over bars",
                                  pName, g_roc, g_atrN, g_roc, g_smooth);

      // timeframes row (PairStrengthSpread's base / quote row)
      MakeLabel(P+"st_pn", cx,        y, pName, CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, pTip);
      MakeLabel(P+"st_pv", cx+CX(9),  y, StringFormat("%+.2f", g_s.vPrim), ValueColor(g_s.vPrim, VALUE_FULL),
                InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, pTip);
      if(g_useMTF)
        {
         string qName = IMC_TFName(g_tfConf);
         string qTip  = StringFormat("%s momentum, the confirmation timeframe (weight %.2f)", qName, 1.0 - g_w);
         MakeLabel(P+"st_qn", cx+CX(12), y, qName, CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, qTip);
         MakeLabel(P+"st_qv", right,     y, g_s.confOk ? StringFormat("%+.2f", g_s.vConf) : "--",
                   g_s.confOk ? ValueColor(g_s.vConf, VALUE_FULL) : CLR_MUTED,
                   InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, qTip);
        }
      else
        {
         string aTip = StringFormat("ADX(%d) on %s; trending at >= %.0f", InpADXPeriod, pName, InpADXTrend);
         bool   aOk  = (g_s.move != MV_WAIT);
         MakeLabel(P+"st_qn", cx+CX(12), y, "ADX", CLR_TEXT, InpFontSize, FONT_BOLD, ANCHOR_LEFT_UPPER, aTip);
         MakeLabel(P+"st_qv", right,     y, aOk ? StringFormat("%.0f", g_s.adx) : "--",
                   (aOk && g_s.adx >= InpADXTrend) ? CLR_TEXT : CLR_MUTED,
                   InpFontSize, FONT_MONO, ANCHOR_RIGHT_UPPER, aTip);
        }
      y += g_lh + gap;

      // status chip: move state on the left, blended VALUE on the right
      int    mv     = g_s.move;
      bool   dirMv  = (mv == MV_EARLY || mv == MV_RUN || mv == MV_PULL || mv == MV_EXT);
      color  sCol   = MoveColor(mv);
      string blend  = (g_useMTF && g_s.confOk)
                      ? StringFormat("VALUE %+.2f = %.2f x %s %+.2f + %.2f x %s %+.2f", g_s.value,
                                     g_w, pName, g_s.vPrim, 1.0 - g_w, IMC_TFName(g_tfConf), g_s.vConf)
                      : StringFormat("VALUE %+.2f on %s", g_s.value, pName);
      string tip    = IMC_MoveTip(g_s, _Symbol) + ". " + blend + ". " + IMC_StateLegend();

      int chipH = g_lh + 4;
      int ty    = y + (chipH - g_lh) / 2;
      MakeRect(P+"st_cb", cx - CX(0.4), y, W + CX(0.8), chipH, Mix(cBg, sCol, dirMv ? 0.18 : 0.10));
      MakeRect(P+"st_ca", cx - CX(0.4), y, 3, chipH, sCol);
      MakeLabel(P+"st_ct", cx + CX(0.6), ty, StatusText(mv), sCol, InpFontSize,
                dirMv ? FONT_BOLD : FONT_MONO, ANCHOR_LEFT_UPPER, tip);
      MakeLabel(P+"st_gv", right - CX(0.4), ty, StringFormat("%+.2f", g_s.value),
                (mv == MV_FLAT) ? CLR_MUTED : ValueColor(g_s.value, VALUE_FULL),
                InpFontSize, FONT_BOLD, ANCHOR_RIGHT_UPPER, tip);
      y += chipH;
     }

   ObjectSetInteger(0, P+"bg", OBJPROP_YSIZE, y + pad - y0);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
