//+------------------------------------------------------------------+
//| RP_Sessions.mqh - reusable New-York-time sessions / killzones     |
//|                                                                  |
//| Self-contained. All windows are defined in New York local time;   |
//| conversion to broker server time handles US / EU DST.             |
//+------------------------------------------------------------------+
#ifndef RP_SESSIONS_MQH
#define RP_SESSIONS_MQH

#define TZ_DST_US    0
#define TZ_DST_EU    1
#define TZ_DST_NONE  2

#define SESS_FILL    0   // filled background box (sessions)
#define SESS_BORDER  1   // border-only box (killzones)
#define SESS_DOTTED  2   // dotted box (silver bullet)
#define SESS_LINE    3   // opening price line (midnight open, 08:30)

struct STzConfig
  {
   int               winterOffset;  // broker GMT offset in (northern) winter, hours
   int               dstMode;       // TZ_DST_US / TZ_DST_EU / TZ_DST_NONE
  };

struct SSessDef
  {
   string            name;
   int               startMin;      // NY minutes from midnight
   int               endMin;        // NY minutes from midnight (may be < start = crosses midnight)
   color             clr;
   int               style;         // SESS_*
  };

//--- day-of-month of the n-th Sunday (n>=1) of a month
int TzNthSunday(int year,int month,int nth)
  {
   MqlDateTime dt;
   ZeroMemory(dt);
   dt.year=year;
   dt.mon=month;
   dt.day=1;
   datetime t=StructToTime(dt);
   TimeToStruct(t,dt);
   int firstSunday=1+((7-dt.day_of_week)%7);
   return firstSunday+7*(nth-1);
  }

int TzLastSunday(int year,int month)
  {
   int d=TzNthSunday(year,month,1);
   int dim=31;
   if(month==4 || month==6 || month==9 || month==11)
      dim=30;
   while(d+7<=dim)
      d+=7;
   return d;
  }

//--- DST switches at 02:00 local on the transition Sunday, not at midnight:
//--- the hour is compared too, so the session windows of that one day are right
bool TzUsDst(datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t,dt);
   if(dt.mon>3 && dt.mon<11)
      return true;
   if(dt.mon==3)
     {
      int d=TzNthSunday(dt.year,3,2);
      return (dt.day>d || (dt.day==d && dt.hour>=2));
     }
   if(dt.mon==11)
     {
      int d=TzNthSunday(dt.year,11,1);
      return (dt.day<d || (dt.day==d && dt.hour<2));
     }
   return false;
  }

//--- EU switch is 01:00 UTC on the last Sunday (02:00 / 03:00 local on a GMT+2/+3 feed)
bool TzEuDst(datetime t)
  {
   MqlDateTime dt;
   TimeToStruct(t,dt);
   if(dt.mon>3 && dt.mon<10)
      return true;
   if(dt.mon==3)
     {
      int d=TzLastSunday(dt.year,3);
      return (dt.day>d || (dt.day==d && dt.hour>=1));
     }
   if(dt.mon==10)
     {
      int d=TzLastSunday(dt.year,10);
      return (dt.day<d || (dt.day==d && dt.hour<1));
     }
   return false;
  }

int TzServerOffset(const STzConfig &c,datetime t)
  {
   if(c.dstMode==TZ_DST_US)
      return c.winterOffset+(TzUsDst(t) ? 1 : 0);
   if(c.dstMode==TZ_DST_EU)
      return c.winterOffset+(TzEuDst(t) ? 1 : 0);
   return c.winterOffset;
  }

int TzNYOffset(datetime t)
  {
   return (TzUsDst(t) ? -4 : -5);
  }

//--- hours between server time and NY time at time t
int TzServerMinusNY(const STzConfig &c,datetime t)
  {
   return TzServerOffset(c,t)-TzNYOffset(t);
  }

datetime TzServerToNY(const STzConfig &c,datetime serverT)
  {
   return (datetime)((long)serverT-(long)TzServerMinusNY(c,serverT)*3600);
  }

datetime TzNYToServer(const STzConfig &c,datetime nyT)
  {
   return (datetime)((long)nyT+(long)TzServerMinusNY(c,nyT)*3600);
  }

//--- detect broker winter offset from the live server clock, assuming US-style DST
//--- (the common "New York close" model: GMT+2 winter / GMT+3 summer)
void TzAutoDetect(STzConfig &c)
  {
   long diff=(long)TimeTradeServer()-(long)TimeGMT();
   int off=(int)MathRound((double)diff/3600.0);
   c.dstMode=TZ_DST_US;
   c.winterOffset=off-(TzUsDst(TimeGMT()) ? 1 : 0);
  }

//--- "HH:MM-HH:MM" -> minutes
bool SessParse(string s,int &startMin,int &endMin)
  {
   string parts[];
   if(StringSplit(s,'-',parts)!=2)
      return false;
   string a[],b[];
   if(StringSplit(parts[0],':',a)!=2 || StringSplit(parts[1],':',b)!=2)
      return false;
   startMin=(int)StringToInteger(a[0])*60+(int)StringToInteger(a[1]);
   endMin=(int)StringToInteger(b[0])*60+(int)StringToInteger(b[1]);
   return true;
  }

bool SessInWindow(int nyMin,int startMin,int endMin)
  {
   if(startMin==endMin)
      return false;
   if(startMin<endMin)
      return (nyMin>=startMin && nyMin<endMin);
   return (nyMin>=startMin || nyMin<endMin);
  }

//--- names of all windows (from defs[]) active at server time t, '|' separated
string SessActiveNames(const STzConfig &c,const SSessDef &defs[],int count,datetime serverT)
  {
   datetime ny=TzServerToNY(c,serverT);
   MqlDateTime dt;
   TimeToStruct(ny,dt);
   int m=dt.hour*60+dt.min;
   string res="";
   for(int i=0; i<count; i++)
     {
      if(defs[i].style==SESS_LINE)
         continue;
      if(SessInWindow(m,defs[i].startMin,defs[i].endMin))
         res+=(res=="" ? "" : "|")+defs[i].name;
     }
   if(res=="")
      res="none";
   return res;
  }

//--- server start/end of window i for the NY calendar day that starts at nyDay (00:00 NY)
void SessWindowServer(const STzConfig &c,const SSessDef &d,datetime nyDay,datetime &sStart,datetime &sEnd)
  {
   long st=(long)nyDay+(long)d.startMin*60;
   long en=(long)nyDay+(long)d.endMin*60;
   if(d.style==SESS_LINE)
      en=st+86400;
   else
      if(d.endMin<=d.startMin)
         st-=86400;                    // window crosses midnight: starts the evening before
   sStart=TzNYToServer(c,(datetime)st);
   sEnd=TzNYToServer(c,(datetime)en);
  }

#endif
//+------------------------------------------------------------------+
