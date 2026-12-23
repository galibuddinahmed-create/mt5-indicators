//+------------------------------------------------------------------+
//|                                          ChartTemplateCheck.mqh   |
//|   A second look at a chart this program just opened with a        |
//|   template (SmaEngulfScanner 1.57). MT5 now and then applies a    |
//|   template to a brand-new chart with two candle colours crossed:  |
//|   on 1 Dec 2026 an AUDCAD M6 chart came up with red outlines on   |
//|   every candle and turquoise bodies on every candle (Bar up and   |
//|   Bear candle swapped), although the .tpl file said turquoise up  |
//|   and red down. The indicators were all there.                    |
//|   In Galib's click-to-open templates a candle's body and outline  |
//|   share one colour (Bar up = Bull candle, Bar down = Bear         |
//|   candle). TCK_Check() runs on the program's timer; TCK_DELAY     |
//|   seconds after the chart opened it compares those colours and,   |
//|   when they disagree, applies the template once more. If they     |
//|   still disagree after that, it only logs a line.                 |
//|   Use: TCK_Add(chart, templatePath) after ChartApplyTemplate on a |
//|   chart from ChartOpen; TCK_Check() from OnTimer. Names: TCK_.    |
//+------------------------------------------------------------------+
#ifndef __CHART_TEMPLATE_CHECK_MQH__
#define __CHART_TEMPLATE_CHECK_MQH__

#define TCK_DELAY_FIRST_MS 1200  // ms after opening before fast in-place colour check
#define TCK_DELAY_MS       3000  // ms after repair/retry before re-checking
#define TCK_RETRIES        1     // times the template is applied again (only if no QuickLot EA)
#define TCK_DEF_BULL       13749760 // Standard turquoise bar-up / bull-candle colour
#define TCK_DEF_BEAR       255      // Standard red bar-down / bear-candle colour

long  g_tckChart[];
string g_tckTpl[];
ulong g_tckDue[];
int   g_tckTries[];

//+------------------------------------------------------------------+
//| Remember a chart just opened with template tpl, to check later.   |
//+------------------------------------------------------------------+
void TCK_Add(const long chart, const string tpl)
  {
   int n = ArraySize(g_tckChart);
   for(int i = 0; i < n; i++)
     {
      if(g_tckChart[i] == chart)
        {
         g_tckTpl[i]   = tpl;
         g_tckDue[i]   = GetTickCount64() + TCK_DELAY_FIRST_MS;
         g_tckTries[i] = 0;
         return;
        }
     }
   ArrayResize(g_tckChart, n + 1);
   ArrayResize(g_tckTpl, n + 1);
   ArrayResize(g_tckDue, n + 1);
   ArrayResize(g_tckTries, n + 1);
   g_tckChart[n] = chart;
   g_tckTpl[n]   = tpl;
   g_tckDue[n]   = GetTickCount64() + TCK_DELAY_FIRST_MS;
   g_tckTries[n] = 0;
  }
//+------------------------------------------------------------------+
//| Each candle's body has the colour of its outline, as the          |
//| click-to-open templates set them.                                 |
//+------------------------------------------------------------------+
bool TCK_ColoursOk(const long chart)
  {
   long up   = ChartGetInteger(chart, CHART_COLOR_CHART_UP);
   long down = ChartGetInteger(chart, CHART_COLOR_CHART_DOWN);
   long bull = ChartGetInteger(chart, CHART_COLOR_CANDLE_BULL);
   long bear = ChartGetInteger(chart, CHART_COLOR_CANDLE_BEAR);
   return(up >= 0 && down >= 0 && bull >= 0 && bear >= 0 && up == bull && down == bear && bull != bear);
  }
//+------------------------------------------------------------------+
void TCK_Remove(const int i)
  {
   int last = ArraySize(g_tckChart) - 1;
   g_tckChart[i] = g_tckChart[last];
   g_tckTpl[i]   = g_tckTpl[last];
   g_tckDue[i]   = g_tckDue[last];
   g_tckTries[i] = g_tckTries[last];
   ArrayResize(g_tckChart, last);
   ArrayResize(g_tckTpl, last);
   ArrayResize(g_tckDue, last);
   ArrayResize(g_tckTries, last);
  }
