//+------------------------------------------------------------------+
//| mql5_stub.h - a small MQL5 emulation layer for the offline harness |
//|                                                                  |
//| NOT part of the Expert Advisor. tests/harness compiles the real     |
//| RP_*.mqh files against this header so the in-EA self-test           |
//| (RpSelfTest) can actually run without MetaTrader: the panel, the    |
//| chart objects, the calendar and the market data are no-ops here.    |
//+------------------------------------------------------------------+
#pragma once
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <cstdarg>
#include <cstdint>
#include <ctime>
#include <initializer_list>

#ifndef DBL_MAX
#define DBL_MAX 1.7976931348623158e+308
#endif
#ifndef DBL_MIN
#define DBL_MIN 2.2250738585072014e-308
#endif
#ifndef INT_MAX
#define INT_MAX 2147483647
#endif
#ifndef INT_MIN
#define INT_MIN (-2147483647-1)
#endif

//--- MQL5 primitive types -------------------------------------------
typedef long long          datetime;
typedef unsigned int       uint;
#define ulong unsigned long long
typedef unsigned char      uchar;
typedef unsigned short     ushort;
typedef unsigned int       color;
typedef int                ENUM_TIMEFRAMES;
typedef int                ENUM_LINE_STYLE;
typedef int                ENUM_OBJECT;
typedef int                ENUM_ANCHOR_POINT;
typedef int                ENUM_APPLIED_PRICE;

//--- MQL5 string: fixed buffer, so copies behave by value -----------
#define MQL5_STUB_STRLEN 6144

struct string
  {
   char v[MQL5_STUB_STRLEN];
   string() { v[0]=0; }
   string(const char *s) { set(s); }
   string(char c) { v[0]=c; v[1]=0; }
   string(bool b) { set(b ? "true" : "false"); }
   string(int x) { snprintf(v,sizeof(v),"%d",x); }
   string(unsigned x) { snprintf(v,sizeof(v),"%u",x); }
   string(long x) { snprintf(v,sizeof(v),"%ld",x); }
   string(long long x) { snprintf(v,sizeof(v),"%lld",x); }
   string(double x) { snprintf(v,sizeof(v),"%.8f",x); }
   void set(const char *s)
     {
      if(!s) { v[0]=0; return; }
      strncpy(v,s,MQL5_STUB_STRLEN-1);
      v[MQL5_STUB_STRLEN-1]=0;
     }
   string &operator=(const char *s) { set(s); return *this; }
   string &operator=(const string &s) { memcpy(v,s.v,sizeof(v)); return *this; }
   string &operator+=(const char *s)
     {
      size_t n=strlen(v);
      if(n<MQL5_STUB_STRLEN-1)
         strncat(v,s,MQL5_STUB_STRLEN-1-n);
      return *this;
     }
   string &operator+=(const string &s) { return (*this)+=s.v; }
   operator const char *() const { return v; }
  };

inline string operator+(const string &a,const string &b) { string r=a; r+=b; return r; }
inline string operator+(const string &a,const char *b) { string r=a; r+=b; return r; }
inline string operator+(const char *a,const string &b) { string r=a; r+=b; return r; }
inline bool operator==(const string &a,const string &b) { return strcmp(a.v,b.v)==0; }
inline bool operator!=(const string &a,const string &b) { return strcmp(a.v,b.v)!=0; }
inline bool operator==(const string &a,const char *b) { return strcmp(a.v,b)==0; }
inline bool operator!=(const string &a,const char *b) { return strcmp(a.v,b)!=0; }
inline bool operator==(const char *a,const string &b) { return strcmp(a,b.v)==0; }
inline bool operator!=(const char *a,const string &b) { return strcmp(a,b.v)!=0; }
inline bool operator<(const string &a,const string &b) { return strcmp(a.v,b.v)<0; }
inline bool operator>(const string &a,const string &b) { return strcmp(a.v,b.v)>0; }
inline bool operator<=(const string &a,const string &b) { return strcmp(a.v,b.v)<=0; }
inline bool operator>=(const string &a,const string &b) { return strcmp(a.v,b.v)>=0; }

