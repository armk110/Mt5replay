//+------------------------------------------------------------------+
//| RP_OpenChart.mq5 - headless attempt to load the EA on a chart.    |
//| Opens RPTEST M5, applies template "rp" (which attaches the EA),   |
//| waits so OnInit and OnTimer can run, then closes the terminal.    |
//| A GitHub Windows runner has no interactive desktop, so no panel   |
//| click can be simulated; this only proves the EA loads and starts. |
//+------------------------------------------------------------------+
void OnStart()
  {
   long id=ChartOpen("RPTEST",PERIOD_M5);
   Print("[OpenChart] ChartOpen id=",id," err=",GetLastError());
   bool applied=ChartApplyTemplate(id,"rp");
   Print("[OpenChart] ChartApplyTemplate=",applied," err=",GetLastError());
   string expert="";
   for(int i=0; i<20; i++)
     {
      Sleep(3000);
      expert=ChartGetString(id,CHART_EXPERT_NAME);
      Print("[OpenChart] wait ",i," expert='",expert,"' bars=",Bars("RPTEST",PERIOD_M5));
      if(expert!="")
         break;
     }
   int h=FileOpen("MT5Replay\\chart_ready.txt",FILE_WRITE|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h!=INVALID_HANDLE)
     {
      FileWriteString(h,"expert="+expert+"\r\n");
      FileWriteString(h,"applied="+(applied?"true":"false")+"\r\n");
      FileClose(h);
     }
   Print("[OpenChart] expert='",expert,"' - waiting 60 s for the EA timer");
   Sleep(60000);
   Print("[OpenChart] done, closing the terminal");
   TerminalClose(0);
  }