//+------------------------------------------------------------------+
//| From OnTimer: check due charts; repair candle colours in-place    |
//| first, and NEVER tear down a chart that has QuickLot attached.    |
//+------------------------------------------------------------------+
void TCK_Check()
  {
   ulong now = GetTickCount64();
   for(int i = ArraySize(g_tckChart) - 1; i >= 0; i--)
     {
      if(now < g_tckDue[i])
         continue;
      long   id  = g_tckChart[i];
      string sym = ChartSymbol(id);
      if(sym == "" || TCK_ColoursOk(id))        // closed meanwhile, or fine
        {
         TCK_Remove(i);
         continue;
        }
      if(g_tckTries[i] == 0)
        {
         // Repair in-place: prefer the intact template pair (up/down or bull/bear), falling back to standard turquoise/red
         long up   = ChartGetInteger(id, CHART_COLOR_CHART_UP);
         long down = ChartGetInteger(id, CHART_COLOR_CHART_DOWN);
         long bull = ChartGetInteger(id, CHART_COLOR_CANDLE_BULL);
         long bear = ChartGetInteger(id, CHART_COLOR_CANDLE_BEAR);
         long useBull = TCK_DEF_BULL;
         long useBear = TCK_DEF_BEAR;
         if(up == TCK_DEF_BULL && down == TCK_DEF_BEAR)
           {
            useBull = up;
            useBear = down;
           }
         else if(bull >= 0 && bear >= 0 && bull != bear && !(bull == TCK_DEF_BEAR && bear == TCK_DEF_BULL))
           {
            useBull = bull;
            useBear = bear;
           }
         ChartSetInteger(id, CHART_COLOR_CHART_UP,    useBull);
         ChartSetInteger(id, CHART_COLOR_CANDLE_BULL, useBull);
         ChartSetInteger(id, CHART_COLOR_CHART_DOWN,  useBear);
         ChartSetInteger(id, CHART_COLOR_CANDLE_BEAR, useBear);
         ChartRedraw(id);
         g_tckTries[i] = 1;
         g_tckDue[i]   = now + TCK_DELAY_MS;
         continue;
        }
      // Never re-apply a template onto a chart where QuickLot Panel is attached (would knock it back to sleep).
      if(GlobalVariableCheck("SCH_QL_STATE_" + IntegerToString(id)))
        {
         PrintFormat("%s: %s %s candle colours still differed after in-place repair (skipped template reload to keep QuickLot alive)",
                     MQLInfoString(MQL_PROGRAM_NAME), sym, EnumToString(ChartPeriod(id)));
         TCK_Remove(i);
         continue;
        }
      if(g_tckTries[i] <= TCK_RETRIES)
        {
         PrintFormat("%s: the %s %s chart's candle colours came out crossed; applying %s again",
                     MQLInfoString(MQL_PROGRAM_NAME), sym, EnumToString(ChartPeriod(id)), g_tckTpl[i]);
         ResetLastError();
         if(!ChartApplyTemplate(id, g_tckTpl[i]))
           {
            PrintFormat("%s: could not apply %s again (error %d)", MQLInfoString(MQL_PROGRAM_NAME), g_tckTpl[i], GetLastError());
            TCK_Remove(i);
            continue;
           }
         g_tckTries[i]++;
         g_tckDue[i] = now + TCK_DELAY_MS;
         continue;
        }
      PrintFormat("%s: the %s %s chart's candle colours are still crossed after applying the template again",
                  MQLInfoString(MQL_PROGRAM_NAME), sym, EnumToString(ChartPeriod(id)));
      TCK_Remove(i);
     }
  }
#endif // __CHART_TEMPLATE_CHECK_MQH__
//+------------------------------------------------------------------+
