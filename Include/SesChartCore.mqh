//+------------------------------------------------------------------+
//|                                               SesChart/Core.mqh  |
//|  Shared constants, dark slate theme, cached font metrics, and    |
//|  diffed pooled object helpers for SesChart.mq5.                  |
//+------------------------------------------------------------------+
#ifndef __SESCHART_CORE_MQH__
#define __SESCHART_CORE_MQH__

#define SCH_PREFIX "SCH_"

// Dark slate palette matching QuickLot Panel 2.00
const color SCH_CLR_BG        = C'19,22,30';
const color SCH_CLR_CARD_BD   = C'46,52,68';
const color SCH_CLR_HEADER    = C'24,28,39';
const color SCH_CLR_ACCENT    = C'86,156,255';
const color SCH_CLR_TEXT      = C'235,239,248';
const color SCH_CLR_MUTED     = C'158,168,188';
const color SCH_CLR_DIM       = C'122,132,152';
const color SCH_CLR_BULL      = C'38,208,124';
const color SCH_CLR_BEAR      = C'240,84,84';
const color SCH_CLR_WARN      = C'245,180,55';
const color SCH_CLR_EDIT_BG   = C'13,16,23';
const color SCH_CLR_BTN_BG    = C'33,38,52';
const color SCH_CLR_BTN_BD    = C'54,62,82';
const color SCH_CLR_DIV       = C'38,44,58';
const color SCH_CLR_CLOSE_BG  = C'38,28,33';
const color SCH_CLR_CLOSE_BD  = C'78,48,56';
const color SCH_CLR_QL_BG     = C'30,54,88';
const color SCH_CLR_QL_BD     = C'68,118,188';
const color SCH_CLR_RN00_LINE = C'50,90,126';
const color SCH_CLR_RN50_LINE = C'30,54,78';
const color SCH_CLR_RN00      = C'116,168,214';
const color SCH_CLR_RN50      = C'88,128,164';

//+------------------------------------------------------------------+
//| Current display DPI scale (1.0 at 96 DPI, 1.5 at 144 DPI)        |
//+------------------------------------------------------------------+
double SchDpiScale()
  {
   static double s_dpi = 0.0;
   if(s_dpi <= 0.0)
     {
      double d = (double)TerminalInfoInteger(TERMINAL_SCREEN_DPI);
      s_dpi = (d > 0.0) ? (d / 96.0) : 1.0;
     }
   return(s_dpi);
  }

//+------------------------------------------------------------------+
//| Scale a 96-DPI pixel measurement to current display DPI          |
//+------------------------------------------------------------------+
int SchS(const double px)
  {
   return((int)MathRound(px * SchDpiScale()));
  }

