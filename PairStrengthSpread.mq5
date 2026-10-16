//+------------------------------------------------------------------+
//|                                           PairStrengthSpread.mq5  |
//|   Top-right chart panel for the chart's own pair:                 |
//|    - live strength of its base & quote currency and their gap     |
//|      (same engine/numbers as CurrencyStrengthMatrix)              |
//|    - whether the two currencies are in opposite phases            |
//|      (one > 0, the other < 0) and the gap clears the minimum      |
//|    - countdown to the close of the current chart candle           |
//|   Keep the strength inputs equal to CurrencyStrengthMatrix's to   |
//|   see identical values.                                           |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.20"
#property indicator_chart_window
#property indicator_plots 0

//--- which timeframe(s) the strength is measured on
enum ENUM_CS_TF_MODE
  {
   CS_TF_FIXED = 0,   // Fixed: Primary (+ Confirmation) TF settings
   CS_TF_CHART = 1    // Chart timeframe (follows the chart)
  };

//--- strength inputs (same defaults as CurrencyStrengthMatrix)
input ENUM_CS_TF_MODE   InpTFMode         = CS_TF_FIXED; // Strength timeframe
input int               InpROCPeriod      = 14;          // Return lookback (bars)
input ENUM_TIMEFRAMES   InpTimeframe      = PERIOD_H1;   // Primary timeframe (Fixed mode)
input bool              InpUseMTF         = true;        // Blend a confirmation timeframe (Fixed mode)
input ENUM_TIMEFRAMES   InpConfirmTF      = PERIOD_H4;   // Confirmation timeframe (Fixed mode)
input double            InpPrimaryWeight  = 0.65;        // Weight on primary TF (0..1)
input bool              InpVolNormalize   = true;        // ATR-normalize returns
input int               InpATRPeriod      = 14;          // ATR period for normalization
input bool              InpZScoreScale    = true;        // Scale output to bounded z-score
input double            InpScaleCap       = 10.0;        // Output clamp (+/-)
input int               InpSmoothPeriod   = 3;           // EMA smoothing on strength (bars)
input double            InpMinSpread      = 1.0;         // Potential trade: min strength gap
//--- display inputs
input int               InpRefreshSeconds = 5;           // Strength recalc throttle (seconds)
input string            InpSuffix         = "";          // Broker symbol suffix e.g. ".m"
input int               InpMarginX        = 10;          // Gap from chart's right edge (px)
input int               InpMarginY        = 20;          // Gap from chart's top edge (px)
input int               InpFontSize       = 9;           // Font size
input color             InpBgColor        = C'17,19,26'; // Panel background
input color             InpAccentColor    = C'86,156,255'; // Accent (title bar)

#include <CurrencyStrengthCore.mqh>

#define FONT_MONO   "Consolas"
#define FONT_BOLD   "Consolas Bold"
#define CLR_TEXT    C'226,229,237'
#define CLR_MUTED   C'128,134,152'
#define CLR_DIM     C'82,86,102'
#define CLR_POS     C'38,208,124'
#define CLR_NEG     C'240,84,84'
#define CLR_NEUTRAL C'150,155,168'
#define CLR_WARN    C'245,166,35'
#define CONTENT_CHARS 21.0

string g_prefix = "PSS_";
int    g_base   = -1;      // currency index of the chart's base ccy
int    g_quote  = -1;      // currency index of the chart's quote ccy
int    g_tick   = 0;       // 1-second timer ticks since last strength calc

//--- font metrics (measured each draw: fits any font size / display scaling)
double g_cw  = 9.0;
int    g_lh  = 17, g_lhs = 14, g_lhb = 22;
int    g_fsS = 10, g_fsB = 16;

//+------------------------------------------------------------------+
int OnInit()
  {
   string b = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_BASE);
   string q = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   g_base  = CcyIndex(b);
   g_quote = CcyIndex(q);
   if(g_base < 0 || g_quote < 0)
     {
      g_base  = CcyIndex(StringSubstr(_Symbol, 0, 3));
      g_quote = CcyIndex(StringSubstr(_Symbol, 3, 3));
     }

   // templates save chart objects: drop any stale panel copy that came
   // with the template so the panel is rebuilt fresh and correctly layered
   ObjectsDeleteAll(0, g_prefix);
   ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);

   CS_Init(false, InpTFMode == CS_TF_CHART);
   IndicatorSetString(INDICATOR_SHORTNAME, "Pair Strength Spread");
   EventSetTimer(1);
   CalculateStrength();
   DrawPanel();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   CS_Release();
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
   // the candle timer ticks every second; strength on the throttle
   if(++g_tick >= MathMax(1, InpRefreshSeconds) || g_csLoading)
     { g_tick = 0; CalculateStrength(); }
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
//| Seconds until the current chart candle closes (-1 = unknown).     |
//+------------------------------------------------------------------+
long SecondsToClose()
  {
   datetime open = iTime(_Symbol, _Period, 0);
   if(open == 0) return(-1);
   datetime closeT;
   if(_Period == PERIOD_MN1)
     {
      MqlDateTime t; TimeToStruct(open, t);
      t.mon++; if(t.mon > 12) { t.mon = 1; t.year++; }
      t.day = 1; t.hour = 0; t.min = 0; t.sec = 0;
      closeT = StructToTime(t);
     }
   else
      closeT = open + PeriodSeconds(_Period);
   return((long)(closeT - TimeTradeServer()));
  }
