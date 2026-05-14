//+------------------------------------------------------------------+
//| LTRG_Basket.mqh — position scan / comment helpers                |
//+------------------------------------------------------------------+
#ifndef LTRG_BASKET_MQH
#define LTRG_BASKET_MQH

#include "LTRG_Types.mqh"

string LTRG_PosCommentEncode(const int leg,const long initVol)
  {
   return(StringFormat("L%dv%d",leg,(int)initVol));
  }

bool LTRG_PosCommentDecode(const string cmt,int &leg,long &initVol)
  {
   leg=0;
   initVol=0;
   const int pL=StringFind(cmt,"L",0);
   const int pV=StringFind(cmt,"v",0);
   if(pL<0 || pV<=pL)
      return(false);
   const string sLeg=StringSubstr(cmt,pL+1,pV-(pL+1));
   const string sIv=StringSubstr(cmt,pV+1);
   leg=(int)StringToInteger(sLeg);
   initVol=(long)StringToInteger(sIv);
   return(leg>0 && initVol>=0);
  }

bool LTRG_RebuildBasketFromPositions(const string sym,const ulong magic,BasketRuntime &b)
  {
   ZeroMemory(b);
   double volSum=0.0;
   double valSum=0.0;
   datetime oldestTime=LONG_MAX;
   double oldestPrice=0.0;
   datetime newestTime=0;
   double newestPrice=0.0;
   int maxLeg=0;
   long minIv=LONG_MAX;
   bool haveType=false;
   ENUM_POSITION_TYPE t=POSITION_TYPE_BUY;
   int count=0;

   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      const ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL)!=sym)
         continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
         continue;

      const ENUM_POSITION_TYPE pt=(ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      if(!haveType)
        {
         haveType=true;
         t=pt;
        }
      else if(t!=pt)
         return(false);

      const double vol=PositionGetDouble(POSITION_VOLUME);
      const double price=PositionGetDouble(POSITION_PRICE_OPEN);
      const datetime tm=(datetime)PositionGetInteger(POSITION_TIME);

      int leg=0;
      long iv=0;
      if(!LTRG_PosCommentDecode(PositionGetString(POSITION_COMMENT),leg,iv))
        {
         leg=count+1;
         iv=0;
        }
      maxLeg=MathMax(maxLeg,leg);
      if(iv>0)
         minIv=(minIv==LONG_MAX? iv : MathMin(minIv,iv));

      volSum+=vol;
      valSum+=price*vol;
      if(tm<=oldestTime)
        {
         oldestTime=tm;
         oldestPrice=price;
        }
      if(tm>=newestTime)
        {
         newestTime=tm;
         newestPrice=price;
        }
      count++;
     }

   if(count<=0 || volSum<=0.0 || !haveType)
      return(false);

   b.legs=count;
   b.type=t;
   b.volumeLots=volSum;
   b.avgPrice=valSum/volSum;
   b.firstEntryPrice=oldestPrice;
   b.lastEntryPrice=newestPrice;
   b.initialSweepVolume=(minIv==LONG_MAX? 0 : minIv);
   b.signalSweepLevel=0.0;
   return(true);
  }

int LTRG_CountOurPositions(const string sym,const ulong magic)
  {
   int c=0;
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      const ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL)!=sym)
         continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
         continue;
      c++;
     }
   return(c);
  }

#endif // LTRG_BASKET_MQH
