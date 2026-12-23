//+------------------------------------------------------------------+
//|                                          SesChart/Countdown.mqh  |
//|  Candle close countdown (header string + optional bar label).    |
//|  5 s throttle outside warning window cuts idle CPU & Y-polling.  |
//+------------------------------------------------------------------+
#ifndef __SESCHART_COUNTDOWN_MQH__
#define __SESCHART_COUNTDOWN_MQH__

#include <SesChartCore.mqh>

#define SCH_CD_OBJ "SCH_CD_LBL"

string   g_cdText       = "--:--";
color    g_cdColor      = clrSilver;
int      g_cdLastX      = -9999;
int      g_cdLastY      = -9999;
bool     g_cdShowBar    = true;
int      g_cdOffset     = 25;
int      g_cdWarnSec    = 30;
int      g_cdFontSz     = 10;
color    g_cdNormClr    = clrSilver;
color    g_cdWarnClr    = clrOrangeRed;
long     g_cdRawRem       = -9999;
long     g_cdLastRawRem   = -9999;
ulong    g_cdRawRemAtMs   = 0;
long     g_cdRem          = -1;
long     g_cdLastRem      = -1;
datetime g_cdLastBar      = 0;
long     g_cdLastPosRem   = -1;
datetime g_cdLastPosBar   = 0;
int      g_cdLastChartW   = 0;
int      g_cdLastChartH   = 0;
double   g_cdLastPMin     = 0.0;
double   g_cdLastPMax     = 0.0;
int      g_cdLastFirstVis = -1;
bool     g_cdObjShown     = false;

// Optional card avoid rects (set by panel/pivots layout)
int      g_cdTlR        = -1;
int      g_cdTlB        = -1;
int      g_cdTrL        = -1;
int      g_cdTrB        = -1;
bool     g_cdRectsDirty = false;

//+------------------------------------------------------------------+
void SchCdInit(const bool showNextToCandle, const int candleOffset,
               const int warnSec, const int fontSize,
               const color normClr, const color warnClr)
  {
   g_cdShowBar    = showNextToCandle;
   g_cdOffset     = candleOffset;
   g_cdWarnSec    = warnSec;
   g_cdFontSz     = fontSize;
   g_cdNormClr    = normClr;
   g_cdWarnClr    = warnClr;
   g_cdText       = "--:--";
   g_cdColor      = normClr;
   g_cdLastX      = -9999;
   g_cdLastY      = -9999;
   g_cdRawRem       = -9999;
   g_cdLastRawRem   = -9999;
   g_cdRawRemAtMs   = 0;
   g_cdRem          = -1;
   g_cdLastRem      = -1;
   g_cdLastBar      = 0;
   g_cdLastPosRem   = -1;
   g_cdLastPosBar   = 0;
   g_cdLastChartW   = 0;
   g_cdLastChartH   = 0;
   g_cdLastPMin     = 0.0;
   g_cdLastPMax     = 0.0;
   g_cdLastFirstVis = -1;
   g_cdObjShown     = false;
   g_cdTlR        = -1;
   g_cdTlB        = -1;
   g_cdTrL        = -1;
   g_cdTrB        = -1;
   g_cdRectsDirty = false;
  }

//+------------------------------------------------------------------+
//| Register top-left and top-right card bounds so floating label    |
//| never parks on top of either card. Pass <=0 to disable a rect.   |
//+------------------------------------------------------------------+
void SchCdSetAvoidRects(const int tlR, const int tlB, const int trL, const int trB)
  {
   if(tlR != g_cdTlR || tlB != g_cdTlB || trL != g_cdTrL || trB != g_cdTrB)
     {
      g_cdTlR        = tlR;
      g_cdTlB        = tlB;
      g_cdTrL        = trL;
      g_cdTrB        = trB;
      g_cdRectsDirty = true;
     }
  }

//+------------------------------------------------------------------+
string SchCdText()  { return(g_cdText);  }
color  SchCdColor() { return(g_cdColor); }

//+------------------------------------------------------------------+
//| True only during final 5 s through 1 s past close when connected |
//| and server time is actively advancing (never stuck on weekends). |
//+------------------------------------------------------------------+
bool SchCdNeedsFastTimer()
  {
   if(g_cdRawRem < -1 || g_cdRawRem > 5)
      return(false);
   if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0)
      return(false);
   if(g_cdRawRemAtMs > 0 && (GetTickCount64() - g_cdRawRemAtMs) > 10000)
      return(false);
   return(true);
  }

//+------------------------------------------------------------------+
//| Update countdown text/color only (lets header paint before       |
//| floating bar positioning on frame 1).                            |
//+------------------------------------------------------------------+
bool SchCdRefreshTime(const datetime barOpenIn, const bool force,
                      long &remOut, bool &inWarnOut, datetime &barOpenOut)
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
      long newRawRem = (long)(barOpen + pSec) - (long)now;
      if(newRawRem != g_cdLastRawRem || g_cdRawRemAtMs == 0)
        {
         g_cdLastRawRem = newRawRem;
         g_cdRawRemAtMs = GetTickCount64();
        }
      g_cdRawRem = newRawRem;
      rem = (g_cdRawRem < 0) ? 0 : g_cdRawRem;
      g_cdRem = rem;
      inWarn  = (g_cdWarnSec > 0 && rem <= g_cdWarnSec);

      if(!force && !inWarn && barOpen == g_cdLastBar && g_cdLastRem >= 0 &&
         MathAbs(g_cdLastRem - rem) < 5 && rem >= 5)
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
   else
     {
      g_cdRawRem     = -9999;
      g_cdLastRawRem = -9999;
      g_cdRawRemAtMs = 0;
      g_cdRem        = -1;
     }

   bool textDirty = (newTxt != g_cdText || newClr != g_cdColor);
   g_cdText   = newTxt;
   g_cdColor  = newClr;
   remOut     = rem;
   inWarnOut  = inWarn;
   barOpenOut = barOpen;
   return(textDirty);
  }

