//+------------------------------------------------------------------+
//|                                              SesChart/Panel.mqh  |
//|  Unified top-right dark slate card combining:                    |
//|   - Header: Symbol TF · live Countdown + Mode toggle + Collapse  |
//|   - PANEL_AUTO: Index/Oil -> IMM; FX -> instant 0ms CSM globals  |
//|   - Optional FMM mode (single-symbol M15+H1 momentum)            |
//|   - Today's Fibonacci pivot hit status (DailyPivotHit.mqh)       |
//+------------------------------------------------------------------+
#ifndef __SESCHART_PANEL_MQH__
#define __SESCHART_PANEL_MQH__

#include "SesChartCore.mqh"
#include "SesChartCountdown.mqh"
#include "SesChartStopLine.mqh"
#include <IndexSessions.mqh>
#include <DailyPivotHit.mqh>

// Internal defaults required by IndexMomentumCore.mqh & IndexCashTrend.mqh (no input clutter)
enum ENUM_SCH_IMM_TFMODE { IMM_TF_FIXED = 0, IMM_TF_CHART = 1 };
const ENUM_SCH_IMM_TFMODE InpTFMode        = IMM_TF_FIXED;
const ENUM_TIMEFRAMES     InpTimeframe     = PERIOD_M15;
const ENUM_TIMEFRAMES     InpConfirmTF     = PERIOD_H1;
const bool                InpUseMTF        = true;
const int                 InpROCPeriod     = 14;
const int                 InpATRPeriod     = 14;
const int                 InpSmoothPeriod  = 3;
const int                 InpADXPeriod     = 14;
const int                 InpADXSlope      = 3;
const double              InpADXTrend      = 23.0;
const int                 InpExtEMA        = 50;
const double              InpStretchEarly  = 3.0;
const double              InpStretchMax    = 5.5;
const double              InpMinValue      = 0.5;
const double              InpPrimaryWeight = 0.65;
const int                 InpRangeMinutes  = 30;

#include <IndexMomentumCore.mqh>
#include <IndexCashTrend.mqh>

enum ENUM_SCH_PANEL_MODE
  {
   SCH_PANEL_AUTO  = 0,  // Auto (Index/Oil -> IMM, FX -> CSM globals)
   SCH_PANEL_CSM   = 1,  // Currency Strength (instant from SES globals)
   SCH_PANEL_FMM   = 2,  // FX Momentum (single-symbol M15+H1)
   SCH_PANEL_INDEX = 3,  // Index Momentum + Cash Trend
   SCH_PANEL_NONE  = 4   // Off
  };

#define SCH_PN_ROWS 5

// Config
ENUM_SCH_PANEL_MODE g_pnActiveMode = SCH_PANEL_CSM;
bool                g_pnIsIndex    = false;
bool                g_pnCollapsed  = false;
int                 g_pnMarginX    = 10;
int                 g_pnMarginY    = 18;
int                 g_pnFontSize   = 9;
double              g_pnMinSpread  = 1.0;

// Cached momentum state (only allocated when FMM or INDEX mode is active)
IMC_State   g_pnImc;
ICT_State   g_pnIct;
IXS_Session g_pnSess;
bool        g_pnImcReady   = false;
datetime    g_pnLastCalc   = 0;
string      g_pnLastCdTxt  = "";
color       g_pnLastCdClr  = clrSilver;

// Parsed base/quote for CSM globals
string      g_pnBase       = "";
string      g_pnQuote      = "";

//+------------------------------------------------------------------+
void SchPnParseCurrencies(const string sym, string &base, string &quote)
  {
   string s = sym;
   StringToUpper(s);
   base  = "";
   quote = "";
   if(StringLen(s) < 6)
      return;
   string known[12] = {"USD","EUR","GBP","JPY","AUD","NZD","CAD","CHF","SGD","MXN","XAU","XAG"};
   string b = StringSubstr(s, 0, 3);
   string q = StringSubstr(s, 3, 3);
   bool bOk = false, qOk = false;
   for(int i = 0; i < 12; i++)
     {
      if(known[i] == b) bOk = true;
      if(known[i] == q) qOk = true;
     }
   if(bOk && qOk)
     {
      base  = b;
      quote = q;
     }
  }

