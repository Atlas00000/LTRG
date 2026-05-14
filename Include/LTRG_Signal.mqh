//+------------------------------------------------------------------+
//| LTRG_Signal.mqh                                                  |
//+------------------------------------------------------------------+
#ifndef LTRG_SIGNAL_MQH
#define LTRG_SIGNAL_MQH

#include "LTRG_Types.mqh"
#include "LTRG_Indicators.mqh"

bool LTRG_IsPivotLow(const string sym,const ENUM_TIMEFRAMES tf,const int center,const int L)
  {
   if(center<L+1)
      return(false);
   double lc=iLow(sym,tf,center);
   for(int k=1; k<=L; k++)
     {
      if(iLow(sym,tf,center-k)<=lc)
         return(false);
      if(iLow(sym,tf,center+k)<=lc)
         return(false);
     }
   return(true);
  }

bool LTRG_IsPivotHigh(const string sym,const ENUM_TIMEFRAMES tf,const int center,const int L)
  {
   if(center<L+1)
      return(false);
   double hc=iHigh(sym,tf,center);
   for(int k=1; k<=L; k++)
     {
      if(iHigh(sym,tf,center-k)>=hc)
         return(false);
      if(iHigh(sym,tf,center+k)>=hc)
         return(false);
     }
   return(true);
  }

bool LTRG_FindTwoPivotLows(const string sym,const ENUM_TIMEFRAMES tf,const int L,int &cNew,int &cOld)
  {
   cNew=-1;
   cOld=-1;
   const int maxScan=160;
   for(int c=L+1; c<=maxScan; c++)
     {
      if(!LTRG_IsPivotLow(sym,tf,c,L))
         continue;
      if(cNew<0)
        {
         cNew=c;
         continue;
        }
      if(c>cNew)
        {
         cOld=c;
         break;
        }
     }
   return(cNew>0 && cOld>0);
  }

bool LTRG_FindTwoPivotHighs(const string sym,const ENUM_TIMEFRAMES tf,const int L,int &cNew,int &cOld)
  {
   cNew=-1;
   cOld=-1;
   const int maxScan=160;
   for(int c=L+1; c<=maxScan; c++)
     {
      if(!LTRG_IsPivotHigh(sym,tf,c,L))
         continue;
      if(cNew<0)
        {
         cNew=c;
         continue;
        }
      if(c>cNew)
        {
         cOld=c;
         break;
        }
     }
   return(cNew>0 && cOld>0);
  }

bool LTRG_RejectionBuy(const string sym,const ENUM_TIMEFRAMES tf,const int bar,
                       const double minWickBody,const double closePosThresh)
  {
   double o=iOpen(sym,tf,bar);
   double c=iClose(sym,tf,bar);
   double h=iHigh(sym,tf,bar);
   double l=iLow(sym,tf,bar);
   double range=h-l;
   if(range<=0.0)
      return(false);
   double body=MathAbs(c-o);
   double tick=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_SIZE);
   if(tick<=0.0)
      tick=_Point;
   double effBody=MathMax(body,tick);
   double lowerWick=(MathMin(o,c)-l);
   if(lowerWick<minWickBody*effBody)
      return(false);
   double pos=(c-l)/range;
   return(pos>=closePosThresh);
  }

bool LTRG_RejectionSell(const string sym,const ENUM_TIMEFRAMES tf,const int bar,
                        const double minWickBody,const double closePosThresh)
  {
   double o=iOpen(sym,tf,bar);
   double c=iClose(sym,tf,bar);
   double h=iHigh(sym,tf,bar);
   double l=iLow(sym,tf,bar);
   double range=h-l;
   if(range<=0.0)
      return(false);
   double body=MathAbs(c-o);
   double tick=SymbolInfoDouble(sym,SYMBOL_TRADE_TICK_SIZE);
   if(tick<=0.0)
      tick=_Point;
   double effBody=MathMax(body,tick);
   double upperWick=(h-MathMax(o,c));
   if(upperWick<minWickBody*effBody)
      return(false);
   double pos=(h-c)/range;
   return(pos>=closePosThresh);
  }

