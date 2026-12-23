//+------------------------------------------------------------------+
//|                                          SesChart/Countdown.mqh  |
//|  Candle close countdown (header string + optional bar label).    |
//|  Smart redraw throttling outside warning window cuts idle CPU.   |
//+------------------------------------------------------------------+
#ifndef __SESCHART_COUNTDOWN_MQH__
#define __SESCHART_COUNTDOWN_MQH__

#include <SesChartCore.mqh>

#define SCH_CD_OBJ "SCH_CD_LBL"

string   g_cdText     = "--:--";
color    g_cdColor    = clrSilver;
int      g_cdLastX    = -9999;
int      g_cdLastY    = -9999;
bool     g_cdShowBar  = true;
int      g_cdOffset   = 25;
int      g_cdWarnSec  = 30;
int      g_cdFontSz   = 10;
color    g_cdNormClr  = clrSilver;
color    g_cdWarnClr  = clrOrangeRed;
long     g_cdLastRem      = -1;
datetime g_cdLastBar      = 0;
datetime g_cdLastPollBar  = 0;
int      g_cdLastW        = 0;
int      g_cdLastH        = 0;
double   g_cdLastPMin     = 0.0;
double   g_cdLastPMax     = 0.0;
int      g_cdLastFirstVis = -1;
bool     g_cdObjShown     = false;

//+------------------------------------------------------------------+
void SchCdInit(const bool showNextToCandle, const int candleOffset,
               const int warnSec, const int fontSize,
               const color normClr, const color warnClr)
  {
   g_cdShowBar      = showNextToCandle;
   g_cdOffset       = candleOffset;
   g_cdWarnSec      = warnSec;
   g_cdFontSz       = fontSize;
   g_cdNormClr      = normClr;
   g_cdWarnClr      = warnClr;
   g_cdText         = "--:--";
   g_cdColor        = normClr;
   g_cdLastX        = -9999;
   g_cdLastY        = -9999;
   g_cdLastRem      = -1;
   g_cdLastBar      = 0;
   g_cdLastPollBar  = 0;
   g_cdLastW        = 0;
   g_cdLastH        = 0;
   g_cdLastPMin     = 0.0;
   g_cdLastPMax     = 0.0;
   g_cdLastFirstVis = -1;
   g_cdObjShown     = false;
  }

//+------------------------------------------------------------------+
string SchCdText()  { return(g_cdText);  }
color  SchCdColor() { return(g_cdColor); }

