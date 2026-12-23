//+------------------------------------------------------------------+
//|                                             SesChart/Pivots.mqh  |
//|  Pooled Daily Pivots (Fibonacci / Classic / Camarilla), Daily    |
//|  Bias + Yesterday H/L/C, Round Numbers (00 / 50) with shared     |
//|  per-symbol saved distances, and Close Chart button.             |
//+------------------------------------------------------------------+
#ifndef __SESCHART_PIVOTS_MQH__
#define __SESCHART_PIVOTS_MQH__

#include <SesChartCore.mqh>
#include <RoundNumberStep.mqh>
#include <SesChartQuickLot.mqh>

enum ENUM_SCH_PIVOT_MODE
  {
   SCH_PIVOT_CLASSIC   = 0,
   SCH_PIVOT_FIBONACCI = 1,
   SCH_PIVOT_CAMARILLA = 2
  };

enum ENUM_SCH_PIVOT_VIEW
  {
   SCH_VIEW_TODAY = 0,
   SCH_VIEW_DAYS  = 1
  };

#define SCH_PV_MAX_DAYS  10
#define SCH_PV_MAX_RN    40
#define SCH_PV_DIST_FILE "DailyPivots_RoundLines.csv"

// Config
ENUM_SCH_PIVOT_MODE g_pvMode        = SCH_PIVOT_FIBONACCI;
ENUM_SCH_PIVOT_VIEW g_pvView        = SCH_VIEW_TODAY;
int                 g_pvDays        = 5;
bool                g_pvShowL3      = true;
bool                g_pvShowLabels  = true;
bool                g_pvShowPrices  = true;
bool                g_pvShowBias    = true;
bool                g_pvShowYest    = true;
bool                g_pvShowPdhPdl  = true;
color               g_pvPdhPdlClr   = C'215,150,255';
int                 g_pvFontSize    = 8;
color               g_pvPPClr       = clrGold;
color               g_pvRClr        = C'240,84,84';
color               g_pvSClr        = C'38,208,124';
int                 g_pvPPWidth     = 2;
int                 g_pvLvlWidth    = 1;
ENUM_LINE_STYLE     g_pvLvlStyle    = STYLE_DASH;
bool                g_pvShowRound   = true;
bool                g_pvShowHalf    = true;
double              g_pvRoundDist   = 0.0;
bool                g_pvShowRnBox   = true;
bool                g_pvShowClose   = true;
bool                g_pvShowQl      = true;
bool                g_pvShowRnLbl   = true;
color               g_pvRn00Clr     = C'0,170,255';
color               g_pvRn50Clr     = C'0,110,170';
ENUM_LINE_STYLE     g_pvRn00Style   = STYLE_SOLID;
ENUM_LINE_STYLE     g_pvRn50Style   = STYLE_DASH;

// State
datetime g_pvLastD1     = 0;
datetime g_pvLastBar    = 0;
double   g_pvTodayPP    = 0.0;
double   g_pvYestH      = 0.0;
double   g_pvYestL      = 0.0;
double   g_pvYestC      = 0.0;
int      g_pvBiasDir    = 0;
double   g_pvLastPMin   = 0.0;
double   g_pvLastPMax   = 0.0;
double   g_pvUserDist   = 0.0;
int      g_pvRnCount    = 0;
bool     g_pvQlOn       = false;
int      g_pvQlX        = 10;
int      g_pvQlY        = 96;

const string SCH_PV_NAMES[7] = {"S3","S2","S1","PP","R1","R2","R3"};

