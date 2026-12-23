//+------------------------------------------------------------------+
//|                                               SesChart/Core.mqh  |
//|  Shared constants, QuickLot-matched dark slate theme, cached     |
//|  font metrics, diffed pooled object helpers, and anti-aliased    |
//|  CCanvas rounded-card wrapper for SesChart.mq5.                  |
//+------------------------------------------------------------------+
#ifndef __SESCHART_CORE_MQH__
#define __SESCHART_CORE_MQH__

#include <Canvas\Canvas.mqh>

#define SCH_PREFIX "SCH_"

// Dark slate palette matching QuickLot CompactView.mqh
const color SCH_CLR_BG        = C'19,22,30';
const color SCH_CLR_HEADER    = C'24,28,39';
const color SCH_CLR_CARD_BD   = C'46,52,68';
const color SCH_CLR_DIV       = C'38,44,58';
const color SCH_CLR_EDIT_BG   = C'13,16,23';
const color SCH_CLR_BTN_BG    = C'33,38,52';
const color SCH_CLR_BTN_BD    = C'54,62,82';
const color SCH_CLR_TEXT      = C'235,239,248';
const color SCH_CLR_MUTED     = C'158,168,188';
const color SCH_CLR_DIM       = C'122,132,152'; // >=4.5:1 contrast on BG
const color SCH_CLR_BULL      = C'38,208,124';
const color SCH_CLR_BEAR      = C'240,84,84';
const color SCH_CLR_WARN      = C'245,180,55';
const color SCH_CLR_ACCENT    = C'86,156,255';
const color SCH_CLR_QL_BG     = C'30,54,88';
const color SCH_CLR_QL_BD     = C'68,118,188';
const color SCH_CLR_CLOSE_BG  = C'38,28,33';
const color SCH_CLR_CLOSE_BD  = C'78,48,56';

// Decoupled RN grid line colors vs readable right-edge label tints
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
//| DPI-scaled pixel helper reusing cached SchDpiScale()             |
//+------------------------------------------------------------------+
int SchS(const double px)
  {
   return((int)MathRound(px * SchDpiScale()));
  }

//+------------------------------------------------------------------+
//| Cached DPI-safe font metrics for any face (0 GDI calls after     |
//| first lookup; supports Consolas, Segoe UI, Segoe UI Semibold).   |
//+------------------------------------------------------------------+
void SchMeasureFontFace(const string font, const int fontSz, double &cw, int &lh)
  {
   static string s_font[16];
   static int    s_fs[16];
   static double s_dpi[16];
   static double s_cw[16];
   static int    s_lh[16];
   static int    s_cnt = 0;

   double scale = SchDpiScale();
   for(int i = 0; i < s_cnt; i++)
     {
      if(s_fs[i] == fontSz && MathAbs(s_dpi[i] - scale) < 0.01 && s_font[i] == font)
        {
         cw = s_cw[i];
         lh = s_lh[i];
         return;
        }
     }

   double dpi   = scale * 96.0;
   double px    = fontSz * dpi / 72.0;

   string fl = font;
   StringToLower(fl);
   bool isMono = (StringFind(fl, "consolas") >= 0 || StringFind(fl, "courier") >= 0);
   string probe = isMono ? "0000000000" : "0123456789AaBbCcDdEe";
   double denom = isMono ? 10.0 : 20.0;

   uint w = 0, h = 0;
   TextSetFont(font, -fontSz * 10);
   if(TextGetSize(probe, w, h) && w > 0 && h > 0)
     {
      cw = w / denom;
      lh = (int)h;
     }
   else
     {
      cw = px * (isMono ? 0.56 : 0.52);
      lh = (int)MathRound(px * 1.32);
     }

   if(s_cnt < 16)
     {
      s_font[s_cnt] = font;
      s_fs[s_cnt]   = fontSz;
      s_dpi[s_cnt]  = scale;
      s_cw[s_cnt]   = cw;
      s_lh[s_cnt]   = lh;
      s_cnt++;
     }
  }