//--- dynamic array with MQL5 semantics (trivially copyable) ---------
template <class T>
struct MqlArray
  {
   T  *d;
   int n;
   int cap;
   MqlArray() : d(NULL), n(0), cap(0) {}
   void reserve(int c)
     {
      if(c<=cap)
         return;
      int nc=(c<8 ? 8 : c*2);
      T *p=(T *)realloc(d,sizeof(T)*nc);
      if(!p) { fprintf(stderr,"harness: out of memory\n"); abort(); }
      d=p;
      cap=nc;
     }
   T &operator[](int i)
     {
      if(i>=cap) reserve(i+1);
      if(i>=n) n=i+1;
      return d[i];
     }
   const T &operator[](int i) const { return d[i]; }
  };

template <class T> int ArraySize(const MqlArray<T> &a) { return a.n; }

template <class T, int N> int ArraySize(const T (&)[N]) { return N; }
template <class T> bool ArrayResize(MqlArray<T> &a,int n,int reserve=0)
  {
   if(n<0) return false;
   a.reserve(n+reserve);
   if(n>a.n) memset(a.d+a.n,0,sizeof(T)*(n-a.n));
   a.n=n;
   return true;
  }
template <class T> MqlArray<T> MkResized(int n)
  {
   MqlArray<T> a;
   for(int i=0; i<n; i++)
      a[i]=T();
   return a;
  }
template <class T> MqlArray<T> MkArr(std::initializer_list<T> l)
  {
   MqlArray<T> a;
   int i=0;
   for(const T &v : l)
      a[i++]=v;
   return a;
  }
template <class T> void ArrayFree(MqlArray<T> &a) { a.n=0; }
template <class T> bool ArraySetAsSeries(MqlArray<T> &,bool) { return true; }
template <class T, int N> bool ArraySetAsSeries(T (&)[N],bool) { return true; }
template <class T> void ArrayInitialize(MqlArray<T> &a,T v)
  {
   for(int i=0; i<a.n; i++)
      a.d[i]=v;
  }
template <class T> int ArrayMaximum(const MqlArray<T> &a,int start=0,int count=-1)
  {
   if(a.n<=0) return -1;
   if(count<0 || start+count>a.n) count=a.n-start;
   int bi=start;
   for(int i=start+1; i<start+count; i++) if(a.d[i]>a.d[bi]) bi=i;
   return bi;
  }
template <class T> int ArrayMinimum(const MqlArray<T> &a,int start=0,int count=-1)
  {
   if(a.n<=0) return -1;
   if(count<0 || start+count>a.n) count=a.n-start;
   int bi=start;
   for(int i=start+1; i<start+count; i++) if(a.d[i]<a.d[bi]) bi=i;
   return bi;
  }

//--- structs --------------------------------------------------------
struct MqlDateTime
  {
   int year,mon,day,hour,min,sec,day_of_week,day_of_year;
  };
struct MqlTick
  {
   datetime time;
   double   bid,ask,last;
   ulong    volume;
   long     time_msc;
   uint     flags;
   double   volume_real;
  };
struct MqlRates
  {
   datetime time;
   double   open,high,low,close;
   long     tick_volume;
   int      spread;
   long     real_volume;
  };
struct MqlCalendarValue
  {
   ulong    id,event_id;
   datetime time,period;
   int      revision;
   long     actual_value,prev_value,revised_prev_value,forecast_value;
   int      impact_type;
  };
struct MqlCalendarEvent
  {
   ulong id,country_id;
   int   type,sector,importance,frequency,unit,multiplier,digits;
   ulong source_url,event_code;
   string name;
  };
struct MqlCalendarCountry
  {
   ulong  id;
   string name,code,currency,currency_symbol,url_name;
  };

//--- memory ---------------------------------------------------------
template <class T> void ZeroMemory(T &x) { memset(&x,0,sizeof(T)); }

//--- math -----------------------------------------------------------
template <class A, class B> auto MathMax(A a,B b) -> decltype(a>b ? a : b) { return (a>b ? a : b); }
template <class A, class B> auto MathMin(A a,B b) -> decltype(a<b ? a : b) { return (a<b ? a : b); }
inline double MathAbs(double x) { return fabs(x); }
inline int    MathAbs(int x) { return x<0 ? -x : x; }
inline long   MathAbs(long x) { return x<0 ? -x : x; }
inline double MathRound(double x) { return (x<0 ? -floor(-x+0.5) : floor(x+0.5)); }
inline double MathFloor(double x) { return floor(x); }
inline double MathCeil(double x) { return ceil(x); }
inline double MathPow(double a,double b) { return pow(a,b); }
inline double MathSqrt(double x) { return sqrt(x); }
inline double MathLog(double x) { return log(x); }
inline bool   MathIsValidNumber(double x) { return x==x && x<1e308 && x>-1e308; }
inline double NormalizeDouble(double v,int digits)
  {
   double p=pow(10.0,digits);
   return (v<0 ? -floor(-v*p+0.5) : floor(v*p+0.5))/p;
  }

