//+------------------------------------------------------------------+
//| LTRG_Indicators.mqh                                              |
//+------------------------------------------------------------------+
#ifndef LTRG_INDICATORS_MQH
#define LTRG_INDICATORS_MQH

bool LTRG_VolumeSMAAt(const string sym,const ENUM_TIMEFRAMES tf,const int shift,
                      const int period,double &out)
  {
   if(period<=0 || shift<0)
      return(false);
   double sum=0.0;
   for(int i=0; i<period; i++)
     {
      long v=iVolume(sym,tf,shift+i);
      sum+=(double)v;
     }
   out=sum/(double)period;
   return(true);
  }

bool LTRG_SessionVWAPAt(const string sym,const ENUM_TIMEFRAMES tf,const int shift,double &out)
  {
   if(shift<0)
      return(false);
   datetime t=iTime(sym,tf,shift);
   if(t==0)
      return(false);
   MqlDateTime md;
   TimeToStruct(t,md);
   datetime dayStart=StringToTime(StringFormat("%04d.%02d.%02d 00:00",md.year,md.mon,md.day));
   double num=0.0,den=0.0;
   const int maxBars=2000;
   for(int i=shift; i<maxBars; i++)
     {
      datetime ti=iTime(sym,tf,i);
      if(ti==0 || ti<dayStart)
         break;
      double h=iHigh(sym,tf,i);
      double l=iLow(sym,tf,i);
      double c=iClose(sym,tf,i);
      long   v=iVolume(sym,tf,i);
      if(v<=0)
         continue;
      double tp=(h+l+c)/3.0;
      num+=tp*(double)v;
      den+=(double)v;
     }
   if(den<=0.0)
      return(false);
   out=num/den;
   return(true);
  }

struct LtrgIndicators
  {
   string           sym;
   ENUM_TIMEFRAMES  tf;
   int              atrPeriod;
   int              rsiPeriod;
   int              volMaPeriod;
   int              hATR;
   int              hRSI;

   void Clear()
     {
      sym="";
      tf=PERIOD_CURRENT;
      atrPeriod=14;
      rsiPeriod=14;
      volMaPeriod=20;
      hATR=INVALID_HANDLE;
      hRSI=INVALID_HANDLE;
     }

   bool Init(const string symbol,const ENUM_TIMEFRAMES timeframe,
             const int atrP,const int rsiP,const int volLookback)
     {
      Clear();
      sym=symbol;
      tf=timeframe;
      atrPeriod=atrP;
      rsiPeriod=rsiP;
      volMaPeriod=volLookback;
      hATR=iATR(sym,tf,atrPeriod);
      hRSI=iRSI(sym,tf,rsiPeriod,PRICE_CLOSE);
      if(hATR==INVALID_HANDLE || hRSI==INVALID_HANDLE)
         return(false);
      return(true);
     }

   void Deinit()
     {
      if(hATR!=INVALID_HANDLE)
        {
         IndicatorRelease(hATR);
         hATR=INVALID_HANDLE;
        }
      if(hRSI!=INVALID_HANDLE)
        {
         IndicatorRelease(hRSI);
         hRSI=INVALID_HANDLE;
        }
     }

   bool BufferValue(const int handle,const int buffer,const int shift,double &out) const
     {
      double buf[];
      ArraySetAsSeries(buf,true);
      if(CopyBuffer(handle,buffer,shift,1,buf)!=1)
         return(false);
      out=buf[0];
      return(out==out);
     }

   bool AtrAt(const int shift,double &out) const
     {
      return(BufferValue(hATR,0,shift,out));
     }

   bool RsiAt(const int shift,double &out) const
     {
      return(BufferValue(hRSI,0,shift,out));
     }

   bool VolumeMaAt(const int shift,double &out) const
     {
      return(LTRG_VolumeSMAAt(sym,tf,shift,volMaPeriod,out));
     }
  };

#endif // LTRG_INDICATORS_MQH
