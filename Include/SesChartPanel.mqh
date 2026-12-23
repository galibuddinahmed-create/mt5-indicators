//+------------------------------------------------------------------+
//|                                              SesChart/Panel.mqh  |
//|  Unified top-right CCanvas Hybrid A dark slate card:             |
//|   - Rounded SDF card + soft shadow + dynamic state accent bar    |
//|   - Hybrid typography: Segoe UI labels + Consolas tabular nums   |
//|   - Micro CSM spread bar vs InpMinSpread                         |
//|   - Native MODE & MIN buttons (zorder 11) with rich tooltips     |
//|   - 180 ms ease-out collapse/expand animation via burst timer    |
//|   - Per-ChartID temp GV persistence + zen mode + DPI scaling     |
//+------------------------------------------------------------------+
#ifndef __SESCHART_PANEL_MQH__
#define __SESCHART_PANEL_MQH__

#include "SesChartCore.mqh"
#include "SesChartCountdown.mqh"
#include "SesChartStopLine.mqh"
#include "SesChartPivots.mqh"
#include <IndexSessions.mqh>
#include <DailyPivotHit.mqh>

// Internal defaults required by IndexMomentumCore.mqh & IndexCashTrend.mqh (aligned with SES/IMM)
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

#define SCH_PN_ROWS     5
#define SCH_PN_CANVAS   "SCH_PN_CANVAS"
#define SCH_PN_ANIM_MS  180

// Must match CSchCanvas::DrawRoundedCard unscaled shadow margin
#define SCH_PN_SH_L     2
#define SCH_PN_SH_R     2
#define SCH_PN_SH_T     1
#define SCH_PN_SH_B     4

// Config
ENUM_SCH_PANEL_MODE g_pnInputMode  = SCH_PANEL_AUTO;
ENUM_SCH_PANEL_MODE g_pnActiveMode = SCH_PANEL_CSM;
bool                g_pnIsIndex    = false;
bool                g_pnCollapsed  = false;
bool                g_pnZen        = false;
bool                g_pnStacked    = false;
int                 g_pnMarginX    = 10;
int                 g_pnMarginY    = 18;
int                 g_pnFontSize   = 9;
double              g_pnMinSpread  = 1.0;

// CCanvas card
CSchCanvas  g_pnCard;

// Cached momentum & layout state
IMC_State   g_pnImc;
ICT_State   g_pnIct;
IXS_Session g_pnSess;
bool        g_pnImcReady   = false;
datetime    g_pnLastCalc   = 0;
datetime    g_pnLastIctAt  = 0;
datetime    g_pnLastIctM1  = 0;
string      g_pnLastCdTxt  = "";
color       g_pnLastCdClr  = clrSilver;
int         g_pnLastW      = 0;
string      g_pnLastSig    = "";
string      g_pnLastTip    = "";
int         g_pnLastRows   = 0;

string      g_pnKTxt[SCH_PN_ROWS];
string      g_pnVTxt[SCH_PN_ROWS];
string      g_pnVTag[SCH_PN_ROWS];
bool        g_pnVMono[SCH_PN_ROWS];
color       g_pnVClr[SCH_PN_ROWS];

color       g_pnAccentClr  = SCH_CLR_ACCENT;
bool        g_pnHasBar     = false;
int         g_pnBarRow     = -1;
double      g_pnBarGap     = 0.0;
color       g_pnBarClr     = SCH_CLR_DIM;

int         g_pnLastXLeft  = -1;
int         g_pnLastY0     = -1;
int         g_pnLastCardW  = 0;
int         g_pnLastCardH  = 0;
int         g_pnLastCurH   = 0;
int         g_pnLastHdH    = 0;

// 180 ms collapse/expand animation state
bool        g_pnAnimActive      = false;
ulong       g_pnAnimStartMs     = 0;
ulong       g_pnAnimLastFrameMs = 0;
int         g_pnAnimFromH       = 0;
int         g_pnAnimToH         = 0;
int         g_pnAnimCanvasH     = 0;

// Parsed base/quote for CSM globals
string      g_pnBase        = "";
string      g_pnQuote       = "";
bool        g_pnBtnPressed  = false;

//+------------------------------------------------------------------+
//| Per-ChartID temp GV names (survive TF changes, cleaned on remove)|
//+------------------------------------------------------------------+
string SchPnGvColName()  { return("SCH_PN_COL_"  + IntegerToString(ChartID())); }
string SchPnGvModeName() { return("SCH_PN_MODE_" + IntegerToString(ChartID())); }
string SchPnGvClsName()  { return("SCH_PN_CLS_"  + IntegerToString(ChartID())); }

void SchPnSaveCol()
  {
   string gv = SchPnGvColName();
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, g_pnCollapsed ? 1.0 : 0.0);
  }

void SchPnSaveMode()
  {
   string gv = SchPnGvModeName();
   if(!GlobalVariableCheck(gv))
      GlobalVariableTemp(gv);
   GlobalVariableSet(gv, (double)g_pnActiveMode);

   string gvCls = SchPnGvClsName();
   if(!GlobalVariableCheck(gvCls))
      GlobalVariableTemp(gvCls);
   GlobalVariableSet(gvCls, g_pnIsIndex ? 1.0 : 0.0);
  }

void SchPnClearModeGvs()
  {
   string gvM = SchPnGvModeName();
   if(GlobalVariableCheck(gvM))
      GlobalVariableDel(gvM);
   string gvK = SchPnGvClsName();
   if(GlobalVariableCheck(gvK))
      GlobalVariableDel(gvK);
  }

void SchPnClearTempGvs()
  {
   string gvC = SchPnGvColName();
   if(GlobalVariableCheck(gvC))
      GlobalVariableDel(gvC);
   SchPnClearModeGvs();
  }

