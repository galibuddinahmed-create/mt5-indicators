//+------------------------------------------------------------------+
//|                                            SesChartQuickLot.mqh  |
//|  One-click QuickLot Panel EA loader for SesChart: saves the      |
//|  current chart (drawings, indicators, inputs) to MQL5\Files\,    |
//|  strips stale SCH_* objects in O(N), injects <expert> for        |
//|  QuickLot Panel via native UTF-16LE I/O, and reapplies cleanly.  |
//+------------------------------------------------------------------+
#ifndef __SESCHART_QUICKLOT_MQH__
#define __SESCHART_QUICKLOT_MQH__

#define SCH_QL_NAME     "QuickLot Panel"
#define SCH_QL_PATH     "Experts\\QuickLot Panel\\QuickLot Panel.ex5"
#define SCH_QL_TMP      "_sch_ql_"
#define SCH_QL_EVENT_ID 7701
#define SCH_QL_GV       "SCH_QL_STATE_"

bool     g_qlReloading           = false;
datetime g_qlReloadAt            = 0;
ulong    g_qlFailCooldownUntilMs = 0;

//+------------------------------------------------------------------+
string SchQlGvName()
  {
   return(SCH_QL_GV + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
//| Returns: 1 = standby EA awake, 0 = sleeping, -1 = not in standby |
//+------------------------------------------------------------------+
int SchQlState()
  {
   string gv = SchQlGvName();
   if(!GlobalVariableCheck(gv))
      return(-1);
   return(GlobalVariableGet(gv) >= 0.5 ? 1 : 0);
  }

//+------------------------------------------------------------------+
bool SchQlIsReloading()
  {
   if(g_qlReloading && g_qlReloadAt > 0 && TimeLocal() - g_qlReloadAt > 10)
      g_qlReloading = false;
   return(g_qlReloading);
  }

//+------------------------------------------------------------------+
string SchQlTempBase()
  {
   return(SCH_QL_TMP + IntegerToString(ChartID()));
  }

//+------------------------------------------------------------------+
string SchQlTempFile()
  {
   return(SchQlTempBase() + ".tpl");
  }

//+------------------------------------------------------------------+
bool SchQlCleanupTemp()
  {
   string f = SchQlTempFile();
   if(!FileIsExist(f))
      return(false);
   ResetLastError();
   if(!FileDelete(f))
     {
      PrintFormat("SesChart: failed to delete temp template %s (error %d)", f, GetLastError());
      return(false);
     }
   return(true);
  }

//+------------------------------------------------------------------+
string SchQlAttachedName()
  {
   string ea = "";
   if(!ChartGetString(0, CHART_EXPERT_NAME, ea))
      return("");
   int len = StringLen(ea);
   string clean = "";
   bool lastSpace = false;
   for(int i = 0; i < len; i++)
     {
      ushort ch = StringGetCharacter(ea, i);
      if(ch == 0)
         break;
      if(ch > 32 && ch != 0xFEFF && ch != 0x200B)
        {
         clean += ShortToString(ch);
         lastSpace = false;
        }
      else if(ch == 32 && clean != "" && !lastSpace)
        {
         clean += " ";
         lastSpace = true;
        }
     }
   StringTrimRight(clean);
   return(StringLen(clean) > 0 ? clean : "");
  }

//+------------------------------------------------------------------+
bool SchQlNameIsQuickLot(const string ea)
  {
   if(StringLen(ea) == 0)
      return(false);
   string u = ea;
   StringToUpper(u);
   return(StringFind(u, "QUICKLOT PANEL") >= 0);
  }

//+------------------------------------------------------------------+
bool SchQlIsAttached()
  {
   return(SchQlNameIsQuickLot(SchQlAttachedName()));
  }

//+------------------------------------------------------------------+
string SchQlLowerTrim(const string s)
  {
   string t = s;
   StringTrimLeft(t);
   StringTrimRight(t);
   StringToLower(t);
   return(t);
  }

//+------------------------------------------------------------------+
//| O(N) strip of <object>...</object> blocks with name=SCH_* and    |
//| reverse tail-scan injection of <expert> right before </chart>.   |
//+------------------------------------------------------------------+
bool SchQlBuildPatchedTemplate(const string src, const string expertBlock,
                               string &outText, bool &hasExpertTag)
  {
   hasExpertTag = false;
   outText = "";

   string eol = (StringFind(src, "\r\n") >= 0) ? "\r\n" : "\n";
   string lines[];
   int n = StringSplit(src, '\n', lines);
   if(n <= 0)
      return(false);

   // Trim trailing '\r' in-place without cloning the entire template string
   if(eol == "\r\n")
     {
      for(int i = 0; i < n; i++)
        {
         int ln = StringLen(lines[i]);
         if(ln > 0 && StringGetCharacter(lines[i], ln - 1) == '\r')
            lines[i] = StringSubstr(lines[i], 0, ln - 1);
        }
     }

   string out[];
   ArrayResize(out, 0, n + 16);
   int outN = 0;

   string objBuf[];
   int    objN         = 0;
   bool   inObj        = false;
   bool   objIsSch     = false;
   bool   inWin        = false;
   int    winObjLineIx = -1;
   int    winObjOrig   = 0;
   int    winRemoved   = 0;

   for(int i = 0; i < n; i++)
     {
      string raw = lines[i];
      ushort c0  = (StringLen(raw) > 0) ? StringGetCharacter(raw, 0) : 0;

      // Fast skip: lines not starting with '<', 'o'/'O', 'n'/'N', or whitespace inside bodies
      if(inObj)
        {
         if(objN >= ArraySize(objBuf))
            ArrayResize(objBuf, objN + 32);
         objBuf[objN++] = raw;

         if(c0 == 'n' || c0 == 'N' || c0 == ' ' || c0 == '\t')
           {
            string trimmed = raw;
            StringTrimLeft(trimmed);
            StringTrimRight(trimmed);
            StringToUpper(trimmed);
            if(StringFind(trimmed, "NAME=SCH_") == 0)
               objIsSch = true;
           }
         if(c0 == '<' || c0 == ' ' || c0 == '\t')
           {
            if(SchQlLowerTrim(raw) == "</object>")
              {
               if(objIsSch)
                  winRemoved++;
               else
                 {
                  for(int j = 0; j < objN; j++)
                    {
                     if(outN >= ArraySize(out))
                        ArrayResize(out, outN + 256);
                     out[outN++] = objBuf[j];
                    }
                 }
               inObj    = false;
               objIsSch = false;
               objN     = 0;
              }
           }
         continue;
        }

      if(c0 == '<' || c0 == ' ' || c0 == '\t')
        {
         string lt = SchQlLowerTrim(raw);
         if(lt == "<expert>")
            hasExpertTag = true;
         else if(lt == "<window>")
           {
            inWin        = true;
            winObjLineIx = -1;
            winObjOrig   = 0;
            winRemoved   = 0;
           }
         else if(lt == "<object>")
           {
            inObj    = true;
            objIsSch = false;
            objN     = 0;
            ArrayResize(objBuf, 1, 32);
            objBuf[0] = raw;
            objN      = 1;
            continue;
           }
         else if(lt == "</window>" && inWin)
           {
            if(winObjLineIx >= 0 && winRemoved > 0)
               out[winObjLineIx] = "objects=" + IntegerToString(MathMax(0, winObjOrig - winRemoved));
            inWin        = false;
            winObjLineIx = -1;
            winRemoved   = 0;
           }
        }
      else if(inWin && winObjLineIx < 0 && (c0 == 'o' || c0 == 'O'))
        {
         string lt = SchQlLowerTrim(raw);
         if(StringFind(lt, "objects=") == 0)
           {
            winObjLineIx = outN;
            winObjOrig   = (int)StringToInteger(StringSubstr(lt, 8));
           }
        }

      if(outN >= ArraySize(out))
         ArrayResize(out, outN + 256);
      out[outN++] = raw;
     }

   for(int j = 0; j < objN; j++)
     {
      if(outN >= ArraySize(out))
         ArrayResize(out, outN + 32);
      out[outN++] = objBuf[j];
     }

   if(hasExpertTag)
      return(false);

   // Reverse tail scan for </chart> (no full-file copy or uppercase)
   int closeIdx = -1;
   for(int i = outN - 1; i >= 0; i--)
     {
      if(SchQlLowerTrim(out[i]) == "</chart>")
        {
         closeIdx = i;
         break;
        }
     }
   if(closeIdx < 0)
      return(false);

   // Pre-size final buffer and assemble strictly in O(N) via StringAdd
   string block = expertBlock;
   if(eol != "\r\n")
      StringReplace(block, "\r\n", eol);
   int eolLen   = StringLen(eol);
   int totalLen = StringLen(block) + eolLen * outN + 16;
   for(int i = 0; i < outN; i++)
      totalLen += StringLen(out[i]);

   StringInit(outText, totalLen);
   for(int i = 0; i < outN; i++)
     {
      if(i > 0)
         StringAdd(outText, eol);
      if(i == closeIdx)
         StringAdd(outText, block);
      StringAdd(outText, out[i]);
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| Attach QuickLot Panel EA to the current chart via save -> strip  |
//| SCH_* -> inject <expert> -> apply template in MQL5\Files\.       |
//+------------------------------------------------------------------+
bool SchQlAttach(const int panelX, const int panelY)
  {
   if(SchQlIsReloading())
      return(false);
   if(g_qlFailCooldownUntilMs > 0 && GetTickCount64() < g_qlFailCooldownUntilMs)
      return(false);

   string curEa = SchQlAttachedName();
   if(SchQlNameIsQuickLot(curEa))
     {
      Print("SesChart: QuickLot Panel is already attached to this chart.");
      return(false);
     }
   if(StringLen(curEa) > 0)
     {
      Alert("SesChart: this chart already has an EA attached (", curEa, "). Remove it first to load QuickLot Panel.");
      return(false);
     }

   SchQlCleanupTemp();
   string saveRel  = "\\Files\\" + SchQlTempBase();
   string fileName = SchQlTempFile();
   ResetLastError();
   if(!ChartSaveTemplate(0, saveRel))
     {
      int err = GetLastError();
      g_qlFailCooldownUntilMs = GetTickCount64() + 2000;
      PrintFormat("SesChart: failed to save chart template for QuickLot (error %d)", err);
      if(err != 4101)
         Alert("SesChart: could not save chart template to load QuickLot (error ", err, ").");
      return(false);
     }

   // Instant feedback AFTER saving so "Loading..." is never baked into the .tpl
   if(ObjectFind(0, "SCH_PV_QL") >= 0)
     {
      ObjectSetString(0,  "SCH_PV_QL", OBJPROP_TEXT,         "Loading...");
      ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_COLOR,        SCH_CLR_MUTED);
      ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_BGCOLOR,      SCH_CLR_BTN_BG);
      ObjectSetInteger(0, "SCH_PV_QL", OBJPROP_BORDER_COLOR, SCH_CLR_BTN_BD);
      ChartRedraw(0);
     }

   int hr = FileOpen(fileName, FILE_READ | FILE_BIN);
   if(hr == INVALID_HANDLE)
     {
      int err = GetLastError();
      g_qlFailCooldownUntilMs = GetTickCount64() + 2000;
      SchQlCleanupTemp();
      PrintFormat("SesChart: failed to open saved template %s (error %d)", fileName, err);
      return(false);
     }
   int sz = (int)FileSize(hr);
   uchar bom[3];
   ArrayInitialize(bom, 0);
   int bomRead = (sz >= 3) ? (int)FileReadArray(hr, bom, 0, 3) : (int)FileReadArray(hr, bom, 0, MathMin(sz, 2));
   bool isUtf16 = (sz >= 4 && bom[0] == 0xFF && bom[1] == 0xFE);
   bool isUtf8  = (!isUtf16 && sz >= 3 && bom[0] == 0xEF && bom[1] == 0xBB && bom[2] == 0xBF);
   string text  = "";

   if(isUtf16)
     {
      // Native bulk UTF-16LE read directly into ushort[] (no byte-shift loop)
      FileSeek(hr, 2, SEEK_SET);
      int chars = (sz - 2) / 2;
      ushort u[];
      if(chars <= 0 || ArrayResize(u, chars) != chars || (int)FileReadArray(hr, u, 0, chars) != chars)
        {
         FileClose(hr);
         SchQlCleanupTemp();
         return(false);
        }
      text = ShortArrayToString(u, 0, chars);
     }
   else if(isUtf8)
     {
      FileSeek(hr, 3, SEEK_SET);
      int bodySz = sz - 3;
      uchar raw[];
      if(bodySz <= 0 || ArrayResize(raw, bodySz) != bodySz || (int)FileReadArray(hr, raw, 0, bodySz) != bodySz)
        {
         FileClose(hr);
         SchQlCleanupTemp();
         return(false);
        }
      text = CharArrayToString(raw, 0, bodySz, CP_UTF8);
     }
   else
     {
      FileSeek(hr, 0, SEEK_SET);
      uchar raw[];
      if(sz <= 0 || ArrayResize(raw, sz) != sz || (int)FileReadArray(hr, raw, 0, sz) != sz)
        {
         FileClose(hr);
         SchQlCleanupTemp();
         return(false);
        }
      text = CharArrayToString(raw, 0, sz, CP_ACP);
     }
   FileClose(hr);

   string block = "<expert>\r\n"
                  + "name=" + SCH_QL_NAME + "\r\n"
                  + "path=" + SCH_QL_PATH + "\r\n"
                  + "expertmode=1\r\n"
                  + "<inputs>\r\n"
                  + "StartHidden=false\r\n"
                  + "StandbyMode=true\r\n"
                  + "DefaultPanelPositionX=" + IntegerToString(MathMax(0, panelX)) + "\r\n"
                  + "DefaultPanelPositionY=" + IntegerToString(MathMax(0, panelY)) + "\r\n"
                  + "DefaultPanelPositionCorner=0\r\n"
                  + "</inputs>\r\n"
                  + "</expert>\r\n\r\n";

   string updated = "";
   bool hasExpertTag = false;
   if(!SchQlBuildPatchedTemplate(text, block, updated, hasExpertTag))
     {
      SchQlCleanupTemp();
      if(hasExpertTag)
         Alert("SesChart: this chart template already contains an EA. Remove it first to load QuickLot Panel.");
      else
         Print("SesChart: could not locate </chart> in saved template.");
      return(false);
     }

   int hw = FileOpen(fileName, FILE_WRITE | FILE_BIN);
   if(hw == INVALID_HANDLE)
     {
      int err = GetLastError();
      g_qlFailCooldownUntilMs = GetTickCount64() + 2000;
      SchQlCleanupTemp();
      PrintFormat("SesChart: failed to write template %s (error %d)", fileName, err);
      return(false);
     }

   ResetLastError();
   bool wrote = false;
   if(isUtf16)
     {
      uchar bom16[2] = {0xFF, 0xFE};
      ushort outU[];
      int nChars = StringToShortArray(updated, outU, 0, WHOLE_ARRAY) - 1;
      wrote = (nChars > 0 && (int)FileWriteArray(hw, bom16, 0, 2) == 2 &&
               (int)FileWriteArray(hw, outU, 0, nChars) == nChars);
     }
   else if(isUtf8)
     {
      uchar bom8[3] = {0xEF, 0xBB, 0xBF};
      uchar body[];
      int nBytes = StringToCharArray(updated, body, 0, WHOLE_ARRAY, CP_UTF8) - 1;
      wrote = (nBytes > 0 && (int)FileWriteArray(hw, bom8, 0, 3) == 3 &&
               (int)FileWriteArray(hw, body, 0, nBytes) == nBytes);
     }
   else
     {
      uchar body[];
      int nBytes = StringToCharArray(updated, body, 0, WHOLE_ARRAY, CP_ACP) - 1;
      wrote = (nBytes > 0 && (int)FileWriteArray(hw, body, 0, nBytes) == nBytes);
     }
   FileFlush(hw);
   int werr = GetLastError();
   FileClose(hw);
   if(!wrote || werr != 0)
     {
      SchQlCleanupTemp();
      PrintFormat("SesChart: failed writing QuickLot template (error %d)", werr);
      return(false);
     }

   ResetLastError();
   g_qlReloading = true;
   g_qlReloadAt  = TimeLocal();
   PrintFormat("SesChart: attaching QuickLot Panel (X=%d, Y=%d)", panelX, panelY);
   if(!ChartApplyTemplate(0, "\\Files\\" + fileName))
     {
      g_qlReloading = false;
      g_qlReloadAt  = 0;
      int err = GetLastError();
      g_qlFailCooldownUntilMs = GetTickCount64() + 2000;
      SchQlCleanupTemp();
      PrintFormat("SesChart: ChartApplyTemplate failed for QuickLot (error %d)", err);
      Alert("SesChart: could not attach QuickLot Panel (error ", err, "). Check Experts tab.");
      return(false);
     }
   g_qlFailCooldownUntilMs = 0;
   return(true);
  }

//+------------------------------------------------------------------+
//| Instant toggle when QuickLot is pre-attached in standby mode;    |
//| passes explicit target state ("1"/"0") so double-clicks never    |
//| invert; verifies EA is attached so stale GVs never trap clicks.  |
//+------------------------------------------------------------------+
bool SchQlToggleOrAttach(const int panelX, const int panelY, const int currentUiState, int &newStateOut)
  {
   newStateOut = SchQlState();
   if(newStateOut >= 0)
     {
      if(!SchQlIsAttached())
        {
         // Orphaned GV from a crashed/removed EA: clear and fall through to attach.
         GlobalVariableDel(SchQlGvName());
         newStateOut = -1;
        }
      else
        {
         int baseState = (currentUiState >= 0) ? currentUiState : newStateOut;
         int target = (baseState == 1) ? 0 : 1;
         newStateOut = target;
         EventChartCustom(0, SCH_QL_EVENT_ID, panelX, (double)panelY, (target == 1) ? "1" : "0");
         return(true);
        }
     }
   if(SchQlIsAttached() || SchQlIsReloading())
      return(false);
   return(SchQlAttach(panelX, panelY));
  }

#endif // __SESCHART_QUICKLOT_MQH__