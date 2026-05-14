//+------------------------------------------------------------------+
//| LTRG_Risk.mqh                                                    |
//+------------------------------------------------------------------+
#ifndef LTRG_RISK_MQH
#define LTRG_RISK_MQH

#include "LTRG_Types.mqh"

double LTRG_SpreadPoints(const string sym)
  {
   const double ask=SymbolInfoDouble(sym,SYMBOL_ASK);
   const double bid=SymbolInfoDouble(sym,SYMBOL_BID);
   const double point=SymbolInfoDouble(sym,SYMBOL_POINT);
   if(point<=0.0)
      return(0.0);
   return((ask-bid)/point);
  }

bool LTRG_SpreadOk(const string sym,const int maxSpreadPoints)
  {
   return(LTRG_SpreadPoints(sym)<=(double)maxSpreadPoints);
  }

double LTRG_NormalizeVolume(const string sym,double vol,const bool clampMin)
  {
   double step=SymbolInfoDouble(sym,SYMBOL_VOLUME_STEP);
   double vmin=SymbolInfoDouble(sym,SYMBOL_VOLUME_MIN);
   double vmax=SymbolInfoDouble(sym,SYMBOL_VOLUME_MAX);
   if(step<=0.0)
      step=0.01;
   vol=MathFloor(vol/step)*step;
   if(vol<vmin)
      return(clampMin ? vmin : 0.0);
   if(vol>vmax)
      vol=vmax;
   return(vol);
  }

bool LTRG_ComputeLossPerLot(const string sym,const ENUM_ORDER_TYPE type,
                            const double openPrice,const double slPrice,double &lossMoney)
  {
   double profit=0.0;
   if(!OrderCalcProfit(type,sym,1.0,openPrice,slPrice,profit))
      return(false);
   lossMoney=-profit;
   return(lossMoney>0.0);
  }

bool LTRG_ComputeLots(const string sym,
                      const ENUM_LTRG_LOT_MODE lotMode,
                      const double fixedLot,
                      const double riskPercent,
                      const bool clampMinLot,
                      const ENUM_ORDER_TYPE type,
                      const double openPrice,
                      const double slPrice,
                      double &lots,
                      string &note)
  {
   lots=0.0;
   note="";
   if(lotMode==LTRG_LOT_FIXED)
     {
      lots=LTRG_NormalizeVolume(sym,fixedLot,clampMinLot);
      if(lots<=0.0)
        {
         note="lot_fixed_invalid";
         return(false);
        }
      return(true);
     }

   const double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   const double riskAmt=balance*(riskPercent/100.0);
   double lossPerLot=0.0;
   if(!LTRG_ComputeLossPerLot(sym,type,openPrice,slPrice,lossPerLot) || lossPerLot<=0.0)
     {
      note="loss_per_lot_invalid";
      return(false);
     }
   double raw=riskAmt/lossPerLot;
   lots=LTRG_NormalizeVolume(sym,raw,clampMinLot);
   if(lots<=0.0)
     {
      note="lot_risk_below_min";
      return(false);
     }
   return(true);
  }

double LTRG_SlDistancePrice(const string sym,const ENUM_TIMEFRAMES tf,
                            const ENUM_LTRG_SL_MODE slMode,const int fixedPoints,
                            const double atrMult,const double atrValue)
  {
   const double point=SymbolInfoDouble(sym,SYMBOL_POINT);
   if(slMode==LTRG_SL_FIXED_POINTS)
      return((double)fixedPoints*point);
   return(atrMult*atrValue);
  }

bool LTRG_PriceStopsOk(const string sym,const ENUM_ORDER_TYPE type,
                       const double openPrice,double &sl,double &tp)
  {
   const int stops=(int)SymbolInfoInteger(sym,SYMBOL_TRADE_STOPS_LEVEL);
   const double point=SymbolInfoDouble(sym,SYMBOL_POINT);
   const double freeze=(double)SymbolInfoInteger(sym,SYMBOL_TRADE_FREEZE_LEVEL)*point;
   const double minDist=stops*point;

   if(type==ORDER_TYPE_BUY)
     {
      if(sl>0.0 && (openPrice-sl)<minDist)
         sl=openPrice-minDist-freeze;
      if(tp>0.0 && (tp-openPrice)<minDist)
         tp=openPrice+minDist+freeze;
     }
   else
     {
      if(sl>0.0 && (sl-openPrice)<minDist)
         sl=openPrice+minDist+freeze;
      if(tp>0.0 && (openPrice-tp)<minDist)
         tp=openPrice-minDist-freeze;
     }
   return(true);
  }

void LTRG_BasketTargets(const ENUM_POSITION_TYPE t,const double avg,const double vwap,
                        const double rr,const double slDistPrice,
                        double &tpPrice,double &slPrice)
  {
   tpPrice=0.0;
   slPrice=0.0;
   if(t==POSITION_TYPE_BUY)
     {
      slPrice=avg-slDistPrice;
      if(vwap>avg+_Point*2)
         tpPrice=vwap;
      else
         tpPrice=avg+rr*slDistPrice;
     }
   else
     {
      slPrice=avg+slDistPrice;
      if(vwap<avg-_Point*2)
         tpPrice=vwap;
      else
         tpPrice=avg-rr*slDistPrice;
     }
  }

void LTRG_EquityUpdate(double &sessionPeak,const double softPct,const double hardPct,
                       bool &softLock,bool &hardHit)
  {
   hardHit=false;
   const double eq=AccountInfoDouble(ACCOUNT_EQUITY);
   if(sessionPeak<=0.0)
      sessionPeak=eq;
   else
      sessionPeak=MathMax(sessionPeak,eq);

   if(sessionPeak<=0.0)
      return;

   const double ddPct=100.0*(sessionPeak-eq)/sessionPeak;
   if(ddPct>=hardPct)
     {
      hardHit=true;
      softLock=true;
      return;
     }
   if(ddPct>=softPct)
      softLock=true;
  }

#endif // LTRG_RISK_MQH