//+------------------------------------------------------------------+
//| Public geometry & state accessors                                |
//+------------------------------------------------------------------+
int  SchPnLeft()        { return((g_pnZen || g_pnActiveMode == SCH_PANEL_NONE || g_pnLastCardW <= 0) ? 0 : g_pnLastXLeft); }
int  SchPnBottom()      { return((g_pnZen || g_pnActiveMode == SCH_PANEL_NONE || g_pnLastCurH  <= 0) ? 0 : (g_pnLastY0 + g_pnLastCurH)); }
bool SchPnIsStacked()   { return(!g_pnZen && g_pnActiveMode != SCH_PANEL_NONE && g_pnStacked); }
bool SchPnIsAnimating() { return(g_pnAnimActive); }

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
//| Exact pixel measurement matching CCanvas::FontSet (48-slot cache)|
//+------------------------------------------------------------------+
void SchPnMeasureStr(const string font, const int fontSz, const uint flags,
                     const string s, int &w, int &h)
  {
   if(StringLen(s) == 0)
     {
      w = 0;
      h = 0;
      return;
     }

   static string s_keys[48];
   static int    s_ws[48];
   static int    s_hs[48];
   static int    s_cnt  = 0;
   static int    s_next = 0;

   string key = DoubleToString(SchDpiScale(), 2) + "|" + font + "|" +
                IntegerToString(fontSz) + "|" + IntegerToString((int)flags) + "|" + s;
   for(int i = 0; i < s_cnt; i++)
     {
      if(s_keys[i] == key)
        {
         w = s_ws[i];
         h = s_hs[i];
         return;
        }
     }

   uint uw = 0, uh = 0;
   TextSetFont(font, -fontSz * 10, flags, 0);
   if(TextGetSize(s, uw, uh) && uh > 0)
     {
      w = (int)uw;
      h = (int)uh;
     }
   else
     {
      double cw = 7.0;
      SchMeasureFontFace(font, fontSz, cw, h);
      w = (int)MathCeil(StringLen(s) * cw);
     }

   s_keys[s_next] = key;
   s_ws[s_next]   = w;
   s_hs[s_next]   = h;
   s_next = (s_next + 1) % 48;
   if(s_cnt < 48)
      s_cnt++;
  }

//+------------------------------------------------------------------+
//| Creates only ATR handles (needMoveState=false skips iADX & iMA). |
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
   if(!IMC_CreateHandles(g_pnImc, _Symbol, false))
     {
      IMC_Release(g_pnImc);
      g_pnImcReady = false;
      return;
     }
   ICT_Reset(g_pnIct);
   int ki = IXS_IndexOfSymbol(_Symbol);
   IXS_ResetSession(g_pnSess);
   if(ki >= 0)
      ParseSessSpec(g_kSess[ki], g_pnSess);
   g_pnLastIctAt = 0;
   g_pnLastIctM1 = 0;
   g_pnImcReady  = true;
  }

//+------------------------------------------------------------------+
void SchPnDeinit(const int reason = 0)
  {
   g_pnAnimActive = false;
   g_pnCard.Destroy();
   if(g_pnImcReady)
     {
      IMC_Release(g_pnImc);
      g_pnImcReady = false;
     }
   if(reason == REASON_REMOVE || reason == REASON_CLOSE || reason == REASON_PROGRAM)
      SchPnClearTempGvs();
   else if(reason == REASON_PARAMETERS)
      SchPnClearModeGvs();
  }