//+------------------------------------------------------------------+
void SchPvInit(const ENUM_SCH_PIVOT_MODE mode, const ENUM_SCH_PIVOT_VIEW view,
               const int days, const bool showL3, const bool showLbl,
               const bool showPx, const bool showBias, const bool showYest,
               const int fontSz, const color ppClr, const color rClr,
               const color sClr, const bool showRound, const bool showHalf,
               const double rnDist, const bool showRnBox, const bool showClose,
               const bool showPdhPdl = true, const color pdhPdlClr = C'215,150,255',
               const bool showQl = true)
  {
   g_pvMode       = mode;
   g_pvView       = view;
   g_pvDays       = MathMax(1, MathMin(SCH_PV_MAX_DAYS, days));
   g_pvShowL3     = showL3;
   g_pvShowLabels = showLbl;
   g_pvShowPrices = showPx;
   g_pvShowBias   = showBias;
   g_pvShowYest   = showYest;
   g_pvShowPdhPdl = showPdhPdl;
   g_pvPdhPdlClr  = pdhPdlClr;
   g_pvFontSize   = fontSz;
   g_pvPPClr      = ppClr;
   g_pvRClr       = rClr;
   g_pvSClr       = sClr;
   g_pvShowRound  = showRound;
   g_pvShowHalf   = showHalf;
   g_pvRoundDist  = rnDist;
   g_pvShowRnBox  = showRnBox;
   g_pvShowClose  = showClose;
   g_pvShowQl     = showQl;
   g_pvQlOn       = false;
   g_pvQlX        = 10;
   g_pvQlY        = 96;
   g_pvLastD1     = 0;
   g_pvLastBar    = 0;
   g_pvLastPMin   = 0.0;
   g_pvLastPMax   = 0.0;
   g_pvUserDist   = 0.0;
   g_pvRnCount    = 0;
   SchPvLoadUserDist();
  }

//+------------------------------------------------------------------+
void SchPvLoadUserDist()
  {
   g_pvUserDist = 0.0;
   if(!FileIsExist(SCH_PV_DIST_FILE, FILE_COMMON))
      return;
   int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE, ',');
   if(h == INVALID_HANDLE)
      return;
   string myKey = _Symbol;
   StringToUpper(myKey);
   while(!FileIsEnding(h))
     {
      string sym  = FileReadString(h);
      string dist = FileIsLineEnding(h) ? "" : FileReadString(h);
      while(!FileIsLineEnding(h) && !FileIsEnding(h))
         FileReadString(h);
      StringTrimLeft(sym);
      StringTrimRight(sym);
      double v = StringToDouble(dist);
      if(sym == "" || v <= 0.0)
         continue;
      string k = sym;
      StringToUpper(k);
      if(k == myKey)
        {
         g_pvUserDist = v;
         break;
        }
     }
   FileClose(h);
  }

//+------------------------------------------------------------------+
bool SchPvSaveUserDist(const double dist)
  {
   string keys[];
   double vals[];
   int n = 0;

   if(FileIsExist(SCH_PV_DIST_FILE, FILE_COMMON))
     {
      int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE, ',');
      if(h != INVALID_HANDLE)
        {
         while(!FileIsEnding(h))
           {
            string sym = FileReadString(h);
            string ds  = FileIsLineEnding(h) ? "" : FileReadString(h);
            while(!FileIsLineEnding(h) && !FileIsEnding(h))
               FileReadString(h);
            StringTrimLeft(sym);
            StringTrimRight(sym);
            double v = StringToDouble(ds);
            if(sym == "" || v <= 0.0)
               continue;
            ArrayResize(keys, n + 1);
            ArrayResize(vals, n + 1);
            keys[n] = sym;
            vals[n] = v;
            n++;
           }
         FileClose(h);
        }
     }

   string myKey = _Symbol;
   StringToUpper(myKey);
   bool found = false;
   for(int i = 0; i < n; i++)
     {
      string k = keys[i];
      StringToUpper(k);
      if(k == myKey)
        {
         vals[i] = dist;
         found = true;
         break;
        }
     }
   if(!found && dist > 0.0)
     {
      ArrayResize(keys, n + 1);
      ArrayResize(vals, n + 1);
      keys[n] = _Symbol;
      vals[n] = dist;
      n++;
     }

   string tmpFile = SCH_PV_DIST_FILE + "." + IntegerToString(ChartID()) + ".tmp";
   int hw = FileOpen(tmpFile, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
   if(hw == INVALID_HANDLE)
      return(false);
   FileWrite(hw, "symbol", "distance between round lines");
   for(int i = 0; i < n; i++)
     {
      if(vals[i] > 0.0)
         FileWrite(hw, keys[i], DoubleToString(vals[i], 6));
     }
   ResetLastError();
   FileFlush(hw);
   int err = GetLastError();
   FileClose(hw);
   if(err != 0 || !FileMove(tmpFile, FILE_COMMON, SCH_PV_DIST_FILE, FILE_COMMON | FILE_REWRITE))
     {
      FileDelete(tmpFile, FILE_COMMON);
      return(false);
     }
   g_pvUserDist = dist;
   return(true);
  }

