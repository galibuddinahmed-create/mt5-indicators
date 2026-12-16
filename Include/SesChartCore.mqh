//+------------------------------------------------------------------+
//|                                               SesChart/Core.mqh  |
//|  Shared constants, dark slate theme, pooled object helpers, and  |
//|  dirty-flag utilities for SesChart.mq5.                          |
//+------------------------------------------------------------------+
#ifndef __SESCHART_CORE_MQH__
#define __SESCHART_CORE_MQH__

#define SCH_PREFIX "SCH_"

// Dark slate palette matching SES 1.62+ and SesCompanion
const color SCH_CLR_BG       = C'17,19,26';
const color SCH_CLR_CARD_BD  = C'44,50,66';
const color SCH_CLR_HEADER   = C'24,28,39';
const color SCH_CLR_ACCENT   = C'86,156,255';
const color SCH_CLR_TEXT     = C'232,236,244';
const color SCH_CLR_MUTED    = C'148,158,176';
const color SCH_CLR_DIM      = C'96,106,124';
const color SCH_CLR_BULL     = C'38,208,124';
const color SCH_CLR_BEAR     = C'240,84,84';
const color SCH_CLR_WARN     = C'255,176,59';
const color SCH_CLR_BTN_BG   = C'32,37,50';
const color SCH_CLR_BTN_BD   = C'64,72,94';
const color SCH_CLR_DIV      = C'36,41,56';

//+------------------------------------------------------------------+
//| DPI-safe monospace font metrics (matches SesCompanion / SES)     |
//+------------------------------------------------------------------+
void SchMeasureFont(const int fontSize, double &cw, int &lh)
  {
   uint w = 0, h = 0;
   double dpi = (double)TerminalInfoInteger(TERMINAL_SCREEN_DPI);
   if(dpi <= 0.0) dpi = 96.0;
   double px = fontSize * dpi / 72.0;
   TextSetFont("Consolas", -fontSize * 10);
   if(TextGetSize("0000000000", w, h) && w > 0 && h > 0)
     {
      cw = w / 10.0;
      lh = (int)h;
     }
   else
     {
      cw = px * 0.56;
      lh = (int)MathRound(px * 1.30);
     }
  }

//+------------------------------------------------------------------+
int SchTfFlag(const ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_M1:  return(OBJ_PERIOD_M1);
      case PERIOD_M2:  return(OBJ_PERIOD_M2);
      case PERIOD_M3:  return(OBJ_PERIOD_M3);
      case PERIOD_M4:  return(OBJ_PERIOD_M4);
      case PERIOD_M5:  return(OBJ_PERIOD_M5);
      case PERIOD_M6:  return(OBJ_PERIOD_M6);
      case PERIOD_M10: return(OBJ_PERIOD_M10);
      case PERIOD_M12: return(OBJ_PERIOD_M12);
      case PERIOD_M15: return(OBJ_PERIOD_M15);
      case PERIOD_M20: return(OBJ_PERIOD_M20);
      case PERIOD_M30: return(OBJ_PERIOD_M30);
      case PERIOD_H1:  return(OBJ_PERIOD_H1);
      case PERIOD_H2:  return(OBJ_PERIOD_H2);
      case PERIOD_H3:  return(OBJ_PERIOD_H3);
      case PERIOD_H4:  return(OBJ_PERIOD_H4);
      case PERIOD_H6:  return(OBJ_PERIOD_H6);
      case PERIOD_H8:  return(OBJ_PERIOD_H8);
      case PERIOD_H12: return(OBJ_PERIOD_H12);
      case PERIOD_D1:  return(OBJ_PERIOD_D1);
      case PERIOD_W1:  return(OBJ_PERIOD_W1);
      case PERIOD_MN1: return(OBJ_PERIOD_MN1);
      default:         return(OBJ_ALL_PERIODS);
     }
  }