void LTRG_EvaluateSignal(const LtrgIndicators &ind,
                         const int sweepLookback,
                         const double minSweepDistAtr,
                         const int pivotLookback,
                         const double volMult,
                         const int volLookback,
                         const double vwapDevAtr,
                         const int minSignalScore,
                         const double minWickBody,
                         const double closePosThresh,
                         SignalSnapshot &out)
  {
   ZeroMemory(out);
   out.direction=LTRG_SIG_NONE;
   const string sym=ind.sym;
   const ENUM_TIMEFRAMES tf=ind.tf;
   const int sh=1;

   double atr=0.0, rsi1=0.0, vwap=0.0;
   if(!ind.AtrAt(sh,atr) || !ind.RsiAt(sh,rsi1) || !LTRG_SessionVWAPAt(sym,tf,sh,vwap))
      return;

   out.atr=atr;
   out.vwap=vwap;
   out.sweepBarVolume=iVolume(sym,tf,sh);

   double minPrevLow=DBL_MAX;
   for(int i=2; i<=1+sweepLookback; i++)
      minPrevLow=MathMin(minPrevLow,iLow(sym,tf,i));

   double maxPrevHigh=0.0;
   for(int j=2; j<=1+sweepLookback; j++)
      maxPrevHigh=MathMax(maxPrevHigh,iHigh(sym,tf,j));

   const double low1=iLow(sym,tf,sh);
   const double high1=iHigh(sym,tf,sh);
   const double close1=iClose(sym,tf,sh);

   out.sweepLevelBuy=minPrevLow;
   out.sweepLevelSell=maxPrevHigh;

   const double sweepDepthBuy=(minPrevLow-low1);
   out.sweepBuy=(low1<minPrevLow && close1>minPrevLow &&
                 sweepDepthBuy>=minSweepDistAtr*atr);

   const double sweepDepthSell=(high1-maxPrevHigh);
   out.sweepSell=(high1>maxPrevHigh && close1<maxPrevHigh &&
                  sweepDepthSell>=minSweepDistAtr*atr);

   out.rejectionBuy=LTRG_RejectionBuy(sym,tf,sh,minWickBody,closePosThresh);
   out.rejectionSell=LTRG_RejectionSell(sym,tf,sh,minWickBody,closePosThresh);

   int cN=0,cO=0;
   if(LTRG_FindTwoPivotLows(sym,tf,pivotLookback,cN,cO))
     {
      double rN=0,rO=0;
      if(ind.RsiAt(cN,rN) && ind.RsiAt(cO,rO))
        {
         double pN=iLow(sym,tf,cN);
         double pO=iLow(sym,tf,cO);
         out.rsiDivBull=(pN<pO && rN>rO);
        }
     }

   if(LTRG_FindTwoPivotHighs(sym,tf,pivotLookback,cN,cO))
     {
      double rN=0,rO=0;
      if(ind.RsiAt(cN,rN) && ind.RsiAt(cO,rO))
        {
         double pN=iHigh(sym,tf,cN);
         double pO=iHigh(sym,tf,cO);
         out.rsiDivBear=(pN>pO && rN<rO);
        }
     }

   double volMa=0.0;
   if(LTRG_VolumeSMAAt(sym,tf,2,volLookback,volMa) && volMa>0.0)
      out.volumeSpike=((double)iVolume(sym,tf,sh)>(volMult*volMa));

   if(atr>0.0)
      out.vwapDeviationOk=(MathAbs(close1-vwap)/atr>=vwapDevAtr);

   int buyScore=0;
   if(out.rsiDivBull)
      buyScore++;
   if(out.volumeSpike)
      buyScore++;
   if(out.vwapDeviationOk)
      buyScore++;

   int sellScore=0;
   if(out.rsiDivBear)
      sellScore++;
   if(out.volumeSpike)
      sellScore++;
   if(out.vwapDeviationOk)
      sellScore++;

   const bool buyCore=out.sweepBuy && out.rejectionBuy;
   const bool sellCore=out.sweepSell && out.rejectionSell;

   bool buyOk=buyCore && (buyScore>=minSignalScore);
   bool sellOk=sellCore && (sellScore>=minSignalScore);

   if(buyOk && !sellOk)
     {
      out.direction=LTRG_SIG_BUY;
      out.optionalScore=buyScore;
      out.valid=true;
     }
   else if(sellOk && !buyOk)
     {
      out.direction=LTRG_SIG_SELL;
      out.optionalScore=sellScore;
      out.valid=true;
     }
   else
     {
      out.direction=LTRG_SIG_NONE;
      out.valid=false;
     }
  }

bool LTRG_ExhaustionOkForGridAdd(const string sym,const ENUM_TIMEFRAMES tf,
                                 const long initialSweepVol,const double volMaBar1,
                                 const double exhaustionThresh,
                                 const double volSpikeMult,
                                 const bool blockTrendSpike,
                                 const ENUM_POSITION_TYPE basketType)
  {
   const long v1=iVolume(sym,tf,1);
   if(initialSweepVol>0 && !(v1<initialSweepVol))
      return(false);
   if(!(v1<(volMaBar1*exhaustionThresh)))
      return(false);
   if(blockTrendSpike)
     {
      double vma=0.0;
      if(!LTRG_VolumeSMAAt(sym,tf,2,20,vma) || vma<=0.0)
         return(false);
      const bool spikeNow=((double)v1>=(volSpikeMult*vma));
      if(spikeNow)
        {
         if(basketType==POSITION_TYPE_BUY)
           {
            double c1=iClose(sym,tf,1);
            double o1=iOpen(sym,tf,1);
            if(c1<o1)
               return(false);
           }
         else if(basketType==POSITION_TYPE_SELL)
           {
            double c1=iClose(sym,tf,1);
            double o1=iOpen(sym,tf,1);
            if(c1>o1)
               return(false);
           }
        }
     }
   return(true);
  }

bool LTRG_FurtherFromVwap(const ENUM_POSITION_TYPE t,const double price,const double vwap,
                         const double lastEntry)
  {
   const double dNow=MathAbs(price-vwap);
   const double dLast=MathAbs(lastEntry-vwap);
   return(dNow>dLast+_Point*2);
  }

#endif // LTRG_SIGNAL_MQH