//--- output ---------------------------------------------------------
inline void PrintOne(const string &s) { fputs(s.v,stderr); }
inline void PrintOne(const char *s) { fputs(s,stderr); }
inline void PrintOne(bool b) { fputs(b ? "true" : "false",stderr); }
inline void PrintOne(int v) { fprintf(stderr,"%d",v); }
inline void PrintOne(long v) { fprintf(stderr,"%ld",v); }
inline void PrintOne(long long v) { fprintf(stderr,"%lld",v); }
inline void PrintOne(unsigned long long v) { fprintf(stderr,"%llu",v); }
inline void PrintOne(double v) { fprintf(stderr,"%.8f",v); }
inline void PrintOne(color c) { fprintf(stderr,"%u",c); }
inline void Print() { fputc('\n',stderr); }
template <class A, class... R> void Print(A a,R... r)
  {
   PrintOne(a);
   Print(r...);
  }

//--- conversions ----------------------------------------------------
inline string IntegerToString(long long v,int digits=0)
  {
   char b[64];
   if(digits>0) snprintf(b,sizeof(b),"%0*lld",digits,v);
   else         snprintf(b,sizeof(b),"%lld",v);
   return string(b);
  }
inline string DoubleToString(double v,int digits=8)
  {
   char b[64];
   snprintf(b,sizeof(b),"%.*f",digits,v);
   return string(b);
  }
inline long StringToInteger(const string &s) { return atoll(s.v); }
inline double StringToDouble(const string &s) { return atof(s.v); }
inline string CharToString(char c) { char b[2]= {c,0}; return string(b); }
inline color StringToColor(const string &) { return 0; }
inline string ColorToString(color) { return string(""); }
inline string EnumToString(int) { return string(""); }

//--- strings --------------------------------------------------------
inline int StringLen(const string &s) { return (int)strlen(s.v); }
inline string StringSubstr(const string &s,int start,int len=-1)
  {
   int n=StringLen(s);
   if(start<0 || start>=n || len==0) return string("");
   if(len<0 || start+len>n) len=n-start;
   string r;
   memcpy(r.v,s.v+start,len);
   r.v[len]=0;
   return r;
  }
inline int StringFind(const string &s,const string &sub,int start=0)
  {
   if(start<0) start=0;
   int n=StringLen(s);
   if(start>n) return -1;
   const char *p=strstr(s.v+start,sub.v);
   return p ? (int)(p-s.v) : -1;
  }
inline int StringFind(const string &s,const char *sub,int start=0) { return StringFind(s,string(sub),start); }
inline int StringReplace(string &s,const string &from,const string &to)
  {
   size_t fl=strlen(from.v);
   if(fl==0) return 0;
   char out[MQL5_STUB_STRLEN];
   out[0]=0;
   const char *p=s.v;
   int cnt=0;
   while(true)
     {
      const char *q=strstr(p,from.v);
      size_t room=MQL5_STUB_STRLEN-1-strlen(out);
      if(q==NULL)
        {
         strncat(out,p,room);
         break;
        }
      size_t head=(size_t)(q-p);
      if(head>room) head=room;
      strncat(out,p,head);
      room=MQL5_STUB_STRLEN-1-strlen(out);
      strncat(out,to.v,room);
      p=q+fl;
      cnt++;
     }
   s.set(out);
   return cnt;
  }
inline int StringTrimLeft(string &s)
  {
   int i=0;
   while(s.v[i]==' ' || s.v[i]=='\t' || s.v[i]=='\r' || s.v[i]=='\n') i++;
   if(i>0) { string r(s.v+i); s=r; }
   return i;
  }
inline int StringTrimRight(string &s)
  {
   int n=StringLen(s),i=n;
   while(i>0 && (s.v[i-1]==' ' || s.v[i-1]=='\t' || s.v[i-1]=='\r' || s.v[i-1]=='\n')) i--;
   s.v[i]=0;
   return n-i;
  }