//+------------------------------------------------------------------+
double SchPvRoundStep()
  {
   double d = (g_pvRoundDist > 0.0) ? g_pvRoundDist : g_pvUserDist;
   if(d > 0.0)
      return(g_pvShowHalf ? d * 2.0 : d);
   double adr = 0.0;
   ENUM_RN_CLASS cls = RN_OTHER;
   return(RN_Step(_Symbol, false, adr, cls));
  }

//+------------------------------------------------------------------+
void SchPvCalcLevels(const double h, const double l, const double c, double &lv[])
  {
   ArrayResize(lv, 7);
   double pp  = (h + l + c) / 3.0;
   double rng = h - l;
   lv[3] = pp;
   if(g_pvMode == SCH_PIVOT_FIBONACCI)
     {
      lv[4] = pp + 0.382 * rng;
      lv[5] = pp + 0.618 * rng;
      lv[6] = pp + 1.000 * rng;
      lv[2] = pp - 0.382 * rng;
      lv[1] = pp - 0.618 * rng;
      lv[0] = pp - 1.000 * rng;
     }
   else if(g_pvMode == SCH_PIVOT_CLASSIC)
     {
      lv[4] = 2.0 * pp - l;
      lv[5] = pp + rng;
      lv[6] = h + 2.0 * (pp - l);
      lv[2] = 2.0 * pp - h;
      lv[1] = pp - rng;
      lv[0] = l - 2.0 * (h - pp);
     }
   else // Camarilla
     {
      lv[4] = c + rng * 1.1 / 12.0;
      lv[5] = c + rng * 1.1 / 6.0;
      lv[6] = c + rng * 1.1 / 4.0;
      lv[2] = c - rng * 1.1 / 12.0;
      lv[1] = c - rng * 1.1 / 6.0;
      lv[0] = c - rng * 1.1 / 4.0;
     }
  }

//+------------------------------------------------------------------+
color SchPvColor(const int k)
  {
   if(k == 3) return(g_pvPPClr);
   return(k > 3 ? g_pvRClr : g_pvSClr);
  }