//+------------------------------------------------------------------+
void SchPnEnsureImc()
  {
   if(g_pnImcReady)
      return;
   g_useMTF   = true;
   g_chartTF  = false;
   g_roc      = 14;
   g_atrN     = 14;
   g_smooth   = 3;
   g_adxSlope = 3;
   g_w        = 0.65;
   IMC_Setup();
   IMC_Reset(g_pnImc);
   IMC_CreateHandles(g_pnImc, _Symbol);
   ICT_Reset(g_pnIct);
   int ki = IXS_IndexOfSymbol(_Symbol);
   IXS_ResetSession(g_pnSess);
   if(ki >= 0)
      ParseSessSpec(g_kSess[ki], g_pnSess);
   g_pnImcReady = true;
  }

//+------------------------------------------------------------------+
void SchPnDeinit()
  {
   if(g_pnImcReady)
     {
      IMC_Release(g_pnImc);
      g_pnImcReady = false;
     }
  }

//+------------------------------------------------------------------+
void SchPnInit(const ENUM_SCH_PANEL_MODE mode, const int mx, const int my,
               const int fontSz, const double minSpread)
  {
   g_pnMarginX   = mx;
   g_pnMarginY   = my;
   g_pnFontSize  = fontSz;
   g_pnMinSpread = minSpread;
   g_pnCollapsed = false;
   g_pnLastCalc  = 0;
   g_pnImcReady  = false;

   g_pnIsIndex = (IXS_IndexOfSymbol(_Symbol) >= 0);
   SchPnParseCurrencies(_Symbol, g_pnBase, g_pnQuote);

   if(mode == SCH_PANEL_AUTO)
      g_pnActiveMode = g_pnIsIndex ? SCH_PANEL_INDEX : SCH_PANEL_CSM;
   else
      g_pnActiveMode = mode;
  }

//+------------------------------------------------------------------+
string SchPnModeTag()
  {
   switch(g_pnActiveMode)
     {
      case SCH_PANEL_CSM:   return("CSM");
      case SCH_PANEL_FMM:   return("FMM");
      case SCH_PANEL_INDEX: return("IMM");
      default:              return("OFF");
     }
  }

//+------------------------------------------------------------------+
void SchPnHideBody()
  {
   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      SchHideObj("SCH_PN_K" + IntegerToString(i));
      SchHideObj("SCH_PN_V" + IntegerToString(i));
     }
  }

//+------------------------------------------------------------------+
void SchPnHideAll()
  {
   SchHideObj("SCH_PN_BG");
   SchHideObj("SCH_PN_ACC");
   SchHideObj("SCH_PN_DIV");
   SchHideObj("SCH_PN_HD");
   SchHideObj("SCH_PN_CD");
   SchHideObj("SCH_PN_MODE");
   SchHideObj("SCH_PN_MIN");
   SchPnHideBody();
  }

//+------------------------------------------------------------------+
string SchPnPivotText(const int dir, color &outClr)
  {
   int level = 0;
   double pp = 0.0, ext = 0.0, lv[3];
   if(!PivotHit(_Symbol, dir >= 0 ? 1 : -1, level, pp, lv, ext))
     {
      outClr = SCH_CLR_DIM;
      return("loading...");
     }
   if(level == 0)
     {
      outClr = SCH_CLR_BULL;
      return("clear (room to R/S)");
     }
   string tag = (dir >= 0) ? ("R" + IntegerToString(level)) : ("S" + IntegerToString(level));
   outClr = (level >= 3) ? SCH_CLR_BEAR : (level == 2 ? SCH_CLR_WARN : SCH_CLR_MUTED);
   return(level >= 3 ? (tag + " HIT (extended)") : (tag + " reached"));
  }