inline int StringTrim(string &s) { int r=StringTrimRight(s); return r+StringTrimLeft(s); }
inline bool StringToUpper(string &s)
  {
   for(int i=0; s.v[i]; i++) if(s.v[i]>='a' && s.v[i]<='z') s.v[i]=(char)(s.v[i]-32);
   return true;
  }
inline bool StringToLower(string &s)
  {
   for(int i=0; s.v[i]; i++) if(s.v[i]>='A' && s.v[i]<='Z') s.v[i]=(char)(s.v[i]+32);
   return true;
  }
inline ushort StringGetCharacter(const string &s,int i)
  {
   int n=StringLen(s);
   return (i>=0 && i<n ? (ushort)(unsigned char)s.v[i] : 0);
  }
template <class ARR>
inline int StringSplit(const string &s,ushort sep,ARR &out)
  {
   ArrayResize(out,0);
   int n=0;
   string cur("");
   int len=StringLen(s);
   for(int i=0; i<=len; i++)
     {
      if(i==len || (ushort)(unsigned char)s.v[i]==sep)
        {
         out[n]=cur;
         n++;
         cur=string("");
        }
      else
        {
         char b[2]= {s.v[i],0};
         cur+=b;
        }
     }
   return n;
  }
template <class... A> string StringFormat(const char *fmt,A... a)
  {
   char b[MQL5_STUB_STRLEN];
   snprintf(b,sizeof(b),fmt,a...);
   return string(b);
  }

//--- time -----------------------------------------------------------
//--- days since 1970.01.01 (Howard Hinnant's civil calendar algorithms)
inline long long DaysFromCivil(int y,int m,int d)
  {
   y-=m<=2;
   long long era=(y>=0 ? y : y-399)/400;
   long long yoe=y-era*400;
   long long doy=(153*(m+(m>2 ? -3 : 9))+2)/5+d-1;
   long long doe=yoe*365+yoe/4-yoe/100+doy;
   return era*146097+doe-719468;
  }
inline void CivilFromDays(long long z,int &y,int &m,int &d)
  {
   z+=719468;
   long long era=(z>=0 ? z : z-146096)/146097;
   long long doe=z-era*146097;
   long long yoe=(doe-doe/1460+doe/36524-doe/146096)/365;
   y=(int)(yoe+era*400);
   long long doy=doe-(365*yoe+yoe/4-yoe/100);
   long long mp=(5*doy+2)/153;
   d=(int)(doy-(153*mp+2)/5+1);
   m=(int)(mp+(mp<10 ? 3 : -9));
   y+=(m<=2);
  }
inline void TimeToStruct(datetime t,MqlDateTime &dt)
  {
   long long secs=t;
   long long days=(secs>=0 ? secs/86400 : (secs-86399)/86400);
   long long rest=secs-days*86400;
   int y=0,m=0,d=0;
   CivilFromDays(days,y,m,d);
   dt.year=y;
   dt.mon=m;
   dt.day=d;
   dt.hour=(int)(rest/3600);
   dt.min=(int)((rest%3600)/60);
   dt.sec=(int)(rest%60);
   long long wd=(days+4)%7;          // 1970.01.01 was a Thursday
   if(wd<0) wd+=7;
   dt.day_of_week=(int)wd;
   dt.day_of_year=(int)(days-DaysFromCivil(y,1,1)+1);
  }
inline datetime StructToTime(const MqlDateTime &dt)
  {
   long long days=DaysFromCivil(dt.year,dt.mon,dt.day);
   return (datetime)(days*86400+dt.hour*3600+dt.min*60+dt.sec);
  }
#define TIME_DATE 1
#define TIME_MINUTES 2
#define TIME_SECONDS 4
inline string TimeToString(datetime t,int mode=TIME_DATE|TIME_MINUTES)
  {
   MqlDateTime dt;
   TimeToStruct(t,dt);
   char b[64];
   if((mode&TIME_DATE) && (mode&TIME_SECONDS))
      snprintf(b,sizeof(b),"%04d.%02d.%02d %02d:%02d:%02d",dt.year,dt.mon,dt.day,dt.hour,dt.min,dt.sec);
   else if(mode&TIME_DATE)
      snprintf(b,sizeof(b),"%04d.%02d.%02d %02d:%02d",dt.year,dt.mon,dt.day,dt.hour,dt.min);
   else
      snprintf(b,sizeof(b),"%02d:%02d",dt.hour,dt.min);
   return string(b);
  }