//+------------------------------------------------------------------+
void SchPnInit(const ENUM_SCH_PANEL_MODE mode, const int mx, const int my,
               const int fontSz, const double minSpread, const int chartWInit = 0)
  {
   g_pnInputMode   = mode;
   g_pnMarginX     = mx;
   g_pnMarginY     = my;
   g_pnFontSize    = fontSz;
   g_pnMinSpread   = minSpread;
   g_pnCollapsed   = false;
   g_pnZen         = false;
   g_pnStacked     = false;
   g_pnLastCalc    = 0;
   g_pnLastIctAt   = 0;
   g_pnLastIctM1   = 0;
   g_pnImcReady    = false;
   g_pnLastW       = (chartWInit > 0) ? chartWInit : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   g_pnLastSig     = "";
   g_pnLastTip     = "";
   g_pnLastRows    = 0;
   g_pnLastXLeft   = -1;
   g_pnLastY0      = -1;
   g_pnLastCardW   = 0;
   g_pnLastCardH   = 0;
   g_pnLastCurH    = 0;
   g_pnLastHdH     = 0;
   g_pnLastCdTxt   = "";
   g_pnLastCdClr   = clrSilver;
   g_pnAccentClr   = SCH_CLR_ACCENT;
   g_pnHasBar      = false;
   g_pnBarRow      = -1;
   g_pnBarGap      = 0.0;
   g_pnBarClr      = SCH_CLR_DIM;
   g_pnAnimActive      = false;
   g_pnAnimStartMs     = 0;
   g_pnAnimLastFrameMs = 0;
   g_pnAnimFromH       = 0;
   g_pnAnimToH         = 0;
   g_pnAnimCanvasH     = 0;

   g_pnIsIndex = (IXS_IndexOfSymbol(_Symbol) >= 0);
   g_pnBtnPressed = false;
   SchPnParseCurrencies(_Symbol, g_pnBase, g_pnQuote);

   if(mode == SCH_PANEL_AUTO)
      g_pnActiveMode = g_pnIsIndex ? SCH_PANEL_INDEX : SCH_PANEL_CSM;
   else
      g_pnActiveMode = mode;

   // Restore per-ChartID layout across TF changes (respect explicit OFF input)
   string gvCol = SchPnGvColName();
   if(GlobalVariableCheck(gvCol))
      g_pnCollapsed = (GlobalVariableGet(gvCol) >= 0.5);

   if(mode != SCH_PANEL_NONE)
     {
      string gvMode = SchPnGvModeName();
      string gvCls  = SchPnGvClsName();
      if(GlobalVariableCheck(gvMode))
        {
         bool clsOk = (!GlobalVariableCheck(gvCls) ||
                       ((GlobalVariableGet(gvCls) >= 0.5) == g_pnIsIndex));
         if(clsOk)
           {
            int saved = (int)MathRound(GlobalVariableGet(gvMode));
            if(saved == SCH_PANEL_CSM || saved == SCH_PANEL_FMM || saved == SCH_PANEL_INDEX)
               g_pnActiveMode = (ENUM_SCH_PANEL_MODE)saved;
           }
         else
            SchPnClearModeGvs();
        }
     }

   for(int i = 0; i < SCH_PN_ROWS; i++)
     {
      g_pnKTxt[i]  = "";
      g_pnVTxt[i]  = "";
      g_pnVTag[i]  = "";
      g_pnVMono[i] = false;
      g_pnVClr[i]  = SCH_CLR_TEXT;
     }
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
string SchPnModeFullName(const ENUM_SCH_PANEL_MODE m)
  {
   switch(m)
     {
      case SCH_PANEL_CSM:   return("CSM (Currency Strength Meter)");
      case SCH_PANEL_FMM:   return("FMM (FX Momentum M15+H1)");
      case SCH_PANEL_INDEX: return("IMM (Index Momentum + Cash Trend)");
      default:              return("OFF");
     }
  }

//+------------------------------------------------------------------+
ENUM_SCH_PANEL_MODE SchPnNextMode()
  {
   if(g_pnIsIndex)
      return((g_pnActiveMode == SCH_PANEL_INDEX) ? SCH_PANEL_FMM : SCH_PANEL_INDEX);

   // Non-index symbols: handle explicit InpPanelMode=INDEX cleanly
   if(g_pnActiveMode == SCH_PANEL_CSM)
      return(SCH_PANEL_FMM);
   if(g_pnActiveMode == SCH_PANEL_FMM)
      return((g_pnInputMode == SCH_PANEL_INDEX) ? SCH_PANEL_INDEX : SCH_PANEL_CSM);
   if(g_pnActiveMode == SCH_PANEL_INDEX)
      return(SCH_PANEL_CSM);
   return(SCH_PANEL_CSM);
  }

//+------------------------------------------------------------------+
string SchPnModeTooltip()
  {
   ENUM_SCH_PANEL_MODE nxt = SchPnNextMode();
   return(SchPnModeFullName(g_pnActiveMode) + "\nClick to switch to " + SchPnModeFullName(nxt));
  }

//+------------------------------------------------------------------+
string SchPnCardTooltip()
  {
   string tip = _Symbol + " " + SchTfName(_Period) + " — " + SchPnModeFullName(g_pnActiveMode);
   if(g_pnActiveMode == SCH_PANEL_CSM)
     {
      tip += StringFormat("\nSource: SES globals (180s max age)\nBUY/SELL cutoff: \x00B1%.2f spread", g_pnMinSpread);
     }
   else if(g_pnActiveMode == SCH_PANEL_FMM)
     {
      tip += "\nWeighted ROC/ATR momentum: M15 (65%) + H1 (35%)";
     }
   else if(g_pnActiveMode == SCH_PANEL_INDEX)
     {
      if(g_pnSess.hasSess)
         tip += "\n" + ICT_Tip(g_pnIct, _Symbol, _Symbol);
      else
         tip += "\nWeighted ROC/ATR momentum: M15 (65%) + H1 (35%)";
     }
   if(SchSlActive())
     {
      string side = (SchSlDir() < 0) ? "SELL" : "BUY";
      tip += StringFormat("\nAlert Stop (%s): %s", side, DoubleToString(SchSlPrice(), _Digits));
     }
   return(tip);
  }

//+------------------------------------------------------------------+
void SchPnHideAll()
  {
   g_pnCard.Hide();
   SchHideObj("SCH_PN_MODE");
   SchHideObj("SCH_PN_MIN");
   g_pnLastSig = "";
  }

//+------------------------------------------------------------------+
string SchPnPivotText(const int dir, color &outClr)
  {
   int level = 0;
   double pp = 0.0, ext = 0.0, lv[3];
   if(!PivotHit(_Symbol, dir >= 0 ? 1 : -1, level, pp, lv, ext))
     {
      outClr = SCH_CLR_DIM;
      return("load...");
     }
   if(level == 0)
     {
      outClr = SCH_CLR_BULL;
      return("clear");
     }
   string tag = (dir >= 0) ? ("R" + IntegerToString(level)) : ("S" + IntegerToString(level));
   outClr = (level >= 3) ? SCH_CLR_BEAR : (level == 2 ? SCH_CLR_WARN : SCH_CLR_MUTED);
   return(level >= 3 ? (tag + " ext") : tag);
  }

//+------------------------------------------------------------------+
//| Effective compact font size (default InpPanelFont=9 -> 7 pt)     |
//+------------------------------------------------------------------+
int SchPnEffFont()
  {
   return(MathMax(6, g_pnFontSize - 2));
  }

//+------------------------------------------------------------------+
//| Compute scaled layout metrics and target card dimensions         |
//+------------------------------------------------------------------+
void SchPnCalcLayout(const int chartWIn, const string cdTxt,
                     int &xLeft, int &y0, int &cardW, int &fullH,
                     int &hdH, int &btnH, int &modeW, int &minW,
                     int &padX, int &padY, int &rowH, int &lhUi, int &lhNum,
                     int &accentW, int &barH, int &barGap, int &tagGap)
  {
   int chartW = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
   if(chartW < SchS(200)) chartW = SchS(800);

   int fs    = SchPnEffFont();
   int btnFs = MathMax(6, fs);
   int tmpW = 0, tmpH = 0;
   // Measure static monospace probe only so dynamic countdown/values never thrash cache
   string cdProbe = (PeriodSeconds(_Period) < 3600) ? "00:00" : "00:00:00";
   int probeLen = StringLen(cdProbe);
   SchPnMeasureStr("Segoe UI Semibold", fs, 0, "Ag", tmpW, lhUi);
   SchPnMeasureStr("Consolas", fs, FW_BOLD, cdProbe, tmpW, lhNum);
   int monoCharW = 0;
   SchPnMeasureStr("Consolas", fs, FW_BOLD, "0", monoCharW, tmpH);
   int cdMinW = tmpW;
   int cdLen  = StringLen(cdTxt);
   if(cdLen > probeLen && monoCharW > 0)
      cdMinW = MathMax(cdMinW, monoCharW * cdLen);

   padX    = MathMax(4, SchS(6));
   padY    = MathMax(3, SchS(4));
   accentW = MathMax(2, SchS(2));
   btnH    = MathMax(lhUi + SchS(3), SchS(14));
   hdH     = btnH + MathMax(4, SchS(5));
   rowH    = MathMax(MathMax(lhUi, lhNum) + SchS(2), SchS(13));
   barH    = MathMax(2, SchS(3));
   barGap  = MathMax(2, SchS(3));
   tagGap  = MathMax(3, SchS(4));

   // Stable mode button width across CSM / FMM / IMM
   int mW1 = 0, mW2 = 0, mW3 = 0;
   SchPnMeasureStr("Segoe UI Semibold", btnFs, 0, "CSM", mW1, tmpH);
   SchPnMeasureStr("Segoe UI Semibold", btnFs, 0, "FMM", mW2, tmpH);
   SchPnMeasureStr("Segoe UI Semibold", btnFs, 0, "IMM", mW3, tmpH);
   modeW = MathMax(SchS(28), MathMax(mW1, MathMax(mW2, mW3)) + SchS(6));
   minW  = MathMax(SchS(14), btnH);

   string hd = _Symbol + " " + SchTfName(_Period);
   int hdTxtW = 0;
   SchPnMeasureStr("Segoe UI Semibold", fs, 0, hd, hdTxtW, tmpH);

   int minHeadW = accentW + padX + hdTxtW + SchS(8) + cdMinW + SchS(6) + modeW + SchS(4) + minW + padX;
   int maxBodyW = 0;
   // Keep body width during collapse animation so fading rows never clip horizontally
   int widthRows = (g_pnCollapsed && !g_pnAnimActive) ? 0 : g_pnLastRows;
   int hRows     = g_pnCollapsed ? 0 : g_pnLastRows;
   int bodyH     = 0;

   for(int i = 0; i < widthRows; i++)
     {
      int kw = 0, vw = 0, tw = 0;
      SchPnMeasureStr("Segoe UI", fs, 0, g_pnKTxt[i], kw, tmpH);
      if(g_pnVMono[i])
         vw = monoCharW * StringLen(g_pnVTxt[i]);
      else
         SchPnMeasureStr("Segoe UI Semibold", fs, 0, g_pnVTxt[i], vw, tmpH);
      if(StringLen(g_pnVTag[i]) > 0)
        {
         SchPnMeasureStr("Segoe UI Semibold", fs, 0, g_pnVTag[i], tw, tmpH);
         tw += tagGap;
        }
      int rw = kw + SchS(10) + vw + tw;
      if(rw > maxBodyW) maxBodyW = rw;
     }

   for(int i = 0; i < hRows; i++)
     {
      bodyH += rowH;
      if(g_pnHasBar && i == g_pnBarRow)
         bodyH += barH + barGap;
     }

   int innerMinBody = maxBodyW + accentW + padX * 2;
   cardW = MathMax(minHeadW, innerMinBody);
   fullH = g_pnCollapsed ? hdH : (hdH + SchS(3) + bodyH + padY);

   int mxS = MathMax(SCH_PN_SH_R, SchS(g_pnMarginX));
   int myS = MathMax(SCH_PN_SH_T, SchS(g_pnMarginY));
   int minLeft = MathMax(SCH_PN_SH_L, SchS(10));
   xLeft = MathMax(minLeft, chartW - mxS - cardW);
   y0    = MathMax(SCH_PN_SH_T, myS);
   g_pnStacked = false;

   // Responsive narrow-chart stacking below top-left card
   int pvR = SchPvRight();
   int pvB = SchPvBottom();
   if(pvR > 0 && xLeft < pvR + SchS(6))
     {
      xLeft = minLeft;
      y0    = MathMax(SCH_PN_SH_T, pvB + SchS(4));
      g_pnStacked = true;
     }
  }

//+------------------------------------------------------------------+
//| Paint CCanvas Hybrid A card at explicit height curCardH          |
//+------------------------------------------------------------------+
bool SchPnRenderFrame(const int chartWIn, const string cdTxt, const color cdClr,
                      const int curCardHOverride, const int canvasHOverride,
                      const bool force)
  {
   if(g_pnZen || g_pnActiveMode == SCH_PANEL_NONE)
     {
      SchPnHideAll();
      return(true);
     }

   int xLeft, y0, cardW, fullH, hdH, btnH, modeW, minW;
   int padX, padY, rowH, lhUi, lhNum, accentW, barH, barGap, tagGap;
   SchPnCalcLayout(chartWIn, cdTxt, xLeft, y0, cardW, fullH, hdH, btnH, modeW, minW,
                   padX, padY, rowH, lhUi, lhNum, accentW, barH, barGap, tagGap);

   int curCardH = (curCardHOverride > 0) ? curCardHOverride : fullH;
   int nRows    = g_pnLastRows;
   bool showBody = (curCardH > hdH + SchS(2) && nRows > 0);

   string sig = StringFormat("%d|%d|%d|%d|%d|%d|%s|%d|%d|%d|",
                             xLeft, y0, cardW, curCardH, g_pnCollapsed ? 1 : 0,
                             g_pnHasBar ? (int)MathRound(g_pnBarGap * 100.0) : -99999,
                             cdTxt, (int)cdClr, (int)g_pnAccentClr, (int)g_pnActiveMode);
   if(showBody)
     {
      for(int i = 0; i < nRows; i++)
         sig += g_pnKTxt[i] + "=" + g_pnVTxt[i] + "#" + g_pnVTag[i] + ":" + IntegerToString((int)g_pnVClr[i]) + "|";
     }

   if(!force && !g_pnAnimActive && sig == g_pnLastSig &&
      xLeft == g_pnLastXLeft && y0 == g_pnLastY0 &&
      cardW == g_pnLastCardW && curCardH == g_pnLastCurH)
      return(false);

   g_pnLastSig   = sig;
   g_pnLastXLeft = xLeft;
   g_pnLastY0    = y0;
   g_pnLastCardW = cardW;
   g_pnLastCardH = fullH;
   g_pnLastCurH  = curCardH;
   g_pnLastHdH   = hdH;

   int bmpX = xLeft - SCH_PN_SH_L;
   int bmpY = y0 - SCH_PN_SH_T;
   int bmpW = ((cardW + SCH_PN_SH_L + SCH_PN_SH_R + 15) / 16) * 16;
   int bmpH = ((canvasHOverride > 0) ? canvasHOverride : (curCardH + SCH_PN_SH_T + SCH_PN_SH_B));
   if(bmpH < curCardH + SCH_PN_SH_T + SCH_PN_SH_B)
      bmpH = curCardH + SCH_PN_SH_T + SCH_PN_SH_B;

   if(!g_pnCard.Init(SCH_PN_CANVAS, "pn_card", CORNER_LEFT_UPPER, bmpX, bmpY, bmpW, bmpH, 5, false))
      return(false);

   g_pnCard.ClearTransparent();

   int cx0    = SCH_PN_SH_L;
   int cy0    = SCH_PN_SH_T;
   int fs     = SchPnEffFont();
   int radius = MathMax(2, SchS(4));
   uint bgArgb  = g_pnCard.Argb(SCH_CLR_BG, 255);
   uint bdArgb  = g_pnCard.Argb(SCH_CLR_CARD_BD, 255);
   uint shArgb  = g_pnCard.Argb(clrBlack, 90);
   uint hdArgb  = g_pnCard.Argb(SCH_CLR_HEADER, 255);
   uint divArgb = showBody ? g_pnCard.Argb(SCH_CLR_DIV, 255) : 0;
   uint accArgb = g_pnCard.Argb(g_pnAccentClr, 255);

   g_pnCard.DrawRoundedCard(cx0, cy0, cardW, curCardH, radius,
                            bgArgb, bdArgb, shArgb,
                            hdH, hdArgb, divArgb, 0, 0);

   // Inset left accent stripe (full accentW inside 1px border, matching SCH_PV)
   int accPadY = MathMax(2, radius - 1);
   if(curCardH > accPadY * 2)
      g_pnCard.FillRect(cx0 + 1, cy0 + accPadY, accentW, curCardH - accPadY * 2, accArgb);

   // Header text: symbol + TF (Segoe UI Semibold) and countdown (Consolas Bold)
   string hd = _Symbol + " " + SchTfName(_Period);
   int hdTxtX = cx0 + accentW + padX;
   int hdTxtY = cy0 + (hdH - lhUi) / 2;
   g_pnCard.SetFont("Segoe UI Semibold", fs, 0);
   g_pnCard.Text(hdTxtX, hdTxtY, hd, g_pnCard.Argb(SCH_CLR_TEXT, 255), TA_LEFT | TA_TOP);

   int cdRightX = cx0 + cardW - padX - minW - SchS(4) - modeW - SchS(6);
   int cdTxtY   = cy0 + (hdH - lhNum) / 2;
   g_pnCard.SetFont("Consolas", fs, FW_BOLD);
   g_pnCard.Text(cdRightX, cdTxtY, cdTxt, g_pnCard.Argb(cdClr, 255), TA_RIGHT | TA_TOP);

   // Body rows with vertical clip + gentle fade during collapse/expand animation
   if(showBody)
     {
      int innerBottom = cy0 + curCardH - MathMax(2, SchS(3));
      int fadeSpan    = MathMax(4, SchS(8));
      int yCur        = cy0 + hdH + SchS(3);
      int keyX        = cx0 + accentW + padX;
      int valRightX   = cx0 + cardW - padX;

      for(int i = 0; i < nRows; i++)
        {
         int rowLh = MathMax(lhUi, lhNum);
         int rowBot = yCur + rowLh;
         if(rowBot <= innerBottom)
           {
            double fade = 1.0;
            if(g_pnAnimActive)
              {
               fade = (double)(innerBottom - (rowBot - SchS(4))) / (double)fadeSpan;
               if(fade < 0.0) fade = 0.0;
               if(fade > 1.0) fade = 1.0;
              }
            if(fade >= 0.08)
              {
               uchar a = (uchar)MathMin(255.0, MathMax(0.0, MathRound(fade * 255.0)));

               // Key label ("Segoe UI")
               g_pnCard.SetFont("Segoe UI", fs, 0);
               g_pnCard.Text(keyX, yCur + (rowH - lhUi) / 2, g_pnKTxt[i],
                             g_pnCard.Argb(SCH_CLR_MUTED, a), TA_LEFT | TA_TOP);

               // Value + optional trailing status tag (keeps numbers mono & labels UI sans)
               int tagW = 0, tagH = 0;
               bool hasTag = (StringLen(g_pnVTag[i]) > 0);
               if(hasTag)
                 {
                  g_pnCard.SetFont("Segoe UI Semibold", fs, 0);
                  g_pnCard.MeasureText(g_pnVTag[i], tagW, tagH);
                  g_pnCard.Text(valRightX, yCur + (rowH - lhUi) / 2, g_pnVTag[i],
                                g_pnCard.Argb(g_pnVClr[i], a), TA_RIGHT | TA_TOP);
                 }

               int vRight = hasTag ? (valRightX - tagW - tagGap) : valRightX;
               if(g_pnVMono[i])
                 {
                  g_pnCard.SetFont("Consolas", fs, FW_BOLD);
                  g_pnCard.Text(vRight, yCur + (rowH - lhNum) / 2, g_pnVTxt[i],
                                g_pnCard.Argb(g_pnVClr[i], a), TA_RIGHT | TA_TOP);
                 }
               else
                 {
                  g_pnCard.SetFont("Segoe UI Semibold", fs, 0);
                  g_pnCard.Text(vRight, yCur + (rowH - lhUi) / 2, g_pnVTxt[i],
                                g_pnCard.Argb(g_pnVClr[i], a), TA_RIGHT | TA_TOP);
                 }
              }
           }

         yCur += rowH;

         // Micro CSM spread bar directly under Spr row (tick kept strictly inside innerBottom)
         if(g_pnHasBar && i == g_pnBarRow)
           {
            int barBot = yCur + barH;
            if(barBot <= innerBottom - 1)
              {
               int barX = keyX;
               int barW = MathMax(20, valRightX - keyX);
               double maxRef = MathMax(0.1, g_pnMinSpread) * 2.0;
               double frac   = MathMin(1.0, MathAbs(g_pnBarGap) / maxRef);
               int fillW     = (int)MathRound(barW * frac);
               int tickX     = barX + barW / 2;

               // Track
               g_pnCard.FillRect(barX, yCur, barW, barH, g_pnCard.Argb(C'36,42,58', 255));
               // Proportional fill
               if(fillW > 0)
                  g_pnCard.FillRect(barX, yCur, fillW, barH, g_pnCard.Argb(g_pnBarClr, 255));
               // Threshold tick mark at 1.0x InpMinSpread (50% of track)
               g_pnCard.FillRect(tickX, yCur - 1, 1, barH + 2, g_pnCard.Argb(SCH_CLR_MUTED, 255));
              }
            yCur += barH + barGap;
           }
        }
     }

   g_pnCard.Flush();

   // Dynamic card tooltip (single tooltip supported by OBJ_BITMAP_LABEL)
   string tip = SchPnCardTooltip();
   if(tip != g_pnLastTip && ObjectFind(0, SCH_PN_CANVAS) >= 0)
     {
      g_pnLastTip = tip;
      ObjectSetString(0, SCH_PN_CANVAS, OBJPROP_TOOLTIP, tip);
     }

   // Native interactive mini buttons above canvas (zorder 12)
   int btnY  = y0 + (hdH - btnH) / 2;
   int xMin  = xLeft + cardW - padX - minW;
   int xMode = xMin - SchS(4) - modeW;
   int btnFs = MathMax(6, fs);

   SchSetButton("SCH_PN_MODE", CORNER_LEFT_UPPER, xMode, btnY, modeW, btnH,
                SchPnModeTag(), SCH_CLR_ACCENT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                btnFs, "Segoe UI Semibold", SchPnModeTooltip(), 12);
   SchSetButton("SCH_PN_MIN", CORNER_LEFT_UPPER, xMin, btnY, minW, btnH,
                g_pnCollapsed ? "+" : "\x2212", SCH_CLR_TEXT, SCH_CLR_BTN_BG, SCH_CLR_BTN_BD,
                btnFs, "Segoe UI Semibold",
                g_pnCollapsed ? "Expand panel (show details)" : "Collapse panel (header only)", 12);

   return(true);
  }

//+------------------------------------------------------------------+
bool SchPnDraw(const int chartWIn, const string cdTxt, const color cdClr, const bool force)
  {
   if(g_pnAnimActive)
      return(SchPnStepAnim());
   return(SchPnRenderFrame(chartWIn, cdTxt, cdClr, 0, 0, force));
  }

//+------------------------------------------------------------------+
//| Step 180 ms ease-out collapse/expand animation (~30 fps cap)     |
//+------------------------------------------------------------------+
bool SchPnStepAnim()
  {
   if(!g_pnAnimActive)
      return(false);

   ulong nowMs   = GetTickCount64();
   ulong elapsed = nowMs - g_pnAnimStartMs;
   double t = (double)elapsed / (double)SCH_PN_ANIM_MS;
   if(t >= 1.0)
     {
      g_pnAnimActive = false;
      // Single clean resize to final exact height (no lingering transparent click-block tail)
      return(SchPnRenderFrame(g_pnLastW, SchCdText(), SchCdColor(), g_pnAnimToH, 0, true));
     }

   if(nowMs - g_pnAnimLastFrameMs < 33)
      return(false);
   g_pnAnimLastFrameMs = nowMs;

   if(t < 0.0) t = 0.0;
   double inv = 1.0 - t;
   double ease = 1.0 - inv * inv * inv; // cubic ease-out
   int curH = (int)MathRound(g_pnAnimFromH + (g_pnAnimToH - g_pnAnimFromH) * ease);
   return(SchPnRenderFrame(g_pnLastW, SchCdText(), SchCdColor(), curH, g_pnAnimCanvasH, true));
  }

//+------------------------------------------------------------------+
//| Recompute cached data rows for current active mode               |
//+------------------------------------------------------------------+
void SchPnRefreshRows(const datetime now, const bool force)
  {
   g_pnHasBar    = false;
   g_pnBarRow    = -1;
   g_pnBarGap    = 0.0;
   g_pnBarClr    = SCH_CLR_DIM;

   int nRows = 0;
   color accent = SCH_CLR_ACCENT;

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
            g_pnKTxt[0] = "CSM"; g_pnVTxt[0] = "non-FX"; g_pnVTag[0] = "";
            g_pnVMono[0] = false; g_pnVClr[0] = SCH_CLR_MUTED;
            accent = SCH_CLR_ACCENT;
            nRows = 1;
           }
         else if(!fresh || !GlobalVariableCheck(gvB) || !GlobalVariableCheck(gvQ))
           {
            g_pnKTxt[0] = "CSM"; g_pnVTxt[0] = "no SES"; g_pnVTag[0] = "";
            g_pnVMono[0] = false; g_pnVClr[0] = SCH_CLR_WARN;
            accent = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sb  = GlobalVariableGet(gvB);
            double sq  = GlobalVariableGet(gvQ);
            double gap = sb - sq;
            int dir = (gap >= g_pnMinSpread) ? 1 : (gap <= -g_pnMinSpread ? -1 : 0);
            color dClr = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);
            accent = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_ACCENT);

            g_pnKTxt[0]  = g_pnBase + "/" + g_pnQuote;
            g_pnVTxt[0]  = StringFormat("%+.2f/%+.2f", sb, sq);
            g_pnVTag[0]  = "";
            g_pnVMono[0] = true;
            g_pnVClr[0]  = SCH_CLR_TEXT;

            g_pnKTxt[1]  = "Spr";
            g_pnVTxt[1]  = StringFormat("%+.2f", gap);
            g_pnVTag[1]  = (dir > 0 ? "BUY" : (dir < 0 ? "SELL" : "FLAT"));
            g_pnVMono[1] = true;
            g_pnVClr[1]  = dClr;

            g_pnHasBar = true;
            g_pnBarRow = 1;
            g_pnBarGap = gap;
            g_pnBarClr = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_DIM);

            color pClr = SCH_CLR_MUTED;
            g_pnKTxt[2]  = "Piv";
            g_pnVTxt[2]  = (dir == 0) ? "flat" : SchPnPivotText(dir, pClr);
            g_pnVTag[2]  = "";
            g_pnVMono[2] = false;
            g_pnVClr[2]  = pClr;
            nRows = 3;
           }
        }
      else if(g_pnActiveMode == SCH_PANEL_FMM || g_pnActiveMode == SCH_PANEL_INDEX)
        {
         SchPnEnsureImc();
         if(g_pnImcReady)
            IMC_CalcMomentum(g_pnImc, _Symbol);
         if(!g_pnImcReady || !g_pnImc.primOk)
           {
            g_pnKTxt[0]  = SchPnModeTag();
            g_pnVTxt[0]  = "load...";
            g_pnVTag[0]  = "";
            g_pnVMono[0] = false;
            g_pnVClr[0]  = SCH_CLR_WARN;
            accent = SCH_CLR_WARN;
            nRows = 1;
           }
         else
           {
            double sc = g_pnImc.value;
            int dir = (sc > 0.25) ? 1 : (sc < -0.25 ? -1 : 0);
            color dClr = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);
            accent = (dir > 0) ? SCH_CLR_BULL : (dir < 0 ? SCH_CLR_BEAR : SCH_CLR_ACCENT);

            g_pnKTxt[0]  = "Scr";
            g_pnVTxt[0]  = StringFormat("%+.2f", sc);
            g_pnVTag[0]  = (dir > 0 ? "BULL" : (dir < 0 ? "BEAR" : "FLAT"));
            g_pnVMono[0] = true;
            g_pnVClr[0]  = dClr;

            g_pnKTxt[1]  = "M15/H1";
            g_pnVTxt[1]  = StringFormat("%+.2f/%s", g_pnImc.vPrim,
                                        g_pnImc.confOk ? StringFormat("%+.2f", g_pnImc.vConf) : "--");
            g_pnVTag[1]  = "";
            g_pnVMono[1] = true;
            g_pnVClr[1]  = SCH_CLR_TEXT;

            color pClr = SCH_CLR_MUTED;
            g_pnKTxt[2]  = "Piv";
            g_pnVTxt[2]  = (dir == 0) ? "flat" : SchPnPivotText(dir, pClr);
            g_pnVTag[2]  = "";
            g_pnVMono[2] = false;
            g_pnVClr[2]  = pClr;
            nRows = 3;

            if(g_pnActiveMode == SCH_PANEL_INDEX && g_pnSess.hasSess)
              {
               datetime srvNow = TimeTradeServer();
               datetime curM1  = (datetime)(((long)srvNow / 60) * 60);
               if(force || curM1 != g_pnLastIctM1 || now - g_pnLastIctAt >= 15)
                 {
                  g_now = srvNow;
                  UpdateServerOffset();
                  UpdateSession(g_pnSess, _Symbol);
                  ICT_Update(g_pnIct, _Symbol, g_pnSess);
                  g_pnLastIctM1 = curM1;
                  g_pnLastIctAt = now;
                 }
               g_pnKTxt[3]  = "Day";
               g_pnVTag[3]  = "";
               g_pnVMono[3] = false;
               if(g_pnIct.state == ICT_OK)
                 {
                  string ft = ICT_ForText(g_pnIct);
                  if(g_pnIct.dir != 0)
                     g_pnVTxt[3] = ICT_Text(g_pnIct) + (ft != "" ? (" \x00B7 " + ft) : "");
                  else
                     g_pnVTxt[3] = "\x2014 " + (ft != "" ? ft : "mixed");
                  g_pnVClr[3] = (g_pnIct.dir > 0) ? SCH_CLR_BULL : (g_pnIct.dir < 0 ? SCH_CLR_BEAR : SCH_CLR_MUTED);
                 }
               else if(g_pnIct.state == ICT_SHUT)
                 {
                  g_pnVTxt[3] = "cls";
                  g_pnVClr[3] = SCH_CLR_DIM;
                 }
               else if(g_pnIct.state == ICT_WAIT)
                 {
                  g_pnVTxt[3] = "wait";
                  g_pnVClr[3] = SCH_CLR_WARN;
                 }
               else
                 {
                  g_pnVTxt[3] = "\x2014";
                  g_pnVClr[3] = SCH_CLR_MUTED;
                 }
               nRows = 4;
              }
           }
        }

      if(SchSlActive() && nRows < SCH_PN_ROWS)
        {
         double dist = SchSlDist();
         string distTxt = "";
         bool isMetal = (g_pnBase == "XAU" || g_pnBase == "XAG");
         if(dist > 0.0 && _Point > 0.0)
           {
            if(!g_pnIsIndex && !isMetal)
              {
               double pipUnit = (_Digits == 5 || _Digits == 3) ? (_Point * 10.0) : _Point;
               distTxt = StringFormat(" (%.1fp)", dist / pipUnit);
              }
            else
               distTxt = StringFormat(" (%.0f pts)", dist / _Point);
           }
         g_pnKTxt[nRows]  = "SL";
         g_pnVTxt[nRows]  = DoubleToString(SchSlPrice(), _Digits) + distTxt;
         g_pnVTag[nRows]  = "";
         g_pnVMono[nRows] = true;
         g_pnVClr[nRows]  = (SchSlDir() < 0) ? SCH_CLR_BEAR : SCH_CLR_ACCENT;
         nRows++;
        }

      g_pnAccentClr = accent;
     }

   g_pnLastRows = nRows;
  }

