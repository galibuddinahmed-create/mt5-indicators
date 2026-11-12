//+------------------------------------------------------------------+
//|                                                RolloverClose.mq5 |
//|  Closes every open trade on the account a set number of minutes  |
//|  (10) before the New York rollover (17:00 New York), Monday to   |
//|  Friday, so nothing is held through the rollover's swap and wide |
//|  spreads. Friday's is the weekly close.                          |
//|                                                                  |
//|  New York time comes from the PC's clock (TimeGMT) and the U.S.  |
//|  daylight saving rule (IndexSessions.mqh's UsDst, copied), so    |
//|  the broker's server time zone doesn't matter.                   |
//|                                                                  |
//|  From the close time until the rollover it closes every position |
//|  it finds, on every symbol, including ones opened in those       |
//|  minutes, and retries every few seconds when a close fails       |
//|  (market closed, requote). Pending orders are left alone unless  |
//|  InpDeletePending is on. Everything runs on a 1-second timer, so |
//|  it works on any chart, ticks or not.                            |
//|                                                                  |
//|  Attach it to one chart per terminal, with Algo Trading on. It   |
//|  only acts while the terminal is running.                        |
//+------------------------------------------------------------------+
#property copyright "Galib"
#property version   "1.00"
#property description "Closes every open trade on the account 10 minutes before the 17:00 New York rollover, Monday to Friday."
#property description "Attach to one chart per terminal, with Algo Trading on."

#include <Trade\Trade.mqh>

input int    InpMinutesBefore = 10;       // Close this many minutes before the rollover
input string InpRollover      = "17:00";  // Rollover, New York time (HH:MM)
input bool   InpDeletePending = false;    // Also delete pending orders
input int    InpDeviation     = 30;       // Max slippage when closing (points)
input bool   InpAlert         = true;     // Pop-up when trades are closed or won't close
input bool   InpPush          = true;     // Push to your phone (MT5 app; MetaQuotes ID in Tools > Options > Notifications)

#define RCL_VERSION    "1.00"             // keep equal to #property version
#define RCL_RETRY_SEC  3                  // s between attempts while something is left
#define RCL_LEFT_SHOWN 3                  // positions named when some won't close

CTrade   g_trade;
int      g_startSec    = 0;               // close time, seconds after New York midnight
int      g_endSec      = 0;               // the rollover, seconds after New York midnight
datetime g_winEnd      = 0;               // GMT rollover of the window being worked on (0 = none)
datetime g_winDay      = 0;               // its New York date
datetime g_nextPass    = 0;               // GMT time of the next close attempt
int      g_closed      = 0;               // positions closed in this window
int      g_deleted     = 0;               // pending orders deleted in this window
int      g_leftCount   = 0;               // positions / orders still there after the last attempt
string   g_left        = "";              // and which ones
string   g_lastFails   = "";              // the failures last printed, so a retry doesn't repeat them
bool     g_failAlerted = false;           // a failure was already alerted in this window
int      g_doneAlerted = 0;               // closed + deleted at the last "closed" alert
string   g_last        = "";              // the last window's result, for the chart
string   g_shown       = "";              // the comment on the chart
string   g_dayName[7]  = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};