//+------------------------------------------------------------------+
string FormatCountdown(long s)
  {
   long d = s / 86400; s %= 86400;
   long h = s / 3600;  s %= 3600;
   long m = s / 60;    s %= 60;
   if(d > 0) return(StringFormat("%dd %02d:%02d", d, h, m));
   if(h > 0) return(StringFormat("%02d:%02d:%02d", h, m, s));
   return(StringFormat("%02d:%02d", m, s));
  }
//+------------------------------------------------------------------+
void MeasureFont()
  {
   g_fsS = MathMax(7, InpFontSize - 2);
   g_fsB = InpFontSize + 3;
   uint w = 0, h = 0;
   double px = InpFontSize * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 72.0;

   TextSetFont(FONT_MONO, -InpFontSize * 10);
   if(TextGetSize("0000000000", w, h) && w > 0) { g_cw = w / 10.0; g_lh = (int)h; }
   else { g_cw = px * 0.55; g_lh = (int)MathRound(px * 1.25); }

   TextSetFont(FONT_MONO, -g_fsS * 10);
   g_lhs = (TextGetSize("0", w, h) && h > 0) ? (int)h : (int)MathRound(g_lh * 0.8);

   TextSetFont(FONT_BOLD, -g_fsB * 10);
   g_lhb = (TextGetSize("0", w, h) && h > 0) ? (int)h : (int)MathRound(g_lh * 1.35);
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
color StrengthColor(const double v, const double full)
  {
   double norm = (full > 0.0) ? v / full : 0.0;
   if(norm > 1.0) norm = 1.0; if(norm < -1.0) norm = -1.0;
   return(Mix(CLR_NEUTRAL, (norm >= 0.0) ? CLR_POS : CLR_NEG, MathPow(MathAbs(norm), 0.7)));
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
//| Layout (main-font chars):                                         |
//|   title strip : symbol bold @0          TFs small right@21        |
//|   currencies  : BASE @0 value right@9    QUOTE @12 value right@21 |
//|   gap         : "STRENGTH GAP" small @0  big value right@21       |
//|   status chip : full width                                        |
//|   timer       : "<TF> CLOSES IN" small @0  big right@21           |
//+------------------------------------------------------------------+
void DrawPanel()
  {
   MeasureFont();

   color cBg     = InpBgColor;
   color cHead   = Mix(cBg, clrWhite, 0.06);
   color cLine   = Mix(cBg, clrWhite, 0.13);
   color cBorder = Mix(cBg, clrWhite, 0.16);

   int pad   = MathMax(6, CX(1.0));
   int vpad  = MathMax(3, g_lh / 3);
   int gap   = MathMax(4, g_lh / 2);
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

   //--- title strip ------------------------------------------------
   string tfText = g_chartTF ? CS_TFLabel() + " \x00B7 chart" : CS_TFLabel() + " strength";
   int titleY = y0 + vpad;
   int hdrH   = g_lh + 2 * vpad;
   MakeRect(P+"hd_strip", x0+1, y0+1, pw-2, hdrH-1, cHead);
   MakeRect(P+"hd_acc",   x0+1, y0+1, 3,    hdrH-1, InpAccentColor);
   MakeLabel(P+"hd_sym", cx, titleY, _Symbol, clrWhite, InpFontSize, FONT_BOLD);
   MakeLabel(P+"hd_tf",  right, titleY + (g_lh - g_lhs) * 3 / 4,
             tfText, CLR_MUTED, g_fsS, FONT_MONO, ANCHOR_RIGHT_UPPER,
             StringFormat("Currency strength on %s%s, %d-bar return - same engine as CurrencyStrengthMatrix",
                          CS_TFLabel(), g_chartTF ? " (chart timeframe)" : "", InpROCPeriod));
   int y = y0 + hdrH + gap;

   //--- strength block ---------------------------------------------
   bool fx = (g_base >= 0 && g_quote >= 0 && g_base != g_quote);
   if(!fx)
     {
      MakeLabel(P+"msg", cx, y, "not a major FX pair", CLR_MUTED, InpFontSize, FONT_MONO,
                ANCHOR_LEFT_UPPER, "Strength covers USD EUR GBP JPY AUD NZD CAD CHF only");
      ObjectsDeleteAll(0, P+"st_");
      y += g_lh + gap;
     }
   else if(g_csLoading || !g_valid[g_base] || !g_valid[g_quote])
     {
      MakeLabel(P+"msg", cx, y,
                StringFormat("loading data\x2026 %d/%d pairs", g_readyPairs, g_resolvedPairs),
                CLR_MUTED, InpFontSize);
      ObjectsDeleteAll(0, P+"st_");
      y += g_lh + gap;
     }
   else
     {
      ObjectDelete(0, P+"msg");
      string bName = g_ccy[g_base], qName = g_ccy[g_quote];
      double bv  = g_strength[g_base];
      double qv  = g_strength[g_quote];
      double gp  = bv - qv;                 // > 0: base stronger -> buy bias
      color  bCol = StrengthColor(bv, 1.5);
      color  qCol = StrengthColor(qv, 1.5);

      // currencies row
      MakeLabel(P+"st_bn", cx,          y, bName, CLR_TEXT, InpFontSize, FONT_BOLD,
                ANCHOR_LEFT_UPPER, "Base currency strength");
      MakeLabel(P+"st_bv", cx+CX(9) ,   y, StringFormat("%+.2f", bv), bCol, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER, "Base currency strength");
      MakeLabel(P+"st_qn", cx+CX(12),   y, qName, CLR_TEXT, InpFontSize, FONT_BOLD,
                ANCHOR_LEFT_UPPER, "Quote currency strength");
      MakeLabel(P+"st_qv", right,       y, StringFormat("%+.2f", qv), qCol, InpFontSize,
                FONT_MONO, ANCHOR_RIGHT_UPPER, "Quote currency strength");
      y += g_lh + gap / 2;

      // gap row
      string gapTip = StringFormat("%s %+.2f minus %s %+.2f. Potential trade needs |gap| >= %.2f",
                                   bName, bv, qName, qv, InpMinSpread);
      MakeLabel(P+"st_gl", cx, y + (g_lhb - g_lhs) * 3 / 4, "STRENGTH GAP", CLR_MUTED, g_fsS,
                FONT_MONO, ANCHOR_LEFT_UPPER, gapTip);
      MakeLabel(P+"st_gv", right, y, StringFormat("%+.2f", gp), StrengthColor(gp, 2.5), g_fsB,
                FONT_BOLD, ANCHOR_RIGHT_UPPER, gapTip);
      y += g_lhb + gap / 2;

      // phase / status chip
      bool   buyOpp  = (bv > 0.0 && qv < 0.0);
      bool   sellOpp = (bv < 0.0 && qv > 0.0);
      bool   bigGap  = (MathAbs(gp) >= InpMinSpread);
      string status, tip;
      color  sCol;
      if((buyOpp || sellOpp) && bigGap)
        {
         status = buyOpp ? "POTENTIAL BUY" : "POTENTIAL SELL";
         sCol   = buyOpp ? CLR_POS : CLR_NEG;
         tip    = StringFormat("%s is %s and %s is %s, gap %.2f >= %.2f",
                               bName, (bv > 0) ? "strong" : "weak",
                               qName, (qv > 0) ? "strong" : "weak", MathAbs(gp), InpMinSpread);
        }
      else if(buyOpp || sellOpp)
        {
         status = StringFormat("OPPOSED \x00B7 GAP < %.2f", InpMinSpread);
         sCol   = CLR_WARN;
         tip    = "Currencies are in opposite phases, but the gap is below the minimum";
        }
      else
        {
         status = (bv >= 0.0 && qv >= 0.0) ? "BOTH STRONG"
                                           : (bv <= 0.0 && qv <= 0.0) ? "BOTH WEAK"
                                                                      : "NOT OPPOSED";
         sCol   = CLR_MUTED;
         tip    = "Both currencies are on the same side of zero - no strength/weakness divergence";
        }
      int chipH = g_lh + 4;
      MakeRect(P+"st_cb", cx - CX(0.4), y, W + CX(0.8), chipH, Mix(cBg, sCol, 0.18));
      MakeRect(P+"st_ca", cx - CX(0.4), y, 3, chipH, sCol);
      MakeLabel(P+"st_ct", cx + CX(0.6), y + (chipH - g_lh) / 2, status, sCol, InpFontSize,
                FONT_BOLD, ANCHOR_LEFT_UPPER, tip);
      y += chipH + gap;
     }

   //--- candle close timer -----------------------------------------
   MakeRect(P+"tm_line", cx, y, W, 1, cLine);
   y += gap;
   string chartTF = StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7);
   long   left    = SecondsToClose();
   string tText;
   color  tCol;
   if(left < 0) { tText = "--:--"; tCol = CLR_DIM; }
   else
     {
      tText = FormatCountdown(left);
      long per = PeriodSeconds(_Period);
      tCol = (left <= MathMax(60, per / 10)) ? CLR_WARN : CLR_TEXT;
     }
   string tTip = (left < 0) ? "Waiting for a new tick (market closed or quiet)"
                            : StringFormat("Time until the current %s candle closes (server time)", chartTF);
   MakeLabel(P+"tm_l", cx, y + (g_lhb - g_lhs) * 3 / 4,
             StringFormat("%s CLOSES IN", chartTF), CLR_MUTED, g_fsS,
             FONT_MONO, ANCHOR_LEFT_UPPER, tTip);
   MakeLabel(P+"tm_v", right, y, tText, tCol, g_fsB, FONT_BOLD, ANCHOR_RIGHT_UPPER, tTip);
   y += g_lhb;

   ObjectSetInteger(0, P+"bg", OBJPROP_YSIZE, y + pad - y0);
   ChartRedraw();
  }
//+------------------------------------------------------------------+