//+------------------------------------------------------------------+
bool SchPnUpdate(const bool force = false, const int chartWIn = 0)
  {
   if(g_pnZen || g_pnActiveMode == SCH_PANEL_NONE)
     {
      if(force)
        {
         g_pnAnimActive = false;
         SchPnHideAll();
         return(true);
        }
      return(false);
     }

   if(chartWIn > 0)
      g_pnLastW = chartWIn;

   datetime now   = TimeLocal();
   string   cdTxt = SchCdText();
   color    cdClr = SchCdColor();
   bool     cdChg = (cdTxt != g_pnLastCdTxt || cdClr != g_pnLastCdClr);
   bool     needBody = force || (now - g_pnLastCalc >= 5);

   if(!cdChg && !needBody && !g_pnAnimActive)
      return(false);

   g_pnLastCdTxt = cdTxt;
   g_pnLastCdClr = cdClr;

   if(needBody)
     {
      g_pnLastCalc = now;
      SchPnRefreshRows(now, force);
     }

   if(g_pnAnimActive)
      return(SchPnStepAnim());

   // cdTxt/cdClr are already encoded in sig, so never force-bypass sig == g_pnLastSig on cdChg alone
   return(SchPnRenderFrame(chartWIn, cdTxt, cdClr, 0, 0, force));
  }