//+------------------------------------------------------------------+
//| Cached DPI-safe monospace font metrics (Consolas wrapper)        |
//+------------------------------------------------------------------+
void SchMeasureFont(const int fontSize, double &cw, int &lh)
  {
   SchMeasureFontFace("Consolas", fontSize, cw, lh);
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
//| Pop a button back to its unpressed state if pressed              |
//+------------------------------------------------------------------+
void SchResetButtonState(const string name)
  {
   if(ObjectFind(0, name) >= 0 && ObjectGetInteger(0, name, OBJPROP_STATE) != 0)
      ObjectSetInteger(0, name, OBJPROP_STATE, false);
  }

//+------------------------------------------------------------------+
//| Diffed pooled rectangle label (default zorder 5, <=12 so QL 20+  |
//| always sits cleanly on top)                                      |
//+------------------------------------------------------------------+
bool SchSetRect(const string name, const ENUM_BASE_CORNER corner,
                const int x, const int y, const int w, const int h,
                const color bg, const color bd, const int bdWidth = 1,
                const int zorder = 5)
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
      ObjectSetInteger(0, name, OBJPROP_ZORDER,      zorder);
      ObjectSetInteger(0, name, OBJPROP_CORNER,      corner);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES,  OBJ_ALL_PERIODS);
      created = true;
     }
   else
     {
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      if(ObjectGetInteger(0, name, OBJPROP_ZORDER) != zorder)
         ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
     }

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
//| Diffed pooled UI label; returns true iff created or any property |
//| actually changed.                                                |
//+------------------------------------------------------------------+
bool SchSetLabelDiff(const string name, const ENUM_BASE_CORNER corner,
                     const ENUM_ANCHOR_POINT anchor,
                     const int x, const int y, const string text,
                     const color clr, const int fontSize = 9,
                     const string font = "Consolas", const string tip = "\n",
                     const bool back = false, const int zorder = 10)
  {
   bool changed = false;
   if(ObjectFind(0, name) < 0)
     {
      if(!ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       back);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     zorder);
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     corner);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     anchor);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   fontSize);
      ObjectSetString(0,  name, OBJPROP_FONT,       font);
      ObjectSetString(0,  name, OBJPROP_TOOLTIP,    tip);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE,  x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE,  y);
      ObjectSetInteger(0, name, OBJPROP_COLOR,      clr);
      ObjectSetString(0,  name, OBJPROP_TEXT,       text);
      return(true);
     }

   if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
     { ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_BACK) != back)
     { ObjectSetInteger(0, name, OBJPROP_BACK, back); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_ZORDER) != zorder)
     { ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_CORNER) != corner)
     { ObjectSetInteger(0, name, OBJPROP_CORNER, corner); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_ANCHOR) != anchor)
     { ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != fontSize)
     { ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize); changed = true; }
   if(ObjectGetString(0, name, OBJPROP_FONT) != font)
     { ObjectSetString(0, name, OBJPROP_FONT, font); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_XDISTANCE) != x)
     { ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_YDISTANCE) != y)
     { ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y); changed = true; }
   if(ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
     { ObjectSetInteger(0, name, OBJPROP_COLOR, clr); changed = true; }
   if(ObjectGetString(0, name, OBJPROP_TEXT) != text)
     { ObjectSetString(0, name, OBJPROP_TEXT, text); changed = true; }
   if(tip != "\n" && ObjectGetString(0, name, OBJPROP_TOOLTIP) != tip)
     { ObjectSetString(0, name, OBJPROP_TOOLTIP, tip); changed = true; }
   return(changed);
  }

//+------------------------------------------------------------------+
//| Diffed pooled UI label (backward-compatible success return)      |
//+------------------------------------------------------------------+
bool SchSetLabel(const string name, const ENUM_BASE_CORNER corner,
                 const ENUM_ANCHOR_POINT anchor,
                 const int x, const int y, const string text,
                 const color clr, const int fontSize = 9,
                 const string font = "Consolas", const string tip = "\n",
                 const bool back = false, const int zorder = 10)
  {
   SchSetLabelDiff(name, corner, anchor, x, y, text, clr, fontSize, font, tip, back, zorder);
   return(ObjectFind(0, name) >= 0);
  }