//+------------------------------------------------------------------+
bool SchCdUpdateTime(const datetime barOpenIn = 0, const bool force = false)
  {
   long rem = -1; bool inWarn = false; datetime barOpen = 0;
   return(SchCdRefreshTime(barOpenIn, force, rem, inWarn, barOpen));
  }

//+------------------------------------------------------------------+
//| Returns true only when the chart needs a repaint.                |
//| Throttles both text updates AND iClose/ChartTimePriceToXY        |
//| Y-polling to 5 s cadence outside warnSec to kill 1 Hz idle CPU.  |
//+------------------------------------------------------------------+
bool SchCdUpdate(const datetime barOpenIn = 0, const int chartWIn = 0,
                 const int chartHIn = 0, const bool force = false)
  {
   long rem = -1;
   bool inWarn = false;
   datetime barOpen = 0;
   bool textDirty = SchCdRefreshTime(barOpenIn, force, rem, inWarn, barOpen);

   if(!g_cdShowBar)
     {
      g_cdRectsDirty = false;
      if(g_cdObjShown)
        {
         SchHideObj(SCH_CD_OBJ);
         g_cdObjShown   = false;
         g_cdLastX      = -9999;
         g_cdLastY      = -9999;
         g_cdLastPosRem = -1;
         g_cdLastPosBar = 0;
         return(true);
        }
      // Header countdown is drawn by SchPnUpdate(), so don't force a redraw here
      return(false);
     }

   int chartW = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   int chartH = (chartHIn > 0) ? chartHIn : (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double curPMin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   double curPMax = ChartGetDouble(0, CHART_PRICE_MAX, 0);
   int curFirstVis = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR, 0);
   bool viewChanged = (chartW != g_cdLastChartW || chartH != g_cdLastChartH ||
                       curFirstVis != g_cdLastFirstVis ||
                       MathAbs(curPMin - g_cdLastPMin) > _Point * 0.5 ||
                       MathAbs(curPMax - g_cdLastPMax) > _Point * 0.5);

   // Freeze iClose + ChartTimePriceToXY Y-polling to 5 s cadence outside warnSec (unless view moved)
   if(!force && !inWarn && !textDirty && !g_cdRectsDirty && !viewChanged && g_cdObjShown &&
      barOpen == g_cdLastPosBar &&
      g_cdLastPosRem >= 0 && rem >= 5 && MathAbs(g_cdLastPosRem - rem) < 5)
      return(false);

   double price = iClose(_Symbol, _Period, 0);
   int x = 0, y = 0;
   if(barOpen <= 0 || price <= 0.0 || !ChartTimePriceToXY(0, 0, barOpen, price, x, y))
     {
      bool wasShown = g_cdObjShown;
      if(wasShown)
         SchHideObj(SCH_CD_OBJ);
      g_cdObjShown   = false;
      g_cdLastX      = -9999;
      g_cdLastY      = -9999;
      g_cdLastPosRem = -1;
      g_cdLastPosBar = 0;
      g_cdRectsDirty = false;
      return(wasShown);
     }

   g_cdLastPosRem   = rem;
   g_cdLastPosBar   = barOpen;
   g_cdLastChartW   = chartW;
   g_cdLastChartH   = chartH;
   g_cdLastPMin     = curPMin;
   g_cdLastPMax     = curPMax;
   g_cdLastFirstVis = curFirstVis;
   g_cdRectsDirty   = false;

   double cw = 7.0;
   int    lh = 14;
   SchMeasureFont(g_cdFontSz, cw, lh);
   int txtW  = (int)MathCeil(StringLen(g_cdText) * cw) + 12;
   int halfH = (lh / 2) + 2;
   int maxY  = chartH - lh - 6;

   x += g_cdOffset;
   if(x > chartW - txtW) x = chartW - txtW;
   if(x < 10)            x = 10;
   if(y < 14)            y = 14;
   if(y > maxY)          y = maxY;

   // Avoid overlapping top-left / top-right cards; hide cleanly if no slot fits
   bool noRoom = false;
   int  minSafeY = y;
   if(g_cdTlR > 0 && g_cdTlB > 0 && x < g_cdTlR && (y - halfH) < g_cdTlB)
     {
      int belowY = g_cdTlB + halfH + 4;
      if(belowY <= maxY)
         minSafeY = MathMax(minSafeY, belowY);
      else if(g_cdTlR + 6 + txtW <= chartW)
         x = g_cdTlR + 6;
      else
         noRoom = true;
     }
   if(!noRoom && g_cdTrL > 0 && g_cdTrB > 0 && (x + txtW) > g_cdTrL && (minSafeY - halfH) < g_cdTrB)
     {
      int belowY = g_cdTrB + halfH + 4;
      if(belowY <= maxY)
         minSafeY = MathMax(minSafeY, belowY);
      else if(g_cdTrL - txtW - 6 >= 10)
         x = g_cdTrL - txtW - 6;
      else
         noRoom = true;
     }
   if(noRoom)
     {
      bool wasShown = g_cdObjShown;
      if(wasShown)
         SchHideObj(SCH_CD_OBJ);
      g_cdObjShown = false;
      g_cdLastX    = -9999;
      g_cdLastY    = -9999;
      return(wasShown);
     }
   y = MathMin(minSafeY, maxY);

   bool moved = (inWarn ? (x != g_cdLastX || y != g_cdLastY)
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
               g_cdText, g_cdColor, g_cdFontSz, "Consolas", "\n", true, 5);
   return(true);
  }

#endif // __SESCHART_COUNTDOWN_MQH__