//+------------------------------------------------------------------+
//| Public actions (called from buttons or opt-in hotkeys)           |
//+------------------------------------------------------------------+
void SchPnToggleCollapse()
  {
   if(g_pnActiveMode == SCH_PANEL_NONE || g_pnZen)
      return;

   int fromH = (g_pnLastCurH > 0) ? g_pnLastCurH : g_pnLastCardH;
   // Keep previous body rows cached while collapsing so the 180 ms wipe fades them smoothly
   bool wasCollapsed = g_pnCollapsed;
   g_pnCollapsed = !g_pnCollapsed;
   SchPnSaveCol();

   datetime now = TimeLocal();
   g_pnLastCalc  = now;
   g_pnLastCdTxt = SchCdText();
   g_pnLastCdClr = SchCdColor();
   if(!g_pnCollapsed)
      SchPnRefreshRows(now, true);

   int xLeft, y0, cardW, toH, hdH, btnH, modeW, minW;
   int padX, padY, rowH, lhUi, lhNum, accentW, barH, barGap, tagGap;
   SchPnCalcLayout(g_pnLastW, g_pnLastCdTxt, xLeft, y0, cardW, toH, hdH, btnH, modeW, minW,
                   padX, padY, rowH, lhUi, lhNum, accentW, barH, barGap, tagGap);

   if(fromH > 0 && fromH != toH && wasCollapsed != g_pnCollapsed)
     {
      g_pnAnimActive      = true;
      g_pnAnimStartMs     = GetTickCount64();
      g_pnAnimLastFrameMs = g_pnAnimStartMs;
      g_pnAnimFromH       = fromH;
      g_pnAnimToH         = toH;
      g_pnAnimCanvasH     = MathMax(fromH, toH) + SCH_PN_SH_T + SCH_PN_SH_B;
      SchPnRenderFrame(g_pnLastW, g_pnLastCdTxt, g_pnLastCdClr, fromH, g_pnAnimCanvasH, true);
     }
   else
     {
      g_pnAnimActive = false;
      SchPnRenderFrame(g_pnLastW, g_pnLastCdTxt, g_pnLastCdClr, 0, 0, true);
     }
  }