//+------------------------------------------------------------------+
//| Returns true only when the chart needs a repaint (throttled to   |
//| 5 s steps when rem > warnSec so idle charts stop forcing 1 Hz    |
//| full repaints; 1 s cadence inside the warning window).           |
//+------------------------------------------------------------------+
bool SchCdUpdate(const datetime barOpenIn = 0, const int chartWIn = 0, const int chartHIn = 0, const bool force = false)
  {
   datetime barOpen = (barOpenIn > 0) ? barOpenIn : iTime(_Symbol, _Period, 0);
   int      pSec    = PeriodSeconds(_Period);
   string   newTxt  = "--:--";
   color    newClr  = g_cdNormClr;
   long     rem     = -1;
   bool     inWarn  = false;

   if(barOpen > 0 && pSec > 0)
     {
      datetime now = TimeTradeServer();
      rem = (long)(barOpen + pSec) - (long)now;
      if(rem < 0)
         rem = 0;

      // Throttle display string updates on idle charts when plenty of time remains
      inWarn = (g_cdWarnSec > 0 && rem <= g_cdWarnSec);
      if(!force && !inWarn && barOpen == g_cdLastBar && g_cdLastRem >= 0 && MathAbs(g_cdLastRem - rem) < 5 && rem >= 5)
        {
         newTxt = g_cdText;
         newClr = g_cdColor;
        }
      else
        {
         int hrs  = (int)(rem / 3600);
         int mins = (int)((rem % 3600) / 60);
         int secs = (int)(rem % 60);
         if(hrs > 0)
            newTxt = StringFormat("%02d:%02d:%02d", hrs, mins, secs);
         else
            newTxt = StringFormat("%02d:%02d", mins, secs);
         if(inWarn)
            newClr = g_cdWarnClr;
         g_cdLastRem = rem;
         g_cdLastBar = barOpen;
        }
     }

   bool textDirty = (newTxt != g_cdText || newClr != g_cdColor);
   g_cdText  = newTxt;
   g_cdColor = newClr;

   if(!g_cdShowBar)
     {
      if(g_cdObjShown)
        {
         SchHideObj(SCH_CD_OBJ);
         g_cdObjShown = false;
         g_cdLastX    = -9999;
         g_cdLastY    = -9999;
         return(true);
        }
      // Header countdown is drawn by SchPnUpdate(), so don't force a redraw here
      return(false);
     }

   int    chartW   = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int    chartH   = (chartHIn > 0) ? chartHIn : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double pMin     = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double pMax     = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   int    firstVis = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   bool   viewChg  = (barOpen != g_cdLastPollBar || chartW != g_cdLastW || chartH != g_cdLastH ||
                      firstVis != g_cdLastFirstVis ||
                      MathAbs(pMin - g_cdLastPMin) > _Point * 0.5 ||
                      MathAbs(pMax - g_cdLastPMax) > _Point * 0.5);

   // Outside active warning window (rem > 0), skip iClose + ChartTimePriceToXY on idle ticks
   bool pollFast = (g_cdWarnSec > 0 && rem > 0 && rem <= g_cdWarnSec);
   if(!force && !pollFast && !textDirty && !viewChg && g_cdObjShown)
      return(false);

   g_cdLastPollBar  = barOpen;
   g_cdLastW        = chartW;
   g_cdLastH        = chartH;
   g_cdLastPMin     = pMin;
   g_cdLastPMax     = pMax;
   g_cdLastFirstVis = firstVis;

   double price = iClose(_Symbol, _Period, 0);
   int x = 0, y = 0;
   if(barOpen <= 0 || price <= 0.0 || !ChartTimePriceToXY(0, 0, barOpen, price, x, y))
     {
      bool wasShown = g_cdObjShown;
      if(wasShown)
         SchHideObj(SCH_CD_OBJ);
      g_cdObjShown = false;
      g_cdLastX    = -9999;
      g_cdLastY    = -9999;
      return(wasShown);
     }

   double cw = 7.0;
   int    lh = 14;
   SchMeasureFont(g_cdFontSz, cw, lh);
   int txtW = (int)MathCeil(StringLen(g_cdText) * cw) + 12;

   x += g_cdOffset;
   if(x > chartW - txtW)   x = chartW - txtW;
   if(x < 10)              x = 10;
   if(y < 14)              y = 14;
   if(y > chartH - lh - 6) y = chartH - lh - 6;

   bool moved = (pollFast ? (x != g_cdLastX || y != g_cdLastY)
                          : (x != g_cdLastX || MathAbs(y - g_cdLastY) >= 2));
   if(!force && !textDirty && !moved && g_cdObjShown)
      return(false);

   // Fast path when only text/color changed at the same position
   if(!force && g_cdObjShown && !moved)
     {
      ObjectSetInteger(0, SCH_CD_OBJ, OBJPROP_COLOR, g_cdColor);
      ObjectSetString(0,  SCH_CD_OBJ, OBJPROP_TEXT,  g_cdText);
      return(true);
     }

   g_cdLastX    = x;
   g_cdLastY    = y;
   g_cdObjShown = true;
   SchSetLabel(SCH_CD_OBJ, CORNER_LEFT_UPPER, ANCHOR_LEFT, x, y,
               g_cdText, g_cdColor, g_cdFontSz, "Consolas", "\n", true);
   return(true);
  }

#endif // __SESCHART_COUNTDOWN_MQH__