//+------------------------------------------------------------------+
void SchPvDrawTopLeftUI(const bool syncRoundBox = false)
  {
   bool hasBias  = (g_pvShowBias && g_pvTodayPP > 0.0);
   bool hasYest  = (hasBias && g_pvShowYest && g_pvYestH > 0.0);
   bool hasRound = (g_pvShowRound && g_pvShowRnBox);
   bool hasClose = g_pvShowClose;
   bool hasQl    = g_pvShowQl;
   bool qlOn     = hasQl ? SchQlIsAttached() : false;
   g_pvQlOn      = qlOn;

   if(!hasBias && !hasRound && !hasClose && !hasQl)
     {
      SchHideObj("SCH_PV_BG");
      SchHideObj("SCH_PV_ACC");
      SchHideObj("SCH_PV_BIAS");
      SchHideObj("SCH_PV_YEST");
      SchHideObj("SCH_PV_RN_CAP");
      SchHideObj("SCH_PV_RN_ED");
      SchHideObj("SCH_PV_CLOSE");
      SchHideObj("SCH_PV_QL");
      return;
     }

   double cw = 7.0;
   int    lh = 14;
   SchMeasureFont(g_pvFontSize, cw, lh);

   int x0   = 10;
   int y0   = 20;
   int padX = 10;
   int padY = 7;
   int rowH = lh + 5;
   int btnH = lh + 6;

   string bTxt = "";
   color  bClr = g_pvPPClr;
   if(hasBias)
     {
      double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(px <= 0.0) px = iClose(_Symbol, _Period, 0);
      int dir = (px > g_pvTodayPP) ? 1 : (px < g_pvTodayPP ? -1 : 0);
      g_pvBiasDir = dir;
      bTxt = (dir > 0) ? "BULLISH  above PP" :
             (dir < 0) ? "BEARISH  below PP" : "NEUTRAL  at PP";
      bClr = (dir > 0) ? g_pvSClr : (dir < 0 ? g_pvRClr : g_pvPPClr);
     }

   string yTxt = "";
   if(hasYest)
     {
      yTxt = StringFormat("Prev D1  H %s  L %s  C %s",
                          DoubleToString(g_pvYestH, _Digits),
                          DoubleToString(g_pvYestL, _Digits),
                          DoubleToString(g_pvYestC, _Digits));
     }

   string rnCap = "Round:";
   string rnFmt = "";
   if(hasRound)
     {
      double step  = SchPvRoundStep();
      double shown = g_pvShowHalf ? step * 0.5 : step;
      rnFmt = DoubleToString(shown, _Digits);
     }

   string closeTxt = "Close chart";
   string qlTxt    = qlOn ? "QuickLot \x2713" : "QuickLot";
   int closeW = (int)MathCeil((StringLen(closeTxt) + 2) * cw) + 10;
   int qlW    = (int)MathCeil((StringLen(qlTxt) + 2) * cw) + 10;
   int btnW   = MathMax(closeW, qlW);
   int rnCapW = (int)MathCeil((StringLen(rnCap) + 1) * cw);
   int rnEdW  = (int)MathCeil((MathMax(StringLen(rnFmt), 7) + 2) * cw) + 8;

   int wRow1 = (hasBias ? (int)MathCeil((StringLen(bTxt) + 1) * cw) : 0) + (hasClose ? btnW + 14 : 0);
   int wRow2 = (hasYest ? (int)MathCeil((StringLen(yTxt) + 1) * cw) : 0) + (hasQl ? btnW + 14 : 0);
   int wRow3 = hasRound ? (rnCapW + 6 + rnEdW) : 0;

   int innerW = MathMax(wRow1, MathMax(wRow2, wRow3));
   int cardW  = innerW + padX * 2 + 4;

   int yCur = y0 + padY;
   int yBias = yCur;
   if(hasBias || hasClose)
      yCur += MathMax(rowH, btnH) + 2;
   int yYest = yCur;
   if(hasYest || hasQl)
      yCur += (hasQl ? MathMax(rowH, btnH) : rowH) + 2;
   int yRound = yCur;
   if(hasRound)
      yCur += btnH + 2;

   int cardH = (yCur - y0) + padY - 2;
   g_pvQlX   = x0;
   g_pvQlY   = y0 + cardH + 6;

   // Dark slate card + left bias accent stripe
   SchSetRect("SCH_PV_BG",  CORNER_LEFT_UPPER, x0, y0, cardW, cardH, SCH_CLR_BG, SCH_CLR_CARD_BD, 1);
   SchSetRect("SCH_PV_ACC", CORNER_LEFT_UPPER, x0, y0, 3, cardH, bClr, bClr, 0);

   int ix = x0 + padX + 3;

   if(hasBias)
      SchSetLabel("SCH_PV_BIAS", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yBias + 2,
                  bTxt, bClr, g_pvFontSize, "Consolas Bold");
   else
      SchHideObj("SCH_PV_BIAS");

   if(hasClose)
      SchSetButton("SCH_PV_CLOSE", CORNER_LEFT_UPPER, x0 + cardW - padX - btnW, yBias,
                   btnW, btnH, closeTxt, SCH_CLR_TEXT, C'74,32,38', C'138,58,66',
                   g_pvFontSize, "Consolas", "Close this chart");
   else
      SchHideObj("SCH_PV_CLOSE");

   if(hasYest)
      SchSetLabel("SCH_PV_YEST", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yYest + (hasQl ? 3 : 0),
                  yTxt, SCH_CLR_MUTED, g_pvFontSize, "Consolas");
   else
      SchHideObj("SCH_PV_YEST");

   if(hasQl)
      SchSetButton("SCH_PV_QL", CORNER_LEFT_UPPER, x0 + cardW - padX - btnW, yYest,
                   btnW, btnH, qlTxt,
                   qlOn ? SCH_CLR_DIM : SCH_CLR_TEXT,
                   qlOn ? SCH_CLR_BTN_BG : C'28,44,68',
                   qlOn ? SCH_CLR_DIV : C'70,118,186',
                   g_pvFontSize, "Consolas",
                   qlOn ? "QuickLot Panel is already attached to this chart"
                        : "Load QuickLot Panel EA on this chart (keeps drawings & indicators)");
   else
      SchHideObj("SCH_PV_QL");

   if(hasRound)
     {
      SchSetLabel("SCH_PV_RN_CAP", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, ix, yRound + 3,
                  rnCap, SCH_CLR_MUTED, g_pvFontSize, "Consolas");
      string edName = "SCH_PV_RN_ED";
      bool edCreated = false;
      if(ObjectFind(0, edName) < 0)
        {
         ObjectCreate(0, edName, OBJ_EDIT, 0, 0, 0);
         ObjectSetInteger(0, edName, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
         ObjectSetInteger(0, edName, OBJPROP_ALIGN,        ALIGN_CENTER);
         ObjectSetInteger(0, edName, OBJPROP_FONTSIZE,     g_pvFontSize);
         ObjectSetString(0,  edName, OBJPROP_FONT,         "Consolas");
         ObjectSetInteger(0, edName, OBJPROP_COLOR,        SCH_CLR_TEXT);
         ObjectSetInteger(0, edName, OBJPROP_BGCOLOR,      SCH_CLR_BTN_BG);
         ObjectSetInteger(0, edName, OBJPROP_BORDER_COLOR, SCH_CLR_BTN_BD);
         ObjectSetInteger(0, edName, OBJPROP_SELECTABLE,   false);
         ObjectSetInteger(0, edName, OBJPROP_HIDDEN,       true);
         ObjectSetInteger(0, edName, OBJPROP_ZORDER,       10);
         edCreated = true;
        }
      ObjectSetInteger(0, edName, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, edName, OBJPROP_XDISTANCE,  ix + rnCapW + 6);
      ObjectSetInteger(0, edName, OBJPROP_YDISTANCE,  yRound);
      ObjectSetInteger(0, edName, OBJPROP_XSIZE,      rnEdW);
      ObjectSetInteger(0, edName, OBJPROP_YSIZE,      btnH);
      ObjectSetString(0,  edName, OBJPROP_TOOLTIP,
                      g_pvRoundDist > 0.0
                      ? "Overridden by input InpRoundDist (set InpRoundDist = 0 to edit here)"
                      : "Distance between round-number lines (0 = auto)");
      if((edCreated || syncRoundBox) && ObjectGetString(0, edName, OBJPROP_TEXT) != rnFmt)
         ObjectSetString(0, edName, OBJPROP_TEXT, rnFmt);
     }
   else
     {
      SchHideObj("SCH_PV_RN_CAP");
      SchHideObj("SCH_PV_RN_ED");
     }
  }

//+------------------------------------------------------------------+
bool SchPvDrawRoundNumbers(const bool force)
  {
   if(!g_pvShowRound)
     {
      if(g_pvRnCount > 0)
        {
         for(int i = 0; i < SCH_PV_MAX_RN; i++)
           {
            SchHideObj("SCH_PV_RNL_" + IntegerToString(i));
            SchHideObj("SCH_PV_RNT_" + IntegerToString(i));
           }
         g_pvRnCount = 0;
         return(true);
        }
      return(false);
     }

   double pMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double pMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   if(pMax <= pMin)
      return(false);

   if(!force && MathAbs(pMin - g_pvLastPMin) < _Point * 2.0 &&
      MathAbs(pMax - g_pvLastPMax) < _Point * 2.0)
      return(false);

   g_pvLastPMin = pMin;
   g_pvLastPMax = pMax;

   double fullStep = SchPvRoundStep();
   if(fullStep <= 0.0)
      return(false);
   double step = g_pvShowHalf ? fullStep * 0.5 : fullStep;

   long lo = (long)MathFloor(pMin / step);
   long hi = (long)MathCeil(pMax / step);
   if(hi - lo > SCH_PV_MAX_RN)
     {
      long mid = (lo + hi) / 2;
      lo = mid - SCH_PV_MAX_RN / 2;
      hi = lo + SCH_PV_MAX_RN - 1;
     }

   int bars = iBars(_Symbol, _Period);
   if(bars <= 0)
      return(false);
   datetime tLeft  = iTime(_Symbol, _Period, MathMin(bars - 1, 200));
   datetime tRight = iTime(_Symbol, _Period, 0) + (datetime)(PeriodSeconds(_Period) * 4);
   if(tLeft <= 0) tLeft = iTime(_Symbol, _Period, 0);
   if(tLeft <= 0) return(false);

   int slot = 0;
   for(long idx = lo; idx <= hi && slot < SCH_PV_MAX_RN; idx++)
     {
      double price = NormalizeDouble(idx * step, _Digits);
      bool is00 = (!g_pvShowHalf || (idx % 2 == 0));
      color clr = is00 ? g_pvRn00Clr : g_pvRn50Clr;
      ENUM_LINE_STYLE sty = is00 ? g_pvRn00Style : g_pvRn50Style;

      string lName = "SCH_PV_RNL_" + IntegerToString(slot);
      string tName = "SCH_PV_RNT_" + IntegerToString(slot);
      SchSetTrend(lName, tLeft, price, tRight, price, clr, sty, 1, true);
      if(g_pvShowRnLbl)
         SchSetText(tName, tRight, price, " " + DoubleToString(price, _Digits),
                    clr, g_pvFontSize, ANCHOR_LEFT);
      else
         SchHideObj(tName);
      slot++;
     }

   for(int i = slot; i < SCH_PV_MAX_RN; i++)
     {
      SchHideObj("SCH_PV_RNL_" + IntegerToString(i));
      SchHideObj("SCH_PV_RNT_" + IntegerToString(i));
     }
   g_pvRnCount = slot;
   return(true);
  }

//+------------------------------------------------------------------+
bool SchPvUpdate(const bool force = false)
  {
   datetime curD1  = iTime(_Symbol, PERIOD_D1, 0);
   datetime curBar = iTime(_Symbol, _Period, 0);
   if(curD1 <= 0)
      return(false);

   bool dirty = false;

   // Only copy D1 history on boot or when a new D1 candle actually starts
   if(force || curD1 != g_pvLastD1)
     {
      MqlRates d1[];
      ArraySetAsSeries(d1, true);
      int days = (g_pvView == SCH_VIEW_TODAY) ? 1 : g_pvDays;
      if(CopyRates(_Symbol, PERIOD_D1, 0, days + 1, d1) < days + 1)
         return(false);

      g_pvLastD1 = d1[0].time;
      g_pvYestH  = d1[1].high;
      g_pvYestL  = d1[1].low;
      g_pvYestC  = d1[1].close;

      for(int d = 0; d < SCH_PV_MAX_DAYS; d++)
        {
         if(d >= days)
           {
            for(int k = 0; k < 7; k++)
              {
               SchHideObj(StringFormat("SCH_PV_D%d_L%d", d, k));
               SchHideObj(StringFormat("SCH_PV_D%d_T%d", d, k));
              }
            continue;
           }

         double lv[];
         SchPvCalcLevels(d1[d + 1].high, d1[d + 1].low, d1[d + 1].close, lv);
         if(d == 0)
            g_pvTodayPP = lv[3];

         datetime t1 = d1[d].time;
         datetime anchor = (curBar > 0) ? curBar : d1[0].time;
         datetime t2 = (d == 0) ? (anchor + (datetime)(PeriodSeconds(_Period) * 3)) : d1[d - 1].time;
         bool ray    = (d == 0);

         for(int k = 0; k < 7; k++)
           {
            string lName = StringFormat("SCH_PV_D%d_L%d", d, k);
            string tName = StringFormat("SCH_PV_D%d_T%d", d, k);
            if(!g_pvShowL3 && (k == 0 || k == 6))
              {
               SchHideObj(lName);
               SchHideObj(tName);
               continue;
              }
            int w = (k == 3) ? g_pvPPWidth : g_pvLvlWidth;
            ENUM_LINE_STYLE s = (k == 3) ? STYLE_SOLID : g_pvLvlStyle;
            color c = SchPvColor(k);
            double px = NormalizeDouble(lv[k], _Digits);
            SchSetTrend(lName, t1, px, t2, px, c, s, w, ray);

            if(g_pvShowLabels && d == 0)
              {
               string txt = g_pvShowPrices ?
                            StringFormat(" %s %s", SCH_PV_NAMES[k], DoubleToString(px, _Digits)) :
                            (" " + SCH_PV_NAMES[k]);
               SchSetText(tName, t2, px, txt, c, g_pvFontSize, ANCHOR_LEFT_LOWER);
              }
            else
               SchHideObj(tName);
           }
        }
      // Yesterday's High (PDH) & Low (PDL) horizontal rays for today
      if(g_pvShowPdhPdl && g_pvYestH > 0.0 && g_pvYestL > 0.0)
        {
         datetime t1 = d1[0].time;
         datetime anchor = (curBar > 0) ? curBar : d1[0].time;
         datetime t2 = anchor + (datetime)(PeriodSeconds(_Period) * 3);
         double pdhPx = NormalizeDouble(g_pvYestH, _Digits);
         double pdlPx = NormalizeDouble(g_pvYestL, _Digits);
         SchSetTrend("SCH_PV_PDH_L", t1, pdhPx, t2, pdhPx, g_pvPdhPdlClr, STYLE_DASHDOT, 1, true);
         SchSetTrend("SCH_PV_PDL_L", t1, pdlPx, t2, pdlPx, g_pvPdhPdlClr, STYLE_DASHDOT, 1, true);
         if(g_pvShowLabels)
           {
            string hTxt = g_pvShowPrices ? StringFormat(" PDH %s", DoubleToString(pdhPx, _Digits)) : " PDH";
            string lTxt = g_pvShowPrices ? StringFormat(" PDL %s", DoubleToString(pdlPx, _Digits)) : " PDL";
            SchSetText("SCH_PV_PDH_T", t2, pdhPx, hTxt, g_pvPdhPdlClr, g_pvFontSize, ANCHOR_LEFT_LOWER);
            SchSetText("SCH_PV_PDL_T", t2, pdlPx, lTxt, g_pvPdhPdlClr, g_pvFontSize, ANCHOR_LEFT_LOWER);
           }
         else
           {
            SchHideObj("SCH_PV_PDH_T");
            SchHideObj("SCH_PV_PDL_T");
           }
        }
      else
        {
         SchHideObj("SCH_PV_PDH_L");
         SchHideObj("SCH_PV_PDH_T");
         SchHideObj("SCH_PV_PDL_L");
         SchHideObj("SCH_PV_PDL_T");
        }

      g_pvLastBar = curBar;
      SchPvDrawTopLeftUI(force);
      dirty = true;
     }
   else if(curBar != g_pvLastBar && curBar > 0)
     {
      // Move today's label anchor smoothly on new bar
      g_pvLastBar = curBar;
      datetime t2 = curBar + (datetime)(PeriodSeconds(_Period) * 3);
      for(int k = 0; k < 7; k++)
        {
         string tName = StringFormat("SCH_PV_D0_T%d", k);
         if(ObjectFind(0, tName) >= 0 &&
            ObjectGetInteger(0, tName, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
           {
            double px = ObjectGetDouble(0, tName, OBJPROP_PRICE, 0);
            ObjectMove(0, tName, 0, t2, px);
           }
        }
      string pdNames[2] = {"SCH_PV_PDH_T", "SCH_PV_PDL_T"};
      for(int k = 0; k < 2; k++)
        {
         if(ObjectFind(0, pdNames[k]) >= 0 &&
            ObjectGetInteger(0, pdNames[k], OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
           {
            double px = ObjectGetDouble(0, pdNames[k], OBJPROP_PRICE, 0);
            ObjectMove(0, pdNames[k], 0, t2, px);
           }
        }
      dirty = true;
     }

   // Update bias text only if price crossed PP (fallback to close when Bid == 0 on weekends)
   if(g_pvShowBias && g_pvTodayPP > 0.0)
     {
      double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if(px <= 0.0) px = iClose(_Symbol, _Period, 0);
      int dir = (px > g_pvTodayPP) ? 1 : (px < g_pvTodayPP ? -1 : 0);
      if(dir != g_pvBiasDir)
        {
         SchPvDrawTopLeftUI();
         dirty = true;
        }
     }

   // Update QuickLot button state if EA was attached or removed externally
   if(g_pvShowQl && SchQlIsAttached() != g_pvQlOn)
     {
      SchPvDrawTopLeftUI(false);
      dirty = true;
     }

   if(SchPvDrawRoundNumbers(force))
      dirty = true;

   return(dirty);
  }

//+------------------------------------------------------------------+
bool SchPvOnEvent(const int id, const string &sparam)
  {
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_CLOSE")
     {
      ObjectSetInteger(0, "SCH_PV_CLOSE", OBJPROP_STATE, false);
      ChartClose(0);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_CLICK && sparam == "SCH_PV_QL")
     {
      ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_STATE, false);
      if(SchQlIsAttached())
         return(true);
      SchQlAttach(g_pvQlX, g_pvQlY);
      return(true);
     }
   if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == "SCH_PV_RN_ED")
     {
      if(g_pvRoundDist > 0.0)
        {
         Print("SesChart: InpRoundDist override is active; set InpRoundDist = 0 to save a custom round step.");
         SchPvDrawTopLeftUI(true);
         return(true);
        }
      string txt = ObjectGetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT);
      StringTrimLeft(txt);
      StringTrimRight(txt);
      double v = StringToDouble(txt);
      if(v >= 0.0)
        {
         SchPvSaveUserDist(v);
         SchPvDrawTopLeftUI(true);
         SchPvDrawRoundNumbers(true);
         return(true);
        }
     }
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      return(SchPvDrawRoundNumbers(false));
     }
   return(false);
  }

#endif // __SESCHART_PIVOTS_MQH__