inline datetime TimeCurrent() { return (datetime)1766570400; }   // 2025.12.24 10:00 UTC
inline datetime TimeLocal() { return TimeCurrent(); }
inline datetime TimeGMT() { return TimeCurrent(); }
inline datetime TimeTradeServer() { return TimeCurrent(); }
inline int TimeHour(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.hour; }
inline int TimeMinute(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.min; }
inline int TimeDay(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.day; }
inline int TimeMonth(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.mon; }
inline int TimeYear(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.year; }
inline int TimeDayOfWeek(datetime t) { MqlDateTime d; TimeToStruct(t,d); return d.day_of_week; }
inline datetime StringToTime(const string &s)
  {
   int y=0,mo=0,d=0,h=0,mi=0,se=0;
   int got=sscanf(s.v,"%d.%d.%d %d:%d:%d",&y,&mo,&d,&h,&mi,&se);
   if(got<3) return 0;
   MqlDateTime dt;
   memset(&dt,0,sizeof(dt));
   dt.year=y;
   dt.mon=mo;
   dt.day=d;
   dt.hour=h;
   dt.min=mi;
   dt.sec=se;
   return StructToTime(dt);
  }
inline datetime StringToTime(const char *s) { return StringToTime(string(s)); }

//--- chart / objects: never needed by the self-test -----------------
#define OBJ_VLINE 0
#define OBJ_HLINE 1
#define OBJ_TREND 2
#define OBJ_TEXT 3
#define OBJ_LABEL 4
#define OBJ_RECTANGLE 5
#define OBJ_ARROW 6
#define ANCHOR_LEFT_UPPER 0
#define STYLE_SOLID 0
#define STYLE_DOT 1
#define STYLE_DASH 2
#define CORNER_LEFT_UPPER 0
#define ALIGN_LEFT 0
#define BORDER_FLAT 0

template <class... A> bool   ObjectCreate(A...) { return true; }
template <class... A> bool   ObjectDelete(A...) { return true; }
template <class... A> bool   ObjectSetInteger(A...) { return true; }
template <class... A> bool   ObjectSetString(A...) { return true; }
template <class... A> bool   ObjectSetDouble(A...) { return true; }
template <class... A> int    ObjectsDeleteAll(A...) { return 0; }
template <class... A> bool   ChartRedraw(A...) { return true; }
template <class... A> double ChartGetDouble(A...) { return 0.0; }
template <class... A> long   ChartGetInteger(A...) { return 0; }
template <class... A> void   Comment(A...) {}

//--- market data: nothing in the harness ----------------------------
#define PERIOD_M1 1
#define PERIOD_M5 5
#define PERIOD_M15 15
#define PERIOD_M30 30
#define PERIOD_H1 60
#define PERIOD_H4 240
#define PERIOD_D1 1440
#define PERIOD_W1 10080
#define PERIOD_MN1 43200
#define SYMBOL_POINT 0
#define SYMBOL_DIGITS 1
#define SYMBOL_SPREAD 2
#define SYMBOL_TRADE_TICK_VALUE 3
#define SYMBOL_TRADE_TICK_SIZE 4
#define SYMBOL_VOLUME_MIN 5
#define SYMBOL_VOLUME_STEP 6
#define SYMBOL_TRADE_STOPS_LEVEL 7
#define SYMBOL_BID 8
#define SYMBOL_ASK 9
#define SYMBOL_TRADE_CONTRACT_SIZE 12
#define SERIES_LASTBAR_DATE 13
#define TERMINAL_CONNECTED 15

template <class... A> double SymbolInfoDouble(A...) { return 0.0; }
template <class... A> long   SymbolInfoInteger(A...) { return 0; }
template <class... A> string SymbolInfoString(A...) { return string("EURUSD"); }
template <class... A> int    CopyRates(A...) { return 0; }
template <class... A> int    CopyTicksRange(A...) { return 0; }
template <class... A> int    CopyTime(A...) { return 0; }
template <class... A> int    CopyTickVolume(A...) { return 0; }
inline long TerminalInfoInteger(int) { return 0; }

//--- calendar: empty ------------------------------------------------
template <class... A> int  CalendarValueHistory(A...) { return 0; }
template <class... A> bool CalendarEventById(A...) { return false; }
template <class... A> bool CalendarCountryById(A...) { return false; }

