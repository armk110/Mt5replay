//+------------------------------------------------------------------+
//| mql5_stub.cpp - the file API of the harness emulation layer        |
//+------------------------------------------------------------------+
#include "mql5_stub.h"
#include <string>
#include <sys/stat.h>

namespace
  {
#define MAXFILES 64
FILE      *g_f[MAXFILES];
std::string g_name[MAXFILES];
int        g_lastErr=0;

//--- MQL5 paths look like "MT5Replay\\journal.csv"; keep them in harness_files/
std::string LocalPath(const std::string &p)
  {
   std::string s=p;
   for(size_t i=0; i<s.size(); i++)
      if(s[i]=='\\')
         s[i]='/';
   if(!s.empty() && s[0]!='/')
      s="harness_files/"+s;
   return s;
  }
void MakeParents(const std::string &path)
  {
   for(size_t i=1; i<path.size(); i++)
      if(path[i]=='/')
         mkdir(path.substr(0,i).c_str(),0777);
  }
  }

int FileOpen(const string &name,int flags,int delim)
  {
   (void)delim;
   std::string path=LocalPath(name.v);
   const char *mode;
   if((flags&FILE_READ) && (flags&FILE_WRITE))
      mode="r+b";
   else if(flags&FILE_WRITE)
      mode="wb";
   else
      mode="rb";
   if((flags&FILE_READ) && (flags&FILE_WRITE))
     {
      FILE *probe=fopen(path.c_str(),"rb");
      if(!probe)
         mode="w+b";
      else
         fclose(probe);
     }
   MakeParents(path);
   FILE *f=fopen(path.c_str(),mode);
   if(!f)
     {
      g_lastErr=5004;
      return INVALID_HANDLE;
     }
   for(int i=0; i<MAXFILES; i++)
      if(!g_f[i])
        {
         g_f[i]=f;
         g_name[i]=path;
         return i;
        }
   fclose(f);
   g_lastErr=5001;
   return INVALID_HANDLE;
  }

void FileClose(int h)
  {
   if(h<0 || h>=MAXFILES || !g_f[h])
      return;
   fclose(g_f[h]);
   g_f[h]=NULL;
  }

bool FileIsOpen(int h) { return (h>=0 && h<MAXFILES && g_f[h]!=NULL); }

int FileSeek(int h,long offset,int origin)
  {
   if(!FileIsOpen(h)) { g_lastErr=5008; return -1; }
   int o=(origin==SEEK_END ? SEEK_END : (origin==SEEK_CUR ? SEEK_CUR : SEEK_SET));
   return (fseek(g_f[h],offset,o)==0 ? 1 : -1);
  }

bool FileIsEnding(int h)
  {
   if(!FileIsOpen(h)) return true;
   int c=fgetc(g_f[h]);
   if(c==EOF) return true;
   ungetc(c,g_f[h]);
   return false;
  }

bool FileIsLineEnding(int h)
  {
   if(!FileIsOpen(h)) return false;
   int c=fgetc(g_f[h]);
   if(c==EOF) return false;
   ungetc(c,g_f[h]);
   return (c=='\n' || c=='\r');
  }

string FileReadString(int h,int len)
  {
   if(!FileIsOpen(h)) { g_lastErr=5008; return string(""); }
   char b[MQL5_STUB_STRLEN];
   if(len>0)
     {
      size_t got=fread(b,1,(size_t)len,g_f[h]);
      b[got]=0;
      return string(b);
     }
   if(!fgets(b,sizeof(b),g_f[h]))
      return string("");
   size_t n=strlen(b);
   while(n>0 && (b[n-1]=='\n' || b[n-1]=='\r'))
      b[--n]=0;
   return string(b);
  }

double FileReadNumber(int h)
  {
   string s=FileReadString(h);
   return atof(s.v);
  }

bool FileWriteString(int h,const string &s)
  {
   if(!FileIsOpen(h)) { g_lastErr=5008; return false; }
   size_t n=strlen(s.v);
   return (fwrite(s.v,1,n,g_f[h])==n);
  }

bool FileWrite(int h,const string &s) { return FileWriteString(h,s); }

ulong FileSize(int h)
  {
   if(!FileIsOpen(h)) return 0;
   long cur=ftell(g_f[h]);
   fseek(g_f[h],0,SEEK_END);
   long end=ftell(g_f[h]);
   fseek(g_f[h],cur,SEEK_SET);
   return (ulong)end;
  }

bool FileIsExist(const string &name,int common_flag)
  {
   (void)common_flag;
   struct stat st;
   return (stat(LocalPath(name.v).c_str(),&st)==0);
  }

bool FileMove(const string &src,int src_flag,const string &dst,int dst_flag)
  {
   (void)src_flag;
   (void)dst_flag;
   std::string a=LocalPath(src.v),b=LocalPath(dst.v);
   remove(b.c_str());
   return (rename(a.c_str(),b.c_str())==0);
  }

bool FileDelete(const string &name,int common_flag)
  {
   (void)common_flag;
   return (remove(LocalPath(name.v).c_str())==0);
  }

int FileReadBytes(int h,void *buf,int len)
  {
   if(!FileIsOpen(h) || len<=0)
      return 0;
   return (int)fread(buf,1,(size_t)len,g_f[h]);
  }

int GetLastError() { return g_lastErr; }
void ResetLastError() { g_lastErr=0; }