//+------------------------------------------------------------------+
//| Diffed pooled clickable button (default zorder 10, <=12)         |
//+------------------------------------------------------------------+
bool SchSetButton(const string name, const ENUM_BASE_CORNER corner,
                  const int x, const int y, const int w, const int h,
                  const string text, const color txtClr,
                  const color bgClr, const color bdClr,
                  const int fontSize = 8, const string font = "Consolas",
                  const string tip = "\n", const int zorder = 10)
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
      ObjectSetInteger(0, name, OBJPROP_ZORDER,     zorder);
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
      if(ObjectGetInteger(0, name, OBJPROP_ZORDER) != zorder)
         ObjectSetInteger(0, name, OBJPROP_ZORDER, zorder);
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
//| Diffed pooled trend line segment (skips redundant ObjectMove)    |
//+------------------------------------------------------------------+
bool SchSetTrend(const string name, const datetime t1, const double p1,
                 const datetime t2, const double p2,
                 const color clr, const ENUM_LINE_STYLE style,
                 const int width, const bool rayRight = false,
                 const int tfMask = OBJ_ALL_PERIODS,
                 const string tip = "\n",
                 const bool back = true)
  {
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
     }
   else
     {
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0) != t1 ||
         ObjectGetDouble(0, name, OBJPROP_PRICE, 0) != p1)
         ObjectMove(0, name, 0, t1, p1);
      if((datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 1) != t2 ||
         ObjectGetDouble(0, name, OBJPROP_PRICE, 1) != p2)
         ObjectMove(0, name, 1, t2, p2);
      if(ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) != tfMask)
         ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, tfMask);
      if(ObjectGetInteger(0, name, OBJPROP_BACK) != back)
         ObjectSetInteger(0, name, OBJPROP_BACK, back);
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
//| Diffed pooled chart-anchored text (skips redundant ObjectMove)   |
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
         ObjectGetDouble(0, name, OBJPROP_PRICE, 0) != price)
         ObjectMove(0, name, 0, t, price);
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
//| Reusable anti-aliased rounded-card CCanvas wrapper using         |
//| COLOR_FORMAT_ARGB_NORMALIZE and ChartID()-scoped resource names. |
//+------------------------------------------------------------------+
class CSchCanvas : public CCanvas
  {
private:
   string            m_key;
   bool              m_shown;
   int               m_zorder;
   bool              m_back;
   ENUM_BASE_CORNER  m_corner;
   int               m_x;
   int               m_y;

   static ENUM_ANCHOR_POINT CornerToAnchor(const ENUM_BASE_CORNER corner)
     {
      switch(corner)
        {
         case CORNER_RIGHT_UPPER: return(ANCHOR_RIGHT_UPPER);
         case CORNER_LEFT_LOWER:  return(ANCHOR_LEFT_LOWER);
         case CORNER_RIGHT_LOWER: return(ANCHOR_RIGHT_LOWER);
         default:                 return(ANCHOR_LEFT_UPPER);
        }
     }

   static double     Clamp01(const double v)
     {
      return((v < 0.0) ? 0.0 : ((v > 1.0) ? 1.0 : v));
     }

   static double     SdfRoundedBox(const double px, const double py,
                                   const double cx, const double cy,
                                   const double hw, const double hh,
                                   const double r)
     {
      double qx = MathAbs(px - cx) - (hw - r);
      double qy = MathAbs(py - cy) - (hh - r);
      double ox = (qx > 0.0) ? qx : 0.0;
      double oy = (qy > 0.0) ? qy : 0.0;
      double outside = MathSqrt(ox * ox + oy * oy);
      double inside  = MathMin(MathMax(qx, qy), 0.0);
      return(outside + inside - r);
     }

   // Straight-alpha Porter-Duff source-over composite
   static uint       BlendOver(const uint dst, const uint src, const double cov)
     {
      double sA = ((src >> 24) & 0xFF) * (1.0 / 255.0) * cov;
      if(sA <= 0.0001)
         return(dst);
      double dA = ((dst >> 24) & 0xFF) * (1.0 / 255.0);
      double oA = sA + dA * (1.0 - sA);
      if(oA <= 0.0001)
         return(0);

      double sR = (double)((src >> 16) & 0xFF);
      double sG = (double)((src >> 8)  & 0xFF);
      double sB = (double)(src & 0xFF);
      double dR = (double)((dst >> 16) & 0xFF);
      double dG = (double)((dst >> 8)  & 0xFF);
      double dB = (double)(dst & 0xFF);

      double inv = 1.0 / oA;
      double oR = (sR * sA + dR * dA * (1.0 - sA)) * inv;
      double oG = (sG * sA + dG * dA * (1.0 - sA)) * inv;
      double oB = (sB * sA + dB * dA * (1.0 - sA)) * inv;

      uint a = (uint)MathMin(255.0, MathMax(0.0, MathRound(oA * 255.0)));
      uint rr = (uint)MathMin(255.0, MathMax(0.0, MathRound(oR)));
      uint gg = (uint)MathMin(255.0, MathMax(0.0, MathRound(oG)));
      uint bb = (uint)MathMin(255.0, MathMax(0.0, MathRound(oB)));
      return((a << 24) | (rr << 16) | (gg << 8) | bb);
     }

   // Exact seam-free mix of interior fill + border over dst pixel
   static uint       BlendShapePixel(const uint dst, const uint fillArgb, const uint bdArgb,
                                     const double innerCov, const double bdCov)
     {
      double fA = ((fillArgb >> 24) & 0xFF) * (1.0 / 255.0) * innerCov;
      double bA = ((bdArgb >> 24)   & 0xFF) * (1.0 / 255.0) * bdCov;
      double sA = fA + bA;
      if(sA <= 0.0001)
         return(dst);

      double sR = ((fillArgb >> 16) & 0xFF) * fA + ((bdArgb >> 16) & 0xFF) * bA;
      double sG = ((fillArgb >> 8)  & 0xFF) * fA + ((bdArgb >> 8)  & 0xFF) * bA;
      double sB = (fillArgb & 0xFF)         * fA + (bdArgb & 0xFF)         * bA;

      double dA = ((dst >> 24) & 0xFF) * (1.0 / 255.0);
      double oA = sA + dA * (1.0 - sA);
      if(oA <= 0.0001)
         return(0);

      double dScale = dA * (1.0 - sA);
      double inv = 1.0 / oA;
      uint a  = (uint)MathMin(255.0, MathMax(0.0, MathRound(oA * 255.0)));
      uint rr = (uint)MathMin(255.0, MathMax(0.0, MathRound((sR + ((dst >> 16) & 0xFF) * dScale) * inv)));
      uint gg = (uint)MathMin(255.0, MathMax(0.0, MathRound((sG + ((dst >> 8)  & 0xFF) * dScale) * inv)));
      uint bb = (uint)MathMin(255.0, MathMax(0.0, MathRound((sB + (dst & 0xFF)         * dScale) * inv)));
      return((a << 24) | (rr << 16) | (gg << 8) | bb);
     }

public:
                     CSchCanvas(void) : m_key(""), m_shown(false), m_zorder(5),
                                        m_back(false), m_corner(CORNER_LEFT_UPPER),
                                        m_x(0), m_y(0) {}
                    ~CSchCanvas(void) { Destroy(); }

   uint              Argb(const color c, const uchar a = 255) const
     {
      return(ColorToARGB(c, a));
     }

   bool              Init(const string objName, const string key,
                          const ENUM_BASE_CORNER corner,
                          const int x, const int y, const int w, const int h,
                          const int zorder = 5, const bool back = false)
     {
      if(w <= 0 || h <= 0)
         return(false);

      string rc = "::sch_" + IntegerToString(ChartID()) + "_" + key;
      if(StringLen(rc) > 63)
         rc = StringSubstr(rc, 0, 63);

      ENUM_ANCHOR_POINT anchor = CornerToAnchor(corner);

      // Zero-IPC fast path when nothing changed
      if(m_objname == objName && m_rcname == rc && w == m_width && h == m_height &&
         m_x == x && m_y == y && m_corner == corner && m_zorder == zorder &&
         m_back == back && m_shown)
         return(true);

      // Fast update/resize path when already bound
      if(m_objname == objName && m_rcname == rc && ObjectFind(0, objName) >= 0)
        {
         if(w != m_width || h != m_height)
           {
            int oldW = m_width;
            int oldH = m_height;
            if(ArrayResize(m_pixels, w * h) <= 0)
               return(false);
            ArrayInitialize(m_pixels, 0);
            if(!ResourceCreate(m_rcname, m_pixels, w, h, 0, 0, 0, m_format))
              {
               if(oldW > 0 && oldH > 0)
                  ArrayResize(m_pixels, oldW * oldH);
               return(false);
              }
            m_width  = w;
            m_height = h;
            ObjectSetString(0, m_objname, OBJPROP_BMPFILE, m_rcname);
           }
         if(m_corner != corner)
           { ObjectSetInteger(0, m_objname, OBJPROP_CORNER, corner); m_corner = corner; }
         if(ObjectGetInteger(0, m_objname, OBJPROP_ANCHOR) != anchor)
            ObjectSetInteger(0, m_objname, OBJPROP_ANCHOR, anchor);
         if(m_x != x)
           { ObjectSetInteger(0, m_objname, OBJPROP_XDISTANCE, x); m_x = x; }
         if(m_y != y)
           { ObjectSetInteger(0, m_objname, OBJPROP_YDISTANCE, y); m_y = y; }
         if(m_zorder != zorder)
           { ObjectSetInteger(0, m_objname, OBJPROP_ZORDER, zorder); m_zorder = zorder; }
         if(m_back != back)
           { ObjectSetInteger(0, m_objname, OBJPROP_BACK, back); m_back = back; }
         if(!m_shown)
           { ObjectSetInteger(0, m_objname, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS); m_shown = true; }
         return(true);
        }

      Destroy();
      if(ObjectFind(0, objName) >= 0)
         ObjectDelete(0, objName);

      if(ArrayResize(m_pixels, w * h) <= 0)
         return(false);
      ArrayInitialize(m_pixels, 0);

      m_format = COLOR_FORMAT_ARGB_NORMALIZE;
      if(!ResourceCreate(rc, m_pixels, w, h, 0, 0, 0, m_format))
        {
         ArrayFree(m_pixels);
         return(false);
        }

      if(!ObjectCreate(0, objName, OBJ_BITMAP_LABEL, 0, 0, 0))
        {
         ResourceFree(rc);
         ArrayFree(m_pixels);
         return(false);
        }

      ObjectSetInteger(0, objName, OBJPROP_CORNER,     corner);
      ObjectSetInteger(0, objName, OBJPROP_ANCHOR,     anchor);
      ObjectSetInteger(0, objName, OBJPROP_XDISTANCE,  x);
      ObjectSetInteger(0, objName, OBJPROP_YDISTANCE,  y);
      ObjectSetInteger(0, objName, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, objName, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, objName, OBJPROP_SELECTED,   false);
      ObjectSetInteger(0, objName, OBJPROP_BACK,       back);
      ObjectSetInteger(0, objName, OBJPROP_ZORDER,     zorder);
      ObjectSetInteger(0, objName, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      ObjectSetString(0,  objName, OBJPROP_TOOLTIP,    "\n");

      if(!ObjectSetString(0, objName, OBJPROP_BMPFILE, rc))
        {
         ObjectDelete(0, objName);
         ResourceFree(rc);
         ArrayFree(m_pixels);
         return(false);
        }

      m_chart_id = 0;
      m_objname  = objName;
      m_objtype  = OBJ_BITMAP_LABEL;
      m_rcname   = rc;
      m_width    = w;
      m_height   = h;
      m_key      = key;
      m_corner   = corner;
      m_x        = x;
      m_y        = y;
      m_zorder   = zorder;
      m_back     = back;
      m_shown    = true;
      return(true);
     }

   virtual void      Destroy(void)
     {
      CCanvas::Destroy();
      m_key   = "";
      m_shown = false;
     }

   // Returns true if alive (or hidden); if deleted externally, invalidates cache & returns false
   bool              EnsureExists(void)
     {
      if(!m_shown || m_objname == NULL || m_objname == "")
         return(true);
      if(ObjectFind(0, m_objname) >= 0)
         return(true);
      Destroy();
      return(false);
     }

   void              Hide(void)
     {
      if(m_objname != NULL && ObjectFind(0, m_objname) >= 0 &&
         ObjectGetInteger(0, m_objname, OBJPROP_TIMEFRAMES) != OBJ_NO_PERIODS)
         ObjectSetInteger(0, m_objname, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
      m_shown = false;
     }

   void              Show(void)
     {
      if(m_objname != NULL && ObjectFind(0, m_objname) >= 0 &&
         ObjectGetInteger(0, m_objname, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS)
         ObjectSetInteger(0, m_objname, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
      m_shown = true;
     }

   void              ClearTransparent(void)
     {
      if(m_width > 0 && m_height > 0)
         ArrayInitialize(m_pixels, 0);
     }

   void              DrawRoundedCard(const int x, const int y, const int w, const int h,
                                     const int r, const uint bgArgb, const uint bdArgb,
                                     const uint shadowArgb = 0, const int headerH = 0,
                                     const uint headerArgb = 0, const uint divArgb = 0,
                                     const uint accentArgb = 0, const int accentW = 3)
     {
      if(w <= 0 || h <= 0 || m_width <= 0 || m_height <= 0)
         return;

      double hw = w * 0.5;
      double hh = h * 0.5;
      double cx = x + hw;
      double cy = y + hh;
      double rr = MathMin(MathMax(0.0, (double)r), MathMin(hw, hh));

      bool hasShadow = ((shadowArgb >> 24) != 0);
      bool hasBd     = ((bdArgb >> 24) != 0);
      bool hasHeader = (headerH > 0 && (headerArgb >> 24) != 0);
      bool hasDiv    = (headerH > 0 && (divArgb >> 24) != 0);
      bool hasAccent = (accentW > 0 && (accentArgb >> 24) != 0);
      bool bgOpaque  = ((bgArgb >> 24) == 255);
      bool hdOpaque  = ((headerArgb >> 24) == 255);
      bool dvOpaque  = ((divArgb >> 24) == 255);
      bool acOpaque  = ((accentArgb >> 24) == 255);
      bool bdOpaque  = ((bdArgb >> 24) == 255);

      int padL = hasShadow ? 2 : 0;
      int padR = hasShadow ? 2 : 0;
      int padT = hasShadow ? 1 : 0;
      int padB = hasShadow ? 4 : 0;

      int ix0 = MathMax(0, x - padL);
      int iy0 = MathMax(0, y - padT);
      int ix1 = MathMin(m_width - 1, x + w - 1 + padR);
      int iy1 = MathMin(m_height - 1, y + h - 1 + padB);

      int hdY  = y + headerH;
      int accX = x + accentW;
      int xR   = x + w - 1;
      int yB   = y + h - 1;
      int bdIn = hasBd ? 1 : 0;

      // Corner SDF band size (integer fast-path everywhere outside the 4 r*r corners)
      int cBand = (int)MathCeil(rr) + 1;
      int topCornerY = y + cBand - 1;
      int botCornerY = yB - cBand + 1;
      int midX0 = MathMax(ix0, x + cBand);
      int midX1 = MathMin(ix1, xR - cBand);
      int inX0  = MathMax(ix0, x + bdIn);
      int inX1  = MathMin(ix1, xR - bdIn);

      for(int py = iy0; py <= iy1; py++)
        {
         int  rowOff   = py * m_width;
         bool inHeader = (hasHeader && py < hdY);
         bool onDiv    = (hasDiv && py == hdY);
         uint rowFill  = onDiv ? divArgb : (inHeader ? headerArgb : bgArgb);
         bool rfOpaque = onDiv ? dvOpaque : (inHeader ? hdOpaque : bgOpaque);
         bool isCornerRow = (py <= topCornerY || py >= botCornerY);

         if(!isCornerRow)
           {
            // Fast middle band: zero MathSqrt inside the card body
            if(hasShadow)
              {
               int lEnd = MathMin(ix1, x - 1);
               for(int px = ix0; px <= lEnd; px++)
                 {
                  double sdSh = (double)x - (px + 0.5);
                  if(sdSh < 2.5)
                    {
                     double sc = Clamp01((2.5 - sdSh) / 3.0);
                     m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], shadowArgb, sc * sc);
                    }
                 }
               int rStart = MathMax(ix0, xR + 1);
               for(int px = rStart; px <= ix1; px++)
                 {
                  double sdSh = (px + 0.5) - (double)(xR + 1);
                  if(sdSh < 2.5)
                    {
                     double sc = Clamp01((2.5 - sdSh) / 3.0);
                     m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], shadowArgb, sc * sc);
                    }
                 }
              }
            if(hasBd)
              {
               if(x >= ix0 && x <= ix1)
                  m_pixels[rowOff + x]  = bdOpaque ? bdArgb : BlendOver(m_pixels[rowOff + x],  bdArgb, 1.0);
               if(xR >= ix0 && xR <= ix1)
                  m_pixels[rowOff + xR] = bdOpaque ? bdArgb : BlendOver(m_pixels[rowOff + xR], bdArgb, 1.0);
              }
            if(hasAccent)
              {
               int ax1 = MathMin(inX1, accX - 1);
               if(acOpaque)
                 {
                  for(int px = inX0; px <= ax1; px++)
                     m_pixels[rowOff + px] = accentArgb;
                 }
               else
                 {
                  for(int px = inX0; px <= ax1; px++)
                     m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], accentArgb, 1.0);
                 }
               int fx0 = MathMax(inX0, accX);
               if(rfOpaque)
                 {
                  for(int px = fx0; px <= inX1; px++)
                     m_pixels[rowOff + px] = rowFill;
                 }
               else
                 {
                  for(int px = fx0; px <= inX1; px++)
                     m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], rowFill, 1.0);
                 }
              }
            else if(rfOpaque)
              {
               for(int px = inX0; px <= inX1; px++)
                  m_pixels[rowOff + px] = rowFill;
              }
            else
              {
               for(int px = inX0; px <= inX1; px++)
                  m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], rowFill, 1.0);
              }
            continue;
           }

         // Corner row: SDF ONLY in left & right corner bands; fast fill in middle span
         double dy = py + 0.5;
         int lCornerEnd   = MathMin(ix1, midX0 - 1);
         int rCornerStart = MathMax(MathMax(ix0, lCornerEnd + 1), midX1 + 1);

         // Left corner SDF slice
         for(int px = ix0; px <= lCornerEnd; px++)
           {
            double dx = px + 0.5;
            uint dst = m_pixels[rowOff + px];
            if(hasShadow)
              {
               double sdSh = SdfRoundedBox(dx, dy - 1.5, cx, cy, hw, hh, rr);
               if(sdSh < 2.5)
                 {
                  double sc = Clamp01((2.5 - sdSh) / 3.0);
                  dst = BlendOver(dst, shadowArgb, sc * sc);
                 }
              }
            double sdf = SdfRoundedBox(dx, dy, cx, cy, hw, hh, rr);
            if(sdf < 0.5)
              {
               double outerCov = Clamp01(0.5 - sdf);
               double innerCov = hasBd ? Clamp01(-0.5 - sdf) : outerCov;
               double bdCov    = hasBd ? MathMax(0.0, outerCov - innerCov) : 0.0;
               uint fill = (hasAccent && px < accX) ? accentArgb : rowFill;
               dst = BlendShapePixel(dst, fill, bdArgb, innerCov, bdCov);
              }
            m_pixels[rowOff + px] = dst;
           }

         // Middle straight span (no MathSqrt)
         if(midX0 <= midX1 && midX0 > lCornerEnd)
           {
            int mx0 = MathMax(midX0, lCornerEnd + 1);
            int mx1 = MathMin(midX1, rCornerStart - 1);
            if(py < y)
              {
               if(hasShadow)
                 {
                  double sdSh = (double)y - (dy - 1.5);
                  if(sdSh < 2.5)
                    {
                     double sc = Clamp01((2.5 - sdSh) / 3.0);
                     double sc2 = sc * sc;
                     for(int px = mx0; px <= mx1; px++)
                        m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], shadowArgb, sc2);
                    }
                 }
              }
            else if(py > yB)
              {
               if(hasShadow)
                 {
                  double sdSh = (dy - 1.5) - (double)(yB + 1);
                  if(sdSh < 2.5)
                    {
                     double sc = Clamp01((2.5 - sdSh) / 3.0);
                     double sc2 = sc * sc;
                     for(int px = mx0; px <= mx1; px++)
                        m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], shadowArgb, sc2);
                    }
                 }
              }
            else if(hasBd && (py == y || py == yB))
              {
               if(bdOpaque)
                 {
                  for(int px = mx0; px <= mx1; px++)
                     m_pixels[rowOff + px] = bdArgb;
                 }
               else
                 {
                  for(int px = mx0; px <= mx1; px++)
                     m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], bdArgb, 1.0);
                 }
              }
            else if(rfOpaque)
              {
               for(int px = mx0; px <= mx1; px++)
                  m_pixels[rowOff + px] = rowFill;
              }
            else
              {
               for(int px = mx0; px <= mx1; px++)
                  m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], rowFill, 1.0);
              }
           }

         // Right corner SDF slice
         for(int px = rCornerStart; px <= ix1; px++)
           {
            double dx = px + 0.5;
            uint dst = m_pixels[rowOff + px];
            if(hasShadow)
              {
               double sdSh = SdfRoundedBox(dx, dy - 1.5, cx, cy, hw, hh, rr);
               if(sdSh < 2.5)
                 {
                  double sc = Clamp01((2.5 - sdSh) / 3.0);
                  dst = BlendOver(dst, shadowArgb, sc * sc);
                 }
              }
            double sdf = SdfRoundedBox(dx, dy, cx, cy, hw, hh, rr);
            if(sdf < 0.5)
              {
               double outerCov = Clamp01(0.5 - sdf);
               double innerCov = hasBd ? Clamp01(-0.5 - sdf) : outerCov;
               double bdCov    = hasBd ? MathMax(0.0, outerCov - innerCov) : 0.0;
               uint fill = (hasAccent && px < accX) ? accentArgb : rowFill;
               dst = BlendShapePixel(dst, fill, bdArgb, innerCov, bdCov);
              }
            m_pixels[rowOff + px] = dst;
           }
        }
     }

   void              DrawRoundedPill(const int x, const int y, const int w, const int h,
                                     const int r, const uint bgArgb, const uint bdArgb)
     {
      DrawRoundedCard(x, y, w, h, r, bgArgb, bdArgb, 0, 0, 0, 0, 0, 0);
     }

   void              SetFont(const string name, const int size, const uint flags = 0)
     {
      int mtSize = (size > 0) ? (-size * 10) : size;
      FontSet(name, mtSize, flags, 0);
     }

   void              Text(const int x, const int y, const string s, const uint argb,
                          const uint align = TA_LEFT | TA_TOP)
     {
      TextOut(x, y, s, argb, align);
     }

   void              MeasureText(const string s, int &w, int &h)
     {
      TextSize(s, w, h);
     }

   void              FillRect(const int x, const int y, const int w, const int h, const uint argb)
     {
      if(w <= 0 || h <= 0 || m_width <= 0 || m_height <= 0)
         return;
      int x1 = MathMax(0, x);
      int y1 = MathMax(0, y);
      int x2 = MathMin(m_width - 1, x + w - 1);
      int y2 = MathMin(m_height - 1, y + h - 1);
      if(x2 < x1 || y2 < y1)
         return;
      FillRectangle(x1, y1, x2, y2, argb);
     }

   // Alpha-blending rectangle fill (safe during card fade animations)
   void              BlendRect(const int x, const int y, const int w, const int h, const uint argb)
     {
      if(w <= 0 || h <= 0 || m_width <= 0 || m_height <= 0 || ((argb >> 24) == 0))
         return;
      int x1 = MathMax(0, x);
      int y1 = MathMax(0, y);
      int x2 = MathMin(m_width - 1, x + w - 1);
      int y2 = MathMin(m_height - 1, y + h - 1);
      if(x2 < x1 || y2 < y1)
         return;
      for(int py = y1; py <= y2; py++)
        {
         int rowOff = py * m_width;
         for(int px = x1; px <= x2; px++)
            m_pixels[rowOff + px] = BlendOver(m_pixels[rowOff + px], argb, 1.0);
        }
     }

   void              Flush(void)
     {
      Update(false);
     }
  };

//+------------------------------------------------------------------+
void SchDeleteAll()
  {
   ObjectsDeleteAll(0, SCH_PREFIX);
  }

#endif // __SESCHART_CORE_MQH__