//--- files: a small real implementation -----------------------------
#define FILE_READ 1
#define FILE_WRITE 2
#define FILE_BIN 4
#define FILE_TXT 16
#define FILE_ANSI 32
#define FILE_SHARE_READ 128
#define FILE_SHARE_WRITE 256
#define FILE_COMMON 4096
#define FILE_REWRITE 8192
#define INVALID_HANDLE (-1)
#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2
#define WHOLE_ARRAY (-1)

int    FileOpen(const string &name,int flags,int delim='\t');
void   FileClose(int h);
int    FileSeek(int h,long offset,int origin);
bool   FileIsEnding(int h);
bool   FileIsLineEnding(int h);
string FileReadString(int h,int len=-1);
double FileReadNumber(int h);
bool   FileWriteString(int h,const string &s);
bool   FileWrite(int h,const string &s);
ulong  FileSize(int h);
bool   FileIsExist(const string &name,int common_flag=0);
bool   FileMove(const string &src,int src_flag,const string &dst,int dst_flag);
bool   FileDelete(const string &name,int common_flag=0);
int    GetLastError();
void   ResetLastError();
int FileReadBytes(int h,void *buf,int len);

template <class T> int FileReadArray(int h,MqlArray<T> &arr,int start=0,int count=WHOLE_ARRAY)
  {
   int want=(count==WHOLE_ARRAY ? 1 : count);
   ArrayResize(arr,start+want);
   int got=FileReadBytes(h,&arr.d[start],(int)(want*sizeof(T)));
   return (int)(got/sizeof(T));
  }
template <class T, int N> int FileReadArray(int h,T (&arr)[N],int start=0,int count=WHOLE_ARRAY)
  {
   (void)h;
   (void)start;
   (void)count;
   (void)arr;
   return 0;
  }

//--- trade: nothing is ever sent ------------------------------------
struct MqlTradeRequest
  {
   int    action,magic,type,type_filling,type_time;
   ulong  order,position,position_by;
   string symbol,comment;
   double volume,price,stoplimit,sl,tp;
   ulong  deviation;
  };
struct MqlTradeResult
  {
   uint   retcode;
   ulong  deal,order;
   double volume,price,bid,ask;
   string comment;
   uint   request_id;
   int    retcode_external;
  };
struct MqlTradeCheckResult
  {
   uint   retcode;
   double balance,equity,profit,margin,margin_free,margin_level;
   string comment;
  };
#define TRADE_ACTION_DEAL 1
#define TRADE_ACTION_PENDING 5
#define TRADE_ACTION_SLTP 6
#define TRADE_ACTION_MODIFY 7
#define TRADE_ACTION_REMOVE 8
#define ORDER_TYPE_BUY 0
#define ORDER_TYPE_SELL 1
#define ORDER_TYPE_BUY_LIMIT 2
#define ORDER_TYPE_SELL_LIMIT 3
#define ORDER_TYPE_BUY_STOP 4
#define ORDER_TYPE_SELL_STOP 5
#define POSITION_TYPE_BUY 0
#define POSITION_TYPE_SELL 1
#define ORDER_FILLING_FOK 0
#define ORDER_TIME_GTC 0
template <class... A> bool  OrderSend(A...) { return false; }
template <class... A> bool  OrderCheck(A...) { return false; }
template <class... A> int   PositionsTotal(A...) { return 0; }
template <class... A> int   OrdersTotal(A...) { return 0; }
template <class... A> bool  PositionSelectByTicket(A...) { return false; }
template <class... A> bool  PositionGetDouble(A...) { return false; }
template <class... A> bool  PositionGetInteger(A...) { return false; }
inline double AccountInfoDouble(int) { return 10000.0; }
inline long   AccountInfoInteger(int) { return 0; }
inline string AccountInfoString(int) { return string(""); }