//+------------------------------------------------------------------+
void SchPnCycleMode()
  {
   if(g_pnActiveMode == SCH_PANEL_NONE || g_pnZen)
      return;

   g_pnActiveMode = SchPnNextMode();
   SchPnSaveMode();
   g_pnAnimActive = false;
   g_pnLastCalc   = 0;
   g_pnLastIctAt  = 0;
   SchPnUpdate(true, g_pnLastW);
  }

//+------------------------------------------------------------------+
void SchPnSetZen(const bool zen)
  {
   if(g_pnZen == zen)
      return;
   g_pnZen = zen;
   g_pnAnimActive = false;
   if(g_pnZen)
      SchPnHideAll();
   else
     {
      g_pnLastCalc = 0;
      SchPnUpdate(true, g_pnLastW);
     }
  }

//+------------------------------------------------------------------+
//| Self-heal if SCH_PN_CANVAS was externally deleted                |
//+------------------------------------------------------------------+
void SchPnEnsureCanvas()
  {
   if(g_pnZen || g_pnActiveMode == SCH_PANEL_NONE)
      return;
   if(ObjectFind(0, SCH_PN_CANVAS) < 0)
     {
      g_pnLastSig = "";
      g_pnLastTip = "";
      SchPnUpdate(true, g_pnLastW);
     }
  }