//+------------------------------------------------------------------+
bool SchPnUpdate(const bool force = false)
  {
   if(g_pnActiveMode == SCH_PANEL_NONE)
     {
      if(force)
        {
         SchPnHideAll();
         return(true);
        }
      return(false);
     }

   datetime now = TimeLocal();
   string cdTxt = SchCdText();
   color  cdClr = SchCdColor();
   bool   cdChg = (cdTxt != g_pnLastCdTxt || cdClr != g_pnLastCdClr);
   bool   needBody = force || (now - g_pnLastCalc >= 5);

   if(!cdChg && !needBody)
      return(false);

   double cw = 7.5;
   int    lh = 15;
   SchMeasureFont(g_pnFontSize, cw, lh);

   int chartW = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   if(chartW < 200) chartW = 800;

   int padX  = 10;
   int padY  = 6;
   int btnH  = lh + 6;
   int hdH   = btnH + 10;
   int rowH  = lh + 6;
   int y0    = g_pnMarginY;

   int modeW = (int)MathCeil(5 * cw) + 8;
   int minW  = (int)MathCeil(3 * cw) + 6;
   string hd = _Symbol + " " + SchTfName(_Period);
   int hdTxtW = (int)MathCeil((StringLen(hd) + 1) * cw);
   int cdTxtW = (int)MathCeil((MathMax(StringLen(cdTxt), 5) + 1) * cw);

   // Fast path: only countdown text changed (keep full layout if length changed so width adjusts)
   if(!needBody && StringLen(cdTxt) == StringLen(g_pnLastCdTxt) && ObjectFind(0, "SCH_PN_CD") >= 0)
     {
      g_pnLastCdTxt = cdTxt;
      g_pnLastCdClr = cdClr;
      ObjectSetInteger(0, "SCH_PN_CD", OBJPROP_COLOR, cdClr);
      if(ObjectGetString(0, "SCH_PN_CD", OBJPROP_TEXT) != cdTxt)
         ObjectSetString(0, "SCH_PN_CD", OBJPROP_TEXT, cdTxt);
      return(true);
     }

   g_pnLastCalc  = now;
   g_pnLastCdTxt = cdTxt;
   g_pnLastCdClr = cdClr;

   string kTxt[SCH_PN_ROWS];
   string vTxt[SCH_PN_ROWS];
   color  vClr[SCH_PN_ROWS];
   int    nRows = 0;

   if(!g_pnCollapsed)
     {
      if(g_pnActiveMode == SCH_PANEL_CSM)
        {
         double gvTime = GlobalVariableCheck("CSM_SC_TIME") ? GlobalVariableGet("CSM_SC_TIME") : 0.0;
         bool fresh = (gvTime > 0.0 && MathAbs((double)now - gvTime) <= 180.0);
         string gvB = "CSM_SC_" + g_pnBase;
         string gvQ = "CSM_SC_" + g_pnQuote;

         if(g_pnBase == "" || g_pnQuote == "")
           {
            kTxt[0] = "CSM"; vTxt[0] = "not an FX pair"; vClr[0] = SCH_CLR_MUTED;
            nRows = 1;
           }
         else if(!fresh || !GlobalVariableCheck(gvB) || !GlobalVariableCheck(gvQ))
           {
            kTxt[0] = "CSM"; vTxt[0] = "waiting for SES..."; vClr[0] = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sb = GlobalVariableGet(gvB);
            double sq = GlobalVariableGet(gvQ);
            double gap = sb - sq;
            int dir = (gap >= g_pnMinSpread) ? 1 : (gap <= -g_pnMinSpread ? -1 : 0);

            kTxt[0] = g_pnBase + " / " + g_pnQuote;
            vTxt[0] = StringFormat("%+.2f / %+.2f", sb, sq);
            vClr[0] = SCH_CLR_TEXT;

            kTxt[1] = "Spread";
            vTxt[1] = StringFormat("%+.2f  %s", gap,
                                   dir > 0 ? "BUY" : (dir < 0 ? "SELL" : "FLAT"));
            vClr[1] = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);

            color pClr = SCH_CLR_MUTED;
            kTxt[2] = "Pivot";
            if(dir == 0)
               vTxt[2] = "neutral (flat)";
            else
               vTxt[2] = SchPnPivotText(dir, pClr);
            vClr[2] = pClr;
            nRows = 3;
           }
        }
      else if(g_pnActiveMode == SCH_PANEL_FMM || g_pnActiveMode == SCH_PANEL_INDEX)
        {
         SchPnEnsureImc();
         IMC_CalcMomentum(g_pnImc, _Symbol);
         if(!g_pnImc.primOk)
           {
            kTxt[0] = SchPnModeTag(); vTxt[0] = "loading bars..."; vClr[0] = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sc = g_pnImc.value;
            int dir = (sc > 0.25) ? 1 : (sc < -0.25 ? -1 : 0);
            kTxt[0] = "Score";
            vTxt[0] = StringFormat("%+.2f  %s", sc,
                                   dir > 0 ? "BULL" : (dir < 0 ? "BEAR" : "FLAT"));
            vClr[0] = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);

            kTxt[1] = "M15 / H1";
            vTxt[1] = StringFormat("%+.2f / %s", g_pnImc.vPrim,
                                   g_pnImc.confOk ? StringFormat("%+.2f", g_pnImc.vConf) : "--");
            vClr[1] = SCH_CLR_TEXT;

            color pClr = SCH_CLR_MUTED;
            kTxt[2] = "Pivot";
            if(dir == 0)
               vTxt[2] = "neutral (flat)";
            else
               vTxt[2] = SchPnPivotText(dir, pClr);
            vClr[2] = pClr;
            nRows = 3;

            if(g_pnActiveMode == SCH_PANEL_INDEX && g_pnSess.hasSess)
              {
               g_now = TimeTradeServer();
               UpdateServerOffset();
               UpdateSession(g_pnSess, _Symbol);
               ICT_Update(g_pnIct, _Symbol, g_pnSess);
               kTxt[3] = "Today";
               vTxt[3] = ICT_Text(g_pnIct);
               vClr[3] = (g_pnIct.dir > 0) ? SCH_CLR_BULL : (g_pnIct.dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);
               nRows = 4;
              }
           }
        }

      // Active 2-candle Alert SL row (when an SES alert is live on this chart/TF)
      if(SchSlActive() && nRows < SCH_PN_ROWS)
        {
         double dist = SchSlDist();
         string distTxt = "";
         if(dist > 0.0)
           {
            if(!g_pnIsIndex && (_Digits == 5 || _Digits == 3))
               distTxt = StringFormat(" (%.1fp)", dist / (_Point * 10.0));
            else
               distTxt = StringFormat(" (%.1f)", dist);
           }
         kTxt[nRows] = (SchSlDir() < 0) ? "SL (SELL)" : "SL (BUY)";
         vTxt[nRows] = DoubleToString(SchSlPrice(), _Digits) + distTxt;
         vClr[nRows] = (SchSlDir() < 0) ? clrOrangeRed : clrDodgerBlue;
         nRows++;
        }
     }

   // Measure exact card width dynamically (DPI-safe)
   int minHeadW = hdTxtW + 12 + cdTxtW + 10 + modeW + 6 + minW;
   int maxBodyW = 0;
   for(int i = 0; i < nRows; i++)
     {
      int rw = (int)MathCeil((StringLen(kTxt[i]) + StringLen(vTxt[i]) + 3) * cw);
      if(rw > maxBodyW) maxBodyW = rw;
     }
   int cardW = MathMax(minHeadW, maxBodyW) + padX * 2 + 4;
   int cardH = g_pnCollapsed ? hdH : (hdH + 5 + nRows * rowH + padY);
   int xLeft = MathMax(10, chartW - g_pnMarginX - cardW);

   // Card background + left accent stripe + header divider
   SchSetRect("SCH_PN_BG",  CORNER_LEFT_UPPER, xLeft, y0, cardW, cardH, SCH_CLR_BG, SCH_CLR_CARD_BD, 1);
   SchSetRect("SCH_PN_ACC", CORNER_LEFT_UPPER, xLeft, y0, 3, cardH, SCH_CLR_ACCENT, SCH_CLR_ACCENT, 0);
   if(!g_pnCollapsed)
      SchSetRect("SCH_PN_DIV", CORNER_LEFT_UPPER, xLeft + 3, y0 + hdH, cardW - 4, 1, SCH_CLR_DIV, SCH_CLR_DIV, 0);
   else
      SchHideObj("SCH_PN_DIV");

   // Header items positioned cleanly left-to-right / right-to-left
   int btnY  = y0 + (hdH - btnH) / 2;
   int txtY  = y0 + (hdH - lh) / 2;
   int xMin  = xLeft + cardW - padX - minW;
   int xMode = xMin - 6 - modeW;
   int xCd   = xMode - 10;

   SchSetLabel("SCH_PN_HD", CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER,
               xLeft + padX + 3, txtY, hd, SCH_CLR_TEXT, g_pnFontSize, "Consolas Bold");
   SchSetLabel("SCH_PN_CD", CORNER_LEFT_UPPER, ANCHOR_RIGHT_UPPER,
               xCd, txtY, cdTxt, cdClr, g_pnFontSize, "Consolas Bold");
   SchSetButton("SCH_PN_MODE", CORNER_LEFT_UPPER, xMode, btnY, modeW, btnH,
                SchPnModeTag(), SCH_CLR_ACCENT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                MathMax(7, g_pnFontSize - 1), "Consolas", "Switch panel mode");
   SchSetButton("SCH_PN_MIN", CORNER_LEFT_UPPER, xMin, btnY, minW, btnH,
                g_pnCollapsed ? "+" : "-", SCH_CLR_TEXT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                MathMax(7, g_pnFontSize - 1), "Consolas Bold", g_pnCollapsed ? "Expand panel" : "Collapse panel");

   // Body rows
   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      string kn = "SCH_PN_K" + IntegerToString(i);
      string vn = "SCH_PN_V" + IntegerToString(i);
      if(g_pnCollapsed || i >= nRows)
        {
         SchHideObj(kn);
         SchHideObj(vn);
         continue;
        }
      int ry = y0 + hdH + 5 + i * rowH;
      SchSetLabel(kn, CORNER_LEFT_UPPER, ANCHOR_LEFT_UPPER,
                  xLeft + padX + 3, ry, kTxt[i], SCH_CLR_MUTED, g_pnFontSize, "Consolas");
      SchSetLabel(vn, CORNER_LEFT_UPPER, ANCHOR_RIGHT_UPPER,
                  xLeft + cardW - padX, ry, vTxt[i], vClr[i], g_pnFontSize, "Consolas Bold");
     }

   return(true);
  }

//+------------------------------------------------------------------+
bool SchPnOnEvent(const int id, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      static int s_lastW = 0;
      int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      if(w > 0 && w != s_lastW)
        {
         s_lastW = w;
         return(SchPnUpdate(true));
        }
      return(false);
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return(false);

   if(sparam == "SCH_PN_MIN")
     {
      ObjectSetInteger(0, "SCH_PN_MIN", OBJPROP_STATE, false);
      g_pnCollapsed = !g_pnCollapsed;
      SchPnUpdate(true);
      return(true);
     }
   if(sparam == "SCH_PN_MODE")
     {
      ObjectSetInteger(0, "SCH_PN_MODE", OBJPROP_STATE, false);
      if(g_pnIsIndex)
         g_pnActiveMode = (g_pnActiveMode == SCH_PANEL_INDEX) ? SCH_PANEL_FMM : SCH_PANEL_INDEX;
      else
         g_pnActiveMode = (g_pnActiveMode == SCH_PANEL_CSM) ? SCH_PANEL_FMM : SCH_PANEL_CSM;
      g_pnLastCalc = 0;
      SchPnUpdate(true);
      return(true);
     }
   return(false);
  }

#endif // __SESCHART_PANEL_MQH__
