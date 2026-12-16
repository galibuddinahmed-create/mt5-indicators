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
#define SCH_PV_DIST_FILE "DailyPivots\\distances.txt"

// Config
ENUM_SCH_PIVOT_MODE g_pvMode        = SCH_PIVOT_FIBONACCI;
ENUM_SCH_PIVOT_VIEW g_pvView        = SCH_VIEW_TODAY;
int                 g_pvDays        = 5;
bool                g_pvShowL3      = true;
bool                g_pvShowLabels  = true;
bool                g_pvShowPrices  = true;
bool                g_pvShowBias    = true;
bool                g_pvShowYest    = true;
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

const string SCH_PV_NAMES[7] = {"S3","S2","S1","PP","R1","R2","R3"};

//+------------------------------------------------------------------+
void SchPvInit(const ENUM_SCH_PIVOT_MODE mode, const ENUM_SCH_PIVOT_VIEW view,
               const int days, const bool showL3, const bool showLbl,
               const bool showPx, const bool showBias, const bool showYest,
               const int fontSz, const color ppClr, const color rClr,
               const color sClr, const bool showRound, const bool showHalf,
               const double rnDist, const bool showRnBox, const bool showClose)
  {
   g_pvMode       = mode;
   g_pvView       = view;
   g_pvDays       = MathMax(1, MathMin(SCH_PV_MAX_DAYS, days));
   g_pvShowL3     = showL3;
   g_pvShowLabels = showLbl;
   g_pvShowPrices = showPx;
   g_pvShowBias   = showBias;
   g_pvShowYest   = showYest;
   g_pvFontSize   = fontSz;
   g_pvPPClr      = ppClr;
   g_pvRClr       = rClr;
   g_pvSClr       = sClr;
   g_pvShowRound  = showRound;
   g_pvShowHalf   = showHalf;
   g_pvRoundDist  = rnDist;
   g_pvShowRnBox  = showRnBox;
   g_pvShowClose  = showClose;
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
   int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_TXT | FILE_COMMON | FILE_ANSI);
   if(h == INVALID_HANDLE)
      return;
   string key = _Symbol;
   StringToUpper(key);
   while(!FileIsEnding(h))
     {
      string line = FileReadString(h);
      StringTrimLeft(line);
      StringTrimRight(line);
      int eq = StringFind(line, "=");
      if(eq <= 0) continue;
      string k = StringSubstr(line, 0, eq);
      StringTrimRight(k);
      StringToUpper(k);
      if(k == key)
        {
         double v = StringToDouble(StringSubstr(line, eq + 1));
         if(v > 0.0) g_pvUserDist = v;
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

   int h = FileOpen(SCH_PV_DIST_FILE, FILE_READ | FILE_TXT | FILE_COMMON | FILE_ANSI);
   if(h != INVALID_HANDLE)
     {
      while(!FileIsEnding(h))
        {
         string line = FileReadString(h);
         StringTrimLeft(line);
         StringTrimRight(line);
         int eq = StringFind(line, "=");
         if(eq <= 0) continue;
         string k = StringSubstr(line, 0, eq);
         StringTrimRight(k);
         StringToUpper(k);
         double v = StringToDouble(StringSubstr(line, eq + 1));
         if(v > 0.0)
           {
            ArrayResize(keys, n + 1);
            ArrayResize(vals, n + 1);
            keys[n] = k;
            vals[n] = v;
            n++;
           }
        }
      FileClose(h);
     }

   string myKey = _Symbol;
   StringToUpper(myKey);
   bool found = false;
   for(int i = 0; i < n; i++)
     {
      if(keys[i] == myKey)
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
      keys[n] = myKey;
      vals[n] = dist;
      n++;
     }

   int hw = FileOpen(SCH_PV_DIST_FILE, FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI);
   if(hw == INVALID_HANDLE)
      return(false);
   for(int i = 0; i < n; i++)
     {
      if(vals[i] > 0.0)
         FileWriteString(hw, keys[i] + "=" + DoubleToString(vals[i], 6) + "\r\n");
     }
   FileClose(hw);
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
void SchPvDrawTopLeftUI()
  {
   int x = 10;
   int y = 22;

   if(g_pvShowBias && g_pvTodayPP > 0.0)
     {
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      int dir = (bid > g_pvTodayPP) ? 1 : (bid < g_pvTodayPP ? -1 : 0);
      g_pvBiasDir = dir;
      string bTxt = (dir > 0) ? "Daily Bias: BULLISH (above PP)" :
                    (dir < 0) ? "Daily Bias: BEARISH (below PP)" : "Daily Bias: AT PP";
      color bClr = (dir > 0) ? g_pvSClr : (dir < 0 ? g_pvRClr : g_pvPPClr);
      SchSetLabel("SCH_PV_BIAS", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, x, y,
                  bTxt, bClr, g_pvFontSize, "Consolas Bold");
      y += 16;

      if(g_pvShowYest && g_pvYestH > 0.0)
        {
         string yTxt = StringFormat("Prev D1  H %s  L %s  C %s",
                                    DoubleToString(g_pvYestH, _Digits),
                                    DoubleToString(g_pvYestL, _Digits),
                                    DoubleToString(g_pvYestC, _Digits));
         SchSetLabel("SCH_PV_YEST", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, x, y,
                     yTxt, SCH_CLR_MUTED, g_pvFontSize, "Consolas");
         y += 16;
        }
      else
         SchHideObj("SCH_PV_YEST");
     }
   else
     {
      SchHideObj("SCH_PV_BIAS");
      SchHideObj("SCH_PV_YEST");
     }

   if(g_pvShowRound && g_pvShowRnBox)
     {
      double step = SchPvRoundStep();
      double shown = g_pvShowHalf ? step * 0.5 : step;
      SchSetLabel("SCH_PV_RN_CAP", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER, x, y + 3,
                  "Round:", SCH_CLR_MUTED, g_pvFontSize, "Consolas");
      string edName = "SCH_PV_RN_ED";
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
        }
      ObjectSetInteger(0, edName, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, edName, OBJPROP_XDISTANCE,  x + 48);
      ObjectSetInteger(0, edName, OBJPROP_YDISTANCE,  y);
      ObjectSetInteger(0, edName, OBJPROP_XSIZE,      66);
      ObjectSetInteger(0, edName, OBJPROP_YSIZE,      18);
      string fmt = DoubleToString(shown, _Digits);
      if(ObjectGetString(0, edName, OBJPROP_TEXT) != fmt)
         ObjectSetString(0, edName, OBJPROP_TEXT, fmt);

      if(g_pvShowClose)
        {
         SchSetButton("SCH_PV_CLOSE", CORNER_LEFT_UPPER, x + 120, y, 78, 18,
                      "Close chart", SCH_CLR_TEXT, C'78,34,40', C'140,60,68',
                      g_pvFontSize, "Consolas", "Close this chart");
        }
      else
         SchHideObj("SCH_PV_CLOSE");
     }
   else
     {
      SchHideObj("SCH_PV_RN_CAP");
      SchHideObj("SCH_PV_RN_ED");
      if(g_pvShowClose)
        {
         SchSetButton("SCH_PV_CLOSE", CORNER_LEFT_UPPER, x, y, 78, 18,
                      "Close chart", SCH_CLR_TEXT, C'78,34,40', C'140,60,68',
                      g_pvFontSize, "Consolas", "Close this chart");
        }
      else
         SchHideObj("SCH_PV_CLOSE");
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

   datetime tLeft  = iTime(_Symbol, _Period, MathMin(iBars(_Symbol, _Period) - 1, 200));
   datetime tRight = iTime(_Symbol, _Period, 0) + (datetime)(PeriodSeconds(_Period) * 4);
   if(tLeft <= 0) tLeft = iTime(_Symbol, _Period, 0);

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
   MqlRates d1[];
   ArraySetAsSeries(d1, true);
   int days = (g_pvView == SCH_VIEW_TODAY) ? 1 : g_pvDays;
   if(CopyRates(_Symbol, PERIOD_D1, 0, days + 1, d1) < days + 1)
      return(false);

   datetime curD1  = d1[0].time;
   datetime curBar = iTime(_Symbol, _Period, 0);
   bool dirty = false;

   if(force || curD1 != g_pvLastD1)
     {
      g_pvLastD1 = curD1;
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
         datetime t2 = (d == 0) ? (curBar + (datetime)(PeriodSeconds(_Period) * 3)) : d1[d - 1].time;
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
      g_pvLastBar = curBar;
      SchPvDrawTopLeftUI();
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
      dirty = true;
     }

   // Update bias text only if price crossed PP
   if(g_pvShowBias && g_pvTodayPP > 0.0)
     {
      double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      int dir = (bid > g_pvTodayPP) ? 1 : (bid < g_pvTodayPP ? -1 : 0);
      if(dir != g_pvBiasDir)
        {
         SchPvDrawTopLeftUI();
         dirty = true;
        }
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
   if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == "SCH_PV_RN_ED")
     {
      string txt = ObjectGetString(0, "SCH_PV_RN_ED", OBJPROP_TEXT);
      StringTrimLeft(txt);
      StringTrimRight(txt);
      double v = StringToDouble(txt);
      if(v >= 0.0)
        {
         SchPvSaveUserDist(v);
         SchPvDrawTopLeftUI();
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
