//+------------------------------------------------------------------+
//| RP_OpenChart.mq5 - headless attempt to load the EA on a chart.    |
//| A GitHub Windows runner has no interactive desktop, so no panel   |
//| click can be simulated; this script only tries to attach the EA   |
//| and reports what MT5 answered.                                    |
//+------------------------------------------------------------------+
int g_diag=INVALID_HANDLE;

void Diag(string what)
  {
   Print("[Diag] ",what);
   if(g_diag==INVALID_HANDLE)
      return;
   FileWriteString(g_diag,what+"\r\n");
   FileFlush(g_diag);
  }

void OnStart()
  {
   g_diag=FileOpen("MT5Replay\\diag.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   Diag("diag handle="+IntegerToString(g_diag)+" err="+IntegerToString(GetLastError()));
   Diag("terminal="+TerminalInfoString(TERMINAL_NAME)+" build="+IntegerToString(TerminalInfoInteger(TERMINAL_BUILD)));
   long id=ChartOpen("RPTEST",PERIOD_M5);
   Diag("ChartOpen id="+IntegerToString(id)+" err="+IntegerToString(GetLastError()));
   if(id>0)
     {
      bool applied=ChartApplyTemplate(id,"rp");
      Diag("ChartApplyTemplate="+(applied?"true":"false")+" err="+IntegerToString(GetLastError()));
      Sleep(2000);
      Diag("after apply: expert='"+ChartGetString(id,CHART_EXPERT_NAME)+"' symbol="+ChartSymbol(id)+
           " period="+EnumToString((ENUM_TIMEFRAMES)ChartPeriod(id)));
     }
   int ready=FileOpen("MT5Replay\\chart_ready.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(ready!=INVALID_HANDLE)
     {
      FileWriteString(ready,"chart_open="+IntegerToString(id)+"\r\n");
      FileClose(ready);
     }
   for(int i=0; i<10; i++)
     {
      Sleep(3000);
      Diag("wait "+IntegerToString(i)+" expert='"+ChartGetString(0,CHART_EXPERT_NAME)+"'");
     }
   Diag("done");
   if(g_diag!=INVALID_HANDLE)
      FileClose(g_diag);
   TerminalClose(0);
  }