//+------------------------------------------------------------------+
int OnInit()
  {
   int h = 0, m = 0;
   if(!ParseHHMM(InpRollover, h, m))
     {
      Print("RolloverClose: the rollover time must be HH:MM, e.g. 17:00");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_endSec   = (h * 60 + m) * 60;
   g_startSec = g_endSec - InpMinutesBefore * 60;
   if(InpMinutesBefore < 1 || g_startSec < 0)
     {
      Print("RolloverClose: minutes before the rollover must be from 1 to ", g_endSec / 60);
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_trade.SetDeviationInPoints((ulong)(InpDeviation > 0 ? InpDeviation : 0));
   g_trade.LogLevel(LOG_LEVEL_ERRORS);
   EventSetTimer(1);
   OnTimer();
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   Comment("");
  }
//+------------------------------------------------------------------+
//| All the work is on the timer, so quiet charts don't delay it.    |
//+------------------------------------------------------------------+
void OnTick()
  {
  }
//+------------------------------------------------------------------+
void OnTimer()
  {
   datetime now = NowGmt(), o = 0, c = 0;
   bool found    = NextWindow(now, o, c);
   bool inWindow = found && now >= o;

   // the window ended (also when the timer missed its last seconds)
   if(g_winEnd != 0 && (!inWindow || c != g_winEnd))
      FinishWindow();

   if(inWindow)
     {
      if(g_winEnd == 0)
         StartWindow(c, now);
      if(now >= g_nextPass)
        {
         ClosePass();
         g_nextPass = (g_leftCount > 0) ? (datetime)((long)now + RCL_RETRY_SEC) : (datetime)0;
        }
     }
   ShowStatus(now, found, o, c, inWindow);
  }
//+------------------------------------------------------------------+
void StartWindow(const datetime c, const datetime now)
  {
   g_winEnd      = c;
   g_winDay      = NyDate(now);
   g_nextPass    = 0;
   g_closed      = 0;
   g_deleted     = 0;
   g_leftCount   = 0;
   g_left        = "";
   g_lastFails   = "";
   g_failAlerted = false;
   g_doneAlerted = 0;
   string block = TradeBlock();
   if(block != "" && OpenCount() > 0)
     {
      Notify(StringFormat("RolloverClose: can't close trades before the rollover: %s", block));
      g_failAlerted = true;
     }
  }
//+------------------------------------------------------------------+
void FinishWindow()
  {
   string day = DayText(g_winDay);
   UpdateLeft();
   if(g_leftCount > 0)
     {
      g_last = StringFormat("Last: %s, closed %d, still open at the rollover: %s", day, g_closed, g_left);
      Notify(StringFormat("RolloverClose: %d still open at the rollover: %s", g_leftCount, g_left));
     }
   else if(g_closed + g_deleted > 0)
      g_last = StringFormat("Last: %s, closed %d%s, none left", day, g_closed,
                            g_deleted > 0 ? StringFormat(", deleted %d pending", g_deleted) : "");
   else
      g_last = StringFormat("Last: %s, nothing was open", day);
   g_winEnd = 0;
  }
//+------------------------------------------------------------------+
//| One attempt at closing everything. Alerts once when it has all   |
//| closed, and once at the first failure in the window.             |
//+------------------------------------------------------------------+
void ClosePass()
  {
   if(OpenCount() == 0)
     {
      g_leftCount = 0;
      g_left      = "";
      g_lastFails = "";
      return;
     }
   string block = TradeBlock();
   int    done  = 0;
   string fails = "";
   if(block == "")
     {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0)
            continue;
         string sym = PositionGetString(POSITION_SYMBOL);
         double vol = PositionGetDouble(POSITION_VOLUME);
         double pl  = PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
         g_trade.SetTypeFillingBySymbol(sym);
         if(g_trade.PositionClose(ticket) && Accepted())
           {
            done++;
            PrintFormat("RolloverClose: closed %s #%I64u, %.2f lots, %.2f %s", sym, ticket, vol, pl,
                        AccountInfoString(ACCOUNT_CURRENCY));
           }
         else if(PositionSelectByTicket(ticket))
            fails += StringFormat("%s%s #%I64u: %s", fails == "" ? "" : "; ", sym, ticket, Reason());
        }
      if(InpDeletePending)
         for(int i = OrdersTotal() - 1; i >= 0; i--)
           {
            ulong ticket = OrderGetTicket(i);
            if(ticket == 0 || !IsPending((ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE)))
               continue;
            string sym = OrderGetString(ORDER_SYMBOL);
            if(g_trade.OrderDelete(ticket) && Accepted())
              {
               g_deleted++;
               PrintFormat("RolloverClose: deleted pending order %s #%I64u", sym, ticket);
              }
            else if(OrderSelect(ticket))
               fails += StringFormat("%s%s order #%I64u: %s", fails == "" ? "" : "; ", sym, ticket, Reason());
           }
     }
   g_closed += done;
   UpdateLeft();

   // a failure is printed when it changes and alerted once a window;
   // something still in flight or opened during the pass is just retried
   if(fails != "" && fails != g_lastFails)
      Print("RolloverClose: couldn't close ", fails, ". Retrying till the rollover.");
   g_lastFails = fails;
   string why = (block != "") ? block : fails;
   if(g_leftCount > 0 && why != "" && !g_failAlerted)
     {
      Notify(StringFormat("RolloverClose: couldn't close %s. Retrying till the rollover.",
                          block != "" ? g_left + " (" + block + ")" : fails));
      g_failAlerted = true;
     }
   int total = g_closed + g_deleted;
   if(g_leftCount == 0 && total > g_doneAlerted)
     {
      Notify(StringFormat("RolloverClose: closed %d trade%s%s before the rollover", g_closed, g_closed == 1 ? "" : "s",
                          g_deleted > 0 ? StringFormat(" and deleted %d pending", g_deleted) : ""));
      g_doneAlerted = total;
     }
  }
//+------------------------------------------------------------------+
//| What is still open, counted and named for the chart and alerts.  |
//+------------------------------------------------------------------+
void UpdateLeft()
  {
   g_leftCount = OpenCount();
   g_left      = "";
   int named = 0;
   for(int i = 0; i < PositionsTotal() && named < RCL_LEFT_SHOWN; i++)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      g_left += StringFormat("%s%s #%I64u", named == 0 ? "" : ", ", PositionGetString(POSITION_SYMBOL), ticket);
      named++;
     }
   if(g_leftCount > named)
      g_left += StringFormat("%s%d more", named == 0 ? "" : " +", g_leftCount - named);
  }