//+------------------------------------------------------------------+
//| Cached DPI-safe monospace font metrics (0 GDI calls after init)  |
//+------------------------------------------------------------------+
void SchMeasureFont(const int fontSize, double &cw, int &lh)
  {
   static int    s_fs[8];
   static double s_dpi[8];
   static double s_cw[8];
   static int    s_lh[8];
   static int    s_cnt = 0;

   double dpi = SchDpiScale() * 96.0;

   for(int i = 0; i < s_cnt; i++)
     {
      if(s_fs[i] == fontSize && MathAbs(s_dpi[i] - dpi) < 0.1)
        {
         cw = s_cw[i];
         lh = s_lh[i];
         return;
        }
     }

   uint w = 0, h = 0;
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

   if(s_cnt < 8)
     {
      s_fs[s_cnt]  = fontSize;
      s_dpi[s_cnt] = dpi;
      s_cw[s_cnt]  = cw;
      s_lh[s_cnt]  = lh;
      s_cnt++;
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
   if(ObjectFind(0, name) >= 0 &&
      ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
  }

//+------------------------------------------------------------------+
void SchShowObj(const string name, const int tfMask = OBJ_ALL_PERIODS)
  {
   if(ObjectFind(0, name) >= 0 &&
      ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != tfMask)
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
  }

//+------------------------------------------------------------------+
//| Diffed pooled rectangle label                                    |
//+------------------------------------------------------------------+
bool SchSetRect(const string name, const ENUM_BASE_CORNER corner,
                const int x, const int y, const int w, const int h,
                const color bg, const color bd, const int bdWidth = 1)
  {
   bool created = false;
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
      ObjectSetInteger(0, name, OBJPROP_CORNER,      corner);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES,  OBJ_ALL_PERIODS);
      created = true;
     }
   else if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);

   if(created || ObjectGetInteger(0, name, OBJPROP_CORNER) != corner)
      ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
   if(created || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(created || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(created || ObjectGetInteger(0, name, OBJPROP_XSIZE) != w)
      ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   if(created || ObjectGetInteger(0, name, OBJPROP_YSIZE) != h)
      ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   if(created || ObjectGetInteger(0, name, OBJPROP_BGCOLOR) != bg)
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   if(created || ObjectGetInteger(0, name, OBJPROP_COLOR) != bd)
      ObjectSetInteger(0, name, OBJPROP_COLOR, bd);
   if(created || ObjectGetInteger(0, name, OBJPROP_WIDTH) != bdWidth)
      ObjectSetInteger(0, name, OBJPROP_WIDTH, bdWidth);
   return(true);
  }

//+------------------------------------------------------------------+
//| Diffed pooled UI label                                           |
//+------------------------------------------------------------------+
bool SchSetLabel(const string name, const ENUM_BASE_CORNER corner,
                 const ENUM_ANCHOR_POINT anchor,
                 const int x, const int y, const string text,
                 const color clr, const int fontSize = 9,
                 const string font = "Consolas", const string tip = "\n",
                 const bool back = false)
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       back);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     5);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
      ObjectSetString(0,  name, OBJPROP_FONT,       font);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
      created = true;
     }
   else
     {
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      if(ObjectGetInteger(0, name, OBJPROP_BACK) != back)
         ObjectSetInteger(0, name, OBJPROP_BACK, back);
      if(ObjectGetInteger(0, name, OBJPROP_CORNER) != corner)
         ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
      if(ObjectGetInteger(0, name, OBJPROP_ANCHOR) != anchor)
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
      if(ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != fontSize)
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
      if(ObjectGetString(0, name, OBJPROP_FONT) != font)
         ObjectSetString(0, name, OBJPROP_FONT, font);
     }
   if(created || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(created || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(created || ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if(created || ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   if(created || ObjectGetString(0, name, OBJPROP_TOOLTIP) != tip)
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   return(true);
  }

//+------------------------------------------------------------------+
//| Diffed pooled clickable button                                   |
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
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
      ObjectSetInteger(0, name, OBJPROP_STATE,      false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     10);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
      ObjectSetString(0,  name, OBJPROP_FONT,       font);
      created = true;
     }
   else
     {
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      if(ObjectGetInteger(0, name, OBJPROP_CORNER) != corner)
         ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
      if(ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != fontSize)
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
      if(ObjectGetString(0, name, OBJPROP_FONT) != font)
         ObjectSetString(0, name, OBJPROP_FONT, font);
     }
   if(created || ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   if(created || ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   if(created || ObjectGetInteger(0, name, OBJPROP_XSIZE) != w)
      ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   if(created || ObjectGetInteger(0, name, OBJPROP_YSIZE) != h)
      ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   if(created || ObjectGetInteger(0, name, OBJPROP_COLOR) != txtClr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, txtClr);
   if(created || ObjectGetInteger(0, name, OBJPROP_BGCOLOR) != bgClr)
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bgClr);
   if(created || ObjectGetInteger(0, name, OBJPROP_BORDER_COLOR) != bdClr)
      ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, bdClr);
   if(created || ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   if(created || ObjectGetString(0, name, OBJPROP_TOOLTIP) != tip)
      ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
   return(true);
  }

//+------------------------------------------------------------------+
//| Diffed pooled trend line segment                                 |
//+------------------------------------------------------------------+
bool SchSetTrend(const string name, const datetime t1, const double p1,
                 const datetime t2, const double p2,
                 const color clr, const ENUM_LINE_STYLE style,
                 const int width, const bool rayRight = false,
                 const int tfMask = OBJ_ALL_PERIODS,
                 const string tip = "\n",
                 const bool back = true)
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT,   false);
      ObjectSetInteger(0, name, OBJPROP_BACK,       back);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT,  rayRight);
      ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
      ObjectSetInteger(0, name, OBJPROP_STYLE,      style);
      ObjectSetInteger(0, name, OBJPROP_WIDTH,      width);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
      created = true;
     }
   else
     {
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0) != t1 ||
         MathAbs(ObjectGetDouble(0, name, OBJPROP_PRICE, 0) - p1) > _Point * 0.05)
         ObjectMove(0, name, 0, t1, p1);
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 1) != t2 ||
         MathAbs(ObjectGetDouble(0, name, OBJPROP_PRICE, 1) - p2) > _Point * 0.05)
         ObjectMove(0, name, 1, t2, p2);
      if(ObjectGetInteger(0, name, OBJPROP_BACK) != back)
         ObjectSetInteger(0, name, OBJPROP_BACK, back);
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != tfMask)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
      if(ObjectGetInteger(0, name, OBJPROP_RAY_RIGHT) != rayRight)
         ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, rayRight);
      if(ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
         ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      if(ObjectGetInteger(0, name, OBJPROP_STYLE) != style)
         ObjectSetInteger(0, name, OBJPROP_STYLE, style);
      if(ObjectGetInteger(0, name, OBJPROP_WIDTH) != width)
         ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
      if(ObjectGetString(0, name, OBJPROP_TOOLTIP) != tip)
         ObjectSetString(0, name, OBJPROP_TOOLTIP, tip);
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| Diffed pooled chart-anchored text (BACK=true so never over cards)|
//+------------------------------------------------------------------+
bool SchSetText(const string name, const datetime t, const double price,
                const string text, const color clr, const int fontSize = 8,
                const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_LOWER,
                const string font = "Consolas", const bool back = true)
  {
   bool created = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_BACK,       back);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    "\n");
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
      ObjectSetString(0,  name, OBJPROP_FONT,       font);
      created = true;
     }
   else
     {
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0) != t ||
         MathAbs(ObjectGetDouble(0, name, OBJPROP_PRICE, 0) - price) > _Point * 0.05)
         ObjectMove(0, name, 0, t, price);
      if(ObjectGetInteger(0, name, OBJPROP_BACK) != back)
         ObjectSetInteger(0, name, OBJPROP_BACK, back);
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      if(ObjectGetInteger(0, name, OBJPROP_ANCHOR) != anchor)
         ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
      if(ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != fontSize)
         ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
      if(ObjectGetString(0, name, OBJPROP_FONT) != font)
         ObjectSetString(0, name, OBJPROP_FONT, font);
     }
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