//+------------------------------------------------------------------+
//| Recreate card & buttons so top-right card paints physically      |
//| above foreground draggable lines (OBJPROP_BACK=false).           |
//+------------------------------------------------------------------+
bool SchPnBringToFront()
  {
   if(g_pnZen || g_pnActiveMode == SCH_PANEL_NONE)
      return(false);

   g_pnCard.Destroy();
   if(ObjectFind(0, "SCH_PN_MODE") >= 0)
      ObjectDelete(0, "SCH_PN_MODE");
   if(ObjectFind(0, "SCH_PN_MIN") >= 0)
      ObjectDelete(0, "SCH_PN_MIN");
   g_pnLastSig    = "";
   g_pnLastTip    = "";
   g_pnBtnPressed = false;

   string cdTxt = (StringLen(g_pnLastCdTxt) > 0) ? g_pnLastCdTxt : SchCdText();
   color  cdClr = (StringLen(g_pnLastCdTxt) > 0) ? g_pnLastCdClr : SchCdColor();
   if(g_pnAnimActive)
     {
      g_pnAnimLastFrameMs = 0;
      return(SchPnStepAnim());
     }
   return(SchPnRenderFrame(g_pnLastW, cdTxt, cdClr, 0, 0, true));
  }

//+------------------------------------------------------------------+
bool SchPnOnEvent(const int id, const string &sparam, const int chartWIn = 0)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      // Only touch button state IPC when a click may be active
      if(g_pnBtnPressed)
        {
         SchResetButtonState("SCH_PN_MODE");
         SchResetButtonState("SCH_PN_MIN");
         g_pnBtnPressed = false;
        }

      int w = (chartWIn > 0) ? chartWIn : (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0);
      if(w > 0 && w != g_pnLastW)
        {
         g_pnLastW = w;
         if(g_pnZen || g_pnActiveMode == SCH_PANEL_NONE)
            return(false);
         // Layout-only redraw on resize: never re-run ICT_Update or IMC_CalcMomentum
         return(SchPnDraw(w, SchCdText(), SchCdColor(), false));
        }
      return(false);
     }
   if(id != CHARTEVENT_OBJECT_CLICK)
      return(false);

   if(sparam == "SCH_PN_MIN")
     {
      g_pnBtnPressed = true;
      SchResetButtonState("SCH_PN_MIN");
      g_pnBtnPressed = false;
      SchPnToggleCollapse();
      return(true);
     }
   if(sparam == "SCH_PN_MODE")
     {
      g_pnBtnPressed = true;
      SchResetButtonState("SCH_PN_MODE");
      g_pnBtnPressed = false;
      SchPnCycleMode();
      return(true);
     }
   return(false);
  }

#endif // __SESCHART_PANEL_MQH__
