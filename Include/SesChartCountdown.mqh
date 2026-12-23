//+------------------------------------------------------------------+
//|                                          SesChart/Countdown.mqh  |
//|  Candle close countdown (next to live candle + header string).   |
//|  Single pooled OBJ_LABEL; returns dirty=true only on change.     |
//+------------------------------------------------------------------+
#ifndef __SESCHART_COUNTDOWN_MQH__
#define __SESCHART_COUNTDOWN_MQH__

#include <SesChartCore.mqh>

#define SCH_CD_OBJ "SCH_CD_LBL"

string g_cdText    = "--:--";
color  g_cdColor   = clrSilver;
int    g_cdLastX   = -9999;
int    g_cdLastY   = -9999;
bool   g_cdShowBar = true;
int    g_cdOffset  = 25;
int    g_cdWarnSec = 30;
int    g_cdFontSz  = 10;
color  g_cdNormClr = clrSilver;
color  g_cdWarnClr = clrOrangeRed;

//+------------------------------------------------------------------+
void SchCdInit(const bool showNextToCandle, const int candleOffset,
               const int warnSec, const int fontSize,
               const color normClr, const color warnClr)
  {
   g_cdShowBar = showNextToCandle;
   g_cdOffset  = candleOffset;
   g_cdWarnSec = warnSec;
   g_cdFontSz  = fontSize;
   g_cdNormClr = normClr;
   g_cdWarnClr = warnClr;
   g_cdText    = "--:--";
   g_cdColor   = normClr;
   g_cdLastX   = -9999;
   g_cdLastY   = -9999;
  }

//+------------------------------------------------------------------+
string SchCdText()  { return(g_cdText);  }
color  SchCdColor() { return(g_cdColor); }

//+------------------------------------------------------------------+
bool SchCdUpdate()
  {
   datetime barOpen = iTime(_Symbol, _Period, 0);
   int      pSec    = PeriodSeconds(_Period);
   string   newTxt  = "--:--";
   color    newClr  = g_cdNormClr;

   if(barOpen > 0 && pSec > 0)
     {
      datetime now = TimeCurrent();
      long rem = (long)(barOpen + pSec) - (long)now;
      if(rem < 0)
         rem = 0;

      int hrs  = (int)(rem / 3600);
      int mins = (int)((rem % 3600) / 60);
      int secs = (int)(rem % 60);

      if(hrs > 0)
         newTxt = StringFormat("%02d:%02d:%02d", hrs, mins, secs);
      else
         newTxt = StringFormat("%02d:%02d", mins, secs);

      if(g_cdWarnSec > 0 && rem <= g_cdWarnSec)
         newClr = g_cdWarnClr;
     }

   bool dirty = (newTxt != g_cdText || newClr != g_cdColor);
   g_cdText  = newTxt;
   g_cdColor = newClr;

   if(!g_cdShowBar)
     {
      if(ObjectFind(0, SCH_CD_OBJ) >= 0 &&
         ObjectGetInteger(0, SCH_CD_OBJ, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
        {
         SchHideObj(SCH_CD_OBJ);
         return(true);
        }
      return(dirty);
     }

   double price = iClose(_Symbol, _Period, 0);
   int x = 0, y = 0;
   if(barOpen <= 0 || price <= 0.0 || !ChartTimePriceToXY(0, 0, barOpen, price, x, y))
     {
      bool wasVisible = (ObjectFind(0, SCH_CD_OBJ) >= 0 &&
                         ObjectGetInteger(0, SCH_CD_OBJ, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS);
      SchHideObj(SCH_CD_OBJ);
      g_cdLastX = -9999;
      g_cdLastY = -9999;
      return(dirty || wasVisible);
     }

   double cw = 7.0;
   int    lh = 14;
   SchMeasureFont(g_cdFontSz, cw, lh);
   int txtW = (int)MathCeil(StringLen(g_cdText) * cw) + 12;

   x += g_cdOffset;
   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int chartH = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   if(x > chartW - txtW) x = chartW - txtW;
   if(x < 10)            x = 10;
   if(y < 14)            y = 14;
   if(y > chartH - 18)   y = chartH - 18;

   if(!dirty && x == g_cdLastX && y == g_cdLastY && ObjectFind(0, SCH_CD_OBJ) >= 0 &&
      ObjectGetInteger(0, SCH_CD_OBJ, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
      return(false);

   g_cdLastX = x;
   g_cdLastY = y;
   SchSetLabel(SCH_CD_OBJ, CORNER_LEFT_UPPER, ANCHOR_LEFT, x, y,
               g_cdText, g_cdColor, g_cdFontSz, "Consolas");
   return(true);
  }

#endif // __SESCHART_COUNTDOWN_MQH__