//+------------------------------------------------------------------+
string SchTfName(const ENUM_TIMEFRAMES tf)
  {
   switch(tf)
     {
      case PERIOD_M1:  return("M1");
      case PERIOD_M2:  return("M2");
      case PERIOD_M3:  return("M3");
      case PERIOD_M4:  return("M4");
      case PERIOD_M5:  return("M5");
      case PERIOD_M6:  return("M6");
      case PERIOD_M10: return("M10");
      case PERIOD_M12: return("M12");
      case PERIOD_M15: return("M15");
      case PERIOD_M20: return("M20");
      case PERIOD_M30: return("M30");
      case PERIOD_H1:  return("H1");
      case PERIOD_H2:  return("H2");
      case PERIOD_H3:  return("H3");
      case PERIOD_H4:  return("H4");
      case PERIOD_H6:  return("H6");
      case PERIOD_H8:  return("H8");
      case PERIOD_H12: return("H12");
      case PERIOD_D1:  return("D1");
      case PERIOD_W1:  return("W1");
      case PERIOD_MN1: return("MN");
      default:         return("TF");
     }
  }

//+------------------------------------------------------------------+
void SchHideObj(const string name)
  {
   if(ObjectFind(0, name) >= 0)
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
  }

//+------------------------------------------------------------------+
void SchShowObj(const string name, const int tfMask = OBJ_ALL_PERIODS)
  {
   if(ObjectFind(0, name) >= 0)
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
  }

//+------------------------------------------------------------------+
//| Pooled rectangle label                                           |
//+------------------------------------------------------------------+
bool SchSetRect(const string name, const ENUM_BASE_CORNER corner,
                const int x, const int y, const int w, const int h,
                const color bg, const color bd, const int bdWidth = 1)
  {
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE,  false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,    false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,      true);
      ObjectSetInteger(0, name, OBJPROP_BACK,        false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,      0);
     }
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,      w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,      h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,    bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      bd);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      bdWidth);
   return(true);
  }

//+------------------------------------------------------------------+
//| Pooled UI label (only writes text/color when changed)            |
//+------------------------------------------------------------------+
bool SchSetLabel(const string name, const ENUM_BASE_CORNER corner,
                 const ENUM_ANCHOR_POINT anchor,
                 const int x, const int y, const string text,
                 const color clr, const int fontSize = 9,
                 const string font = "Consolas", const string tip = "\n")
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     5);
      created = true;
     }
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
   ObjectSetString(0,  name, OBJPROP_FONT,       font);
   if(created || ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if(created || ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   return(true);
  }

//+------------------------------------------------------------------+
//| Pooled clickable button                                          |
//+------------------------------------------------------------------+
bool SchSetButton(const string name, const ENUM_BASE_CORNER corner,
                  const int x, const int y, const int w, const int h,
                  const string text, const color txtClr,
                  const color bgClr, const color bdClr,
                  const int fontSize = 8, const string font = "Consolas",
                  const string tip = "\n")
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_STATE,      false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     10);
      created = true;
     }
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,      w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,      h);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
   ObjectSetString(0,  name, OBJPROP_FONT,       font);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      txtClr);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,    bgClr);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, bdClr);
   if(created || ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   return(true);
  }

//+------------------------------------------------------------------+
//| Pooled trend line segment                                        |
//+------------------------------------------------------------------+
bool SchSetTrend(const string name, const datetime t1, const double p1,
                 const datetime t2, const double p2,
                 const color clr, const ENUM_LINE_STYLE style,
                 const int width, const bool rayRight = false,
                 const int tfMask = OBJ_ALL_PERIODS,
                 const string tip = "\n")
  {
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
      ObjectSetInteger(0, name, OBJPROP_BACK,       true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
     }
   else
     {
      ObjectMove(0, name, 0, t1, p1);
      ObjectMove(0, name, 1, t2, p2);
     }
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  rayRight);
   ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE,      style);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,      width);
   ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
   return(true);
  }

//+------------------------------------------------------------------+
//| Pooled chart-anchored text                                       |
//+------------------------------------------------------------------+
bool SchSetText(const string name, const datetime t, const double price,
                const string text, const color clr, const int fontSize = 8,
                const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_LOWER,
                const string font = "Consolas")
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    "\n");
      created = true;
     }
   else
      ObjectMove(0, name, 0, t, price);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
   ObjectSetString(0,  name, OBJPROP_FONT,       font);
   if(created || ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if(created || ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   return(true);
  }

//+------------------------------------------------------------------+
void SchDeleteAll()
  {
   ObjectsDeleteAll(0, SCH_PREFIX);
  }

#endif // __SESCHART_CORE_MQH__