//--- rest of the chart / custom symbol API used by RP_Feed, RP_Draw, RP_Extras
#define PERIOD_CURRENT 0
#define CHART_AUTOSCROLL 1
#define CHART_COLOR_BACKGROUND 2
#define CHART_END 3
#define CHART_FIRST_VISIBLE_BAR 4
#define CHART_HEIGHT_IN_PIXELS 5
#define CHART_PRICE_MAX 6
#define CHART_PRICE_MIN 7
#define CHART_SCALE 8
#define CHART_SHIFT 9
#define CHART_SHIFT_SIZE 10
#define CHART_WIDTH_IN_PIXELS 11
#define SERIES_FIRSTDATE 17
#define SERIES_SERVER_FIRSTDATE 18
#define OBJPROP_ANCHOR 20
#define OBJPROP_BACK 21
#define OBJPROP_COLOR 22
#define OBJPROP_FILL 23
#define OBJPROP_FONT 24
#define OBJPROP_FONTSIZE 25
#define OBJPROP_HIDDEN 26
#define OBJPROP_PRICE 27
#define OBJPROP_RAY_LEFT 28
#define OBJPROP_RAY_RIGHT 29
#define OBJPROP_SELECTABLE 30
#define OBJPROP_SELECTED 31
#define OBJPROP_STYLE 32
#define OBJPROP_TEXT 33
#define OBJPROP_TIME 34
#define OBJPROP_TIMEFRAMES 35
#define OBJPROP_TOOLTIP 36
#define OBJPROP_WIDTH 37
#define OBJPROP_ZORDER 38
#define OBJ_ALL_PERIODS 39
#define OBJ_NO_PERIODS 40
#define ANCHOR_LEFT_LOWER 41
#define ANCHOR_RIGHT_LOWER 42
#define ANCHOR_RIGHT_UPPER 43
#define STYLE_DASHDOT 44
#define SYMBOL_CURRENCY_BASE 45
#define SYMBOL_CURRENCY_PROFIT 46
#define SYMBOL_VOLUME_MAX 47
#define TICK_FLAG_BID 48
#define TICK_FLAG_ASK 49
#define TICK_FLAG_LAST 50
#define COPY_TICKS_INFO 51
#define LONG_MAX 9223372036854775807LL
#define RP_TZ_AUTO 0   // fallback if RP_Sessions does not define the enum

template <class... A> long   ChartFirst(A...) { return 0; }
template <class... A> long   ChartNext(A...) { return 0; }
template <class... A> long   ChartID(A...) { return 0; }
template <class... A> bool   ChartNavigate(A...) { return true; }
template <class... A> bool   ChartSetDouble(A...) { return true; }
template <class... A> bool   ChartSetInteger(A...) { return true; }
template <class... A> int    ChartPeriod(A...) { return PERIOD_M5; }
template <class... A> string ChartSymbol(A...) { return string("EURUSD"); }
template <class... A> bool   ChartXYToTimePrice(A...) { return false; }
template <class... A> long   ObjectFind(A...) { return -1; }
template <class... A> double ObjectGetDouble(A...) { return 0.0; }
template <class... A> long   ObjectGetInteger(A...) { return 0; }
template <class... A> string ObjectGetString(A...) { return string(""); }
template <class... A> int    PeriodSeconds(A...) { return 300; }
template <class... A> bool   SeriesInfoInteger(A...) { return false; }
template <class... A> bool   SymbolExist(A...) { return true; }
template <class... A> bool   SymbolSelect(A...) { return true; }
template <class... A> string SymbolName(A...) { return string("EURUSD"); }
template <class... A> int    SymbolsTotal(A...) { return 1; }
template <class... A> bool   Sleep(A...) { return true; }
template <class... A> bool   TextSetFont(A...) { return true; }
template <class... A> bool   TextGetSize(A...) { return false; }
template <class... A> bool   CustomSymbolCreate(A...) { return true; }
template <class... A> bool   CustomSymbolSetDouble(A...) { return true; }
template <class... A> bool   CustomSymbolSetInteger(A...) { return true; }
template <class... A> bool   CustomSymbolSetString(A...) { return true; }
template <class... A> bool   CustomRatesDelete(A...) { return true; }
template <class... A> bool   CustomRatesReplace(A...) { return true; }
template <class... A> bool   CustomRatesUpdate(A...) { return true; }
template <class... A> int    CustomTicksAdd(A...) { return 0; }
template <class... A> bool   CustomTicksDelete(A...) { return true; }
template <class... A> bool   CustomTicksReplace(A...) { return true; }
template <class... A> ulong  GetTickCount64() { return 0; }
inline int  _Period = PERIOD_M5;
inline int  _Digits = 5;
inline double _Point = 0.00001;
inline string _Symbol = string("EURUSD");
