//+------------------------------------------------------------------+
//|                                            SesChartQuickLot.mqh  |
//|  One-click QuickLot Panel EA loader for SesChart: saves the      |
//|  current chart (drawings, indicators, inputs) to MQL5\Files\,    |
//|  injects the <expert> block for QuickLot Panel, and reapplies.   |
//+------------------------------------------------------------------+
#ifndef __SESCHART_QUICKLOT_MQH__
#define __SESCHART_QUICKLOT_MQH__

#define SCH_QL_NAME "QuickLot Panel"
#define SCH_QL_PATH "Experts\\QuickLot Panel\\QuickLot Panel.ex5"
#define SCH_QL_TMP  "_sch_ql_"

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
void SchQlCleanupTemp()
  {
   string f = SchQlTempFile();
   if(FileIsExist(f))
      FileDelete(f);
  }

//+------------------------------------------------------------------+
string SchQlAttachedName()
  {
   string ea = "";
   if(!ChartGetString(0, CHART_EXPERT_NAME, ea))
      return("");
   StringTrimLeft(ea);
   StringTrimRight(ea);
   return(ea);
  }

//+------------------------------------------------------------------+
bool SchQlNameIsQuickLot(const string ea)
  {
   if(ea == "")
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
//| Attach QuickLot Panel EA to the current chart via save -> inject |
//| -> apply template in MQL5\Files\, preserving drawings/indicators.|
//+------------------------------------------------------------------+
bool SchQlAttach(const int panelX, const int panelY)
  {
   string curEa = SchQlAttachedName();
   if(SchQlNameIsQuickLot(curEa))
     {
      Print("SesChart: QuickLot Panel is already attached to this chart.");
      return(false);
     }
   if(curEa != "")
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
      PrintFormat("SesChart: failed to save chart template for QuickLot (error %d)", err);
      Alert("SesChart: could not save chart template to load QuickLot (error ", err, ").");
      return(false);
     }

   int hr = FileOpen(fileName, FILE_READ | FILE_BIN);
   if(hr == INVALID_HANDLE)
     {
      int err = GetLastError();
      SchQlCleanupTemp();
      PrintFormat("SesChart: failed to open saved template %s (error %d)", fileName, err);
      return(false);
     }
   int sz = (int)FileSize(hr);
   uchar raw[];
   if(sz <= 0 || ArrayResize(raw, sz) != sz || (int)FileReadArray(hr, raw, 0, sz) != sz)
     {
      FileClose(hr);
      SchQlCleanupTemp();
      Print("SesChart: failed to read saved template bytes.");
      return(false);
     }
   FileClose(hr);

   bool   isUtf16 = (sz >= 2 && raw[0] == 0xFF && raw[1] == 0xFE);
   bool   isUtf8  = (sz >= 3 && raw[0] == 0xEF && raw[1] == 0xBB && raw[2] == 0xBF);
   string text    = "";
   if(isUtf16)
     {
      int chars = (sz - 2) / 2;
      ushort u[];
      ArrayResize(u, chars);
      for(int i = 0; i < chars; i++)
         u[i] = (ushort)(raw[2 + i * 2] | (raw[3 + i * 2] << 8));
      text = ShortArrayToString(u, 0, chars);
     }
   else if(isUtf8)
      text = CharArrayToString(raw, 3, sz - 3, CP_UTF8);
   else
      text = CharArrayToString(raw, 0, sz, CP_ACP);

   string up = text;
   StringToUpper(up);
   if(StringFind(up, "<EXPERT>") >= 0)
     {
      SchQlCleanupTemp();
      Alert("SesChart: this chart template already contains an EA. Remove it first to load QuickLot Panel.");
      return(false);
     }

   int closePos = -1, scan = 0;
   while(true)
     {
      int f = StringFind(up, "</CHART>", scan);
      if(f < 0)
         break;
      closePos = f;
      scan = f + 8;
     }
   if(closePos < 0)
     {
      SchQlCleanupTemp();
      Print("SesChart: could not locate </chart> in saved template.");
      return(false);
     }

   string block = "<expert>\r\n"
                  + "name=" + SCH_QL_NAME + "\r\n"
                  + "path=" + SCH_QL_PATH + "\r\n"
                  + "expertmode=1\r\n"
                  + "<inputs>\r\n"
                  + "DefaultPanelPositionX=" + IntegerToString(MathMax(0, panelX)) + "\r\n"
                  + "DefaultPanelPositionY=" + IntegerToString(MathMax(0, panelY)) + "\r\n"
                  + "DefaultPanelPositionCorner=0\r\n"
                  + "</inputs>\r\n"
                  + "</expert>\r\n\r\n";

   string updated = StringSubstr(text, 0, closePos) + block + StringSubstr(text, closePos);

   uchar outRaw[];
   if(isUtf16)
     {
      ushort outU[];
      int nChars = StringToShortArray(updated, outU, 0, WHOLE_ARRAY) - 1;
      if(nChars <= 0)
        {
         SchQlCleanupTemp();
         return(false);
        }
      ArrayResize(outRaw, 2 + nChars * 2);
      outRaw[0] = 0xFF;
      outRaw[1] = 0xFE;
      for(int i = 0; i < nChars; i++)
        {
         outRaw[2 + i * 2] = (uchar)(outU[i] & 0xFF);
         outRaw[3 + i * 2] = (uchar)((outU[i] >> 8) & 0xFF);
        }
     }
   else if(isUtf8)
     {
      uchar body[];
      int nBytes = StringToCharArray(updated, body, 0, WHOLE_ARRAY, CP_UTF8) - 1;
      if(nBytes <= 0)
        {
         SchQlCleanupTemp();
         return(false);
        }
      ArrayResize(outRaw, 3 + nBytes);
      outRaw[0] = 0xEF;
      outRaw[1] = 0xBB;
      outRaw[2] = 0xBF;
      ArrayCopy(outRaw, body, 3, 0, nBytes);
     }
   else
     {
      int nBytes = StringToCharArray(updated, outRaw, 0, WHOLE_ARRAY, CP_ACP) - 1;
      if(nBytes <= 0)
        {
         SchQlCleanupTemp();
         return(false);
        }
      ArrayResize(outRaw, nBytes);
     }

   int hw = FileOpen(fileName, FILE_WRITE | FILE_BIN);
   if(hw == INVALID_HANDLE)
     {
      int err = GetLastError();
      SchQlCleanupTemp();
      PrintFormat("SesChart: failed to write template %s (error %d)", fileName, err);
      return(false);
     }
   int total = ArraySize(outRaw);
   ResetLastError();
   bool wrote = ((int)FileWriteArray(hw, outRaw, 0, total) == total);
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
   if(!ChartApplyTemplate(0, "\\Files\\" + fileName))
     {
      int err = GetLastError();
      SchQlCleanupTemp();
      PrintFormat("SesChart: ChartApplyTemplate failed for QuickLot (error %d)", err);
      Alert("SesChart: could not attach QuickLot Panel (error ", err, "). Check Experts tab.");
      return(false);
     }
   return(true);
  }

#endif // __SESCHART_QUICKLOT_MQH__