//+------------------------------------------------------------------+
//| The server took the close / delete. PLACED: accepted, filling.   |
//+------------------------------------------------------------------+
bool Accepted()
  {
   uint rc = g_trade.ResultRetcode();
   return(rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED);
  }
//+------------------------------------------------------------------+
//| Positions, plus pending orders when they are deleted too.        |
//+------------------------------------------------------------------+
int OpenCount()
  {
   int n = PositionsTotal();
   if(InpDeletePending)
      for(int i = OrdersTotal() - 1; i >= 0; i--)
        {
         ulong ticket = OrderGetTicket(i);
         if(ticket != 0 && IsPending((ENUM_ORDER_TYPE)OrderGetInteger(ORDER_TYPE)))
            n++;
        }
   return(n);
  }
//+------------------------------------------------------------------+
bool IsPending(const ENUM_ORDER_TYPE type)
  {
   return(type == ORDER_TYPE_BUY_LIMIT || type == ORDER_TYPE_SELL_LIMIT ||
          type == ORDER_TYPE_BUY_STOP || type == ORDER_TYPE_SELL_STOP ||
          type == ORDER_TYPE_BUY_STOP_LIMIT || type == ORDER_TYPE_SELL_STOP_LIMIT);
  }
//+------------------------------------------------------------------+
string Reason()
  {
   uint rc = g_trade.ResultRetcode();
   if(rc == 0)
      return(StringFormat("error %d", GetLastError()));
   return(StringFormat("%s (%u)", g_trade.ResultRetcodeDescription(), rc));
  }
//+------------------------------------------------------------------+
//| Why the EA can't trade, or "" when it can.                       |
//+------------------------------------------------------------------+
string TradeBlock()
  {
   if(!TerminalInfoInteger(TERMINAL_CONNECTED))
      return("no connection to the broker");
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
      return("Algo Trading is off (toolbar button)");
   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
      return("Allow Algo Trading is off in the EA's settings");
   if(!AccountInfoInteger(ACCOUNT_TRADE_EXPERT))
      return("the broker doesn't allow EAs on this account");
   if(!AccountInfoInteger(ACCOUNT_TRADE_ALLOWED))
      return("trading is off on this login (investor password?)");
   return("");
  }
//+------------------------------------------------------------------+
void Notify(const string msg)
  {
   Print(msg);
   if(InpAlert)
      Alert(msg);
   if(InpPush && !MQLInfoInteger(MQL_TESTER))
      SendNotification(msg);
  }
//+------------------------------------------------------------------+
//| The chart comment: when it closes, in New York, server and PC    |
//| time, the countdown, and the last window's result.               |
//+------------------------------------------------------------------+
void ShowStatus(const datetime now, const bool found, const datetime o, const datetime c, const bool inWindow)
  {
   string s = StringFormat("RolloverClose %s: closes all trades at %s New York\n", RCL_VERSION, Hhmm(g_startSec));
   if(found)
      s += StringFormat("= %s server, %s this PC. Rollover %s New York.\n",
                        TimeToString((datetime)((long)o + ServerOffset()), TIME_MINUTES),
                        TimeToString((datetime)((long)o + PcOffset()), TIME_MINUTES), Hhmm(g_endSec));
   if(inWindow)
     {
      s += StringFormat("CLOSING, rollover in %s: closed %d", Dur((long)(c - now)), g_closed);
      if(g_deleted > 0)
         s += StringFormat(", deleted %d pending", g_deleted);
      s += (g_leftCount > 0) ? StringFormat(", %d left: %s\n", g_leftCount, g_left) : ", none open\n";
     }
   else if(found)
      s += StringFormat("Next: %s, in %s. Open now: %d\n", DayText(NyDate(o)), Dur((long)(o - now)), PositionsTotal());
   if(g_last != "")
      s += g_last + "\n";
   string block = TradeBlock();
   if(block != "")
      s += "WARNING: " + block + ", so it can't close trades\n";
   if(s != g_shown)
     {
      Comment(s);
      g_shown = s;
     }
  }
//+------------------------------------------------------------------+
//| Time. New York's offset follows U.S. daylight saving, decided by |
//| date alone: it changes at weekends and the window is weekdays.   |
//+------------------------------------------------------------------+
datetime NowGmt()
  {
   // the tester's TimeGMT() is server time: assume a New York close
   // server there (GMT+2, GMT+3 in U.S. summer), like most FX brokers
   if(MQLInfoInteger(MQL_TESTER))
     {
      datetime s = TimeCurrent();
      return((datetime)((long)s - (UsDst(DayStart(s)) ? 3 : 2) * 3600));
     }
   return(TimeGMT());
  }
//+------------------------------------------------------------------+
int NyOffset(const datetime day)         // New York minus GMT
  {
   return((UsDst(day) ? -4 : -5) * 3600);
  }
//+------------------------------------------------------------------+
datetime NyDate(const datetime gmt)      // 00:00 of the New York date
  {
   return(DayStart((datetime)((long)gmt + NyOffset(DayStart(gmt)))));
  }
//+------------------------------------------------------------------+
//| The window open now, or the next one: Monday to Friday by the    |
//| New York date. o / c are GMT.                                    |
//+------------------------------------------------------------------+
bool NextWindow(const datetime now, datetime &o, datetime &c)
  {
   datetime day = NyDate(now);
   for(int k = 0; k < 8; k++, day += 86400)
     {
      int dow = DayOfWeek(day);
      if(dow < 1 || dow > 5)
         continue;
      o = (datetime)((long)day + g_startSec - NyOffset(day));
      c = (datetime)((long)day + g_endSec - NyOffset(day));
      if(c > now)
         return(true);
     }
   return(false);
  }
//+------------------------------------------------------------------+
int ServerOffset()                       // server minus GMT, whole quarter hours
  {
   if(MQLInfoInteger(MQL_TESTER))
      return((UsDst(DayStart(TimeCurrent())) ? 3 : 2) * 3600);
   long off = (long)TimeTradeServer() - (long)TimeGMT();
   return((int)(MathRound(off / 900.0) * 900));
  }
//+------------------------------------------------------------------+
int PcOffset()                           // this PC minus GMT, whole quarter hours
  {
   long off = (long)TimeLocal() - (long)TimeGMT();
   return((int)(MathRound(off / 900.0) * 900));
  }
//+------------------------------------------------------------------+
string Hhmm(const int sec)
  {
   return(StringFormat("%02d:%02d", sec / 3600, (sec % 3600) / 60));
  }
//+------------------------------------------------------------------+
string DayText(const datetime day)
  {
   MqlDateTime d;
   TimeToStruct(day, d);
   string mon[12] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
   return(StringFormat("%s %d %s", g_dayName[d.day_of_week], d.day, mon[d.mon - 1]));
  }
//+------------------------------------------------------------------+
string Dur(const long sec)
  {
   long s = (sec > 0) ? sec : 0;
   if(s >= 86400)
      return(StringFormat("%dd %dh", (int)(s / 86400), (int)((s % 86400) / 3600)));
   if(s >= 3600)
      return(StringFormat("%dh %02dm", (int)(s / 3600), (int)((s % 3600) / 60)));
   return(StringFormat("%dm %02ds", (int)(s / 60), (int)(s % 60)));
  }
//+------------------------------------------------------------------+
bool ParseHHMM(const string text, int &h, int &m)
  {
   string s = text;
   StringTrimLeft(s);
   StringTrimRight(s);
   string p[];
   if(StringSplit(s, ':', p) != 2 || StringLen(p[0]) < 1 || StringLen(p[1]) != 2)
      return(false);
   for(int k = 0; k < 2; k++)
      for(int j = 0; j < StringLen(p[k]); j++)
        {
         ushort ch = StringGetCharacter(p[k], j);
         if(ch < '0' || ch > '9')
            return(false);
        }
   h = (int)StringToInteger(p[0]);
   m = (int)StringToInteger(p[1]);
   return(h <= 23 && m <= 59);
  }
//+------------------------------------------------------------------+
//| Dates: a copy of Include/IndexSessions.mqh's.                    |
//+------------------------------------------------------------------+
datetime DayStart(const datetime t)
  {
   return((datetime)(((long)t / 86400) * 86400));
  }
//+------------------------------------------------------------------+
int DayOfWeek(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.day_of_week);
  }
//+------------------------------------------------------------------+
datetime MakeDate(const int y, const int m, const int d)
  {
   MqlDateTime s;
   ZeroMemory(s);
   s.year = y;
   s.mon  = m;
   s.day  = d;
   return(StructToTime(s));
  }
//+------------------------------------------------------------------+
datetime NthSunday(const int y, const int m, const int nth)
  {
   datetime first = MakeDate(y, m, 1);
   int add = (7 - DayOfWeek(first)) % 7 + 7 * (nth - 1);
   return(first + add * 86400);
  }
//+------------------------------------------------------------------+
int YearOf(const datetime t)
  {
   MqlDateTime d;
   TimeToStruct(t, d);
   return(d.year);
  }
//+------------------------------------------------------------------+
bool UsDst(const datetime day)      // 2nd Sunday of March to 1st Sunday of November
  {
   int y = YearOf(day);
   return(day >= NthSunday(y, 3, 2) && day < NthSunday(y, 11, 1));
  }
//+------------------------------------------------------------------+
