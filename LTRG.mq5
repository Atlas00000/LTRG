//+------------------------------------------------------------------+
//| LTRG.mq5 — Liquidity Trap Reversal Grid (Phase 1 execution)      |
//+------------------------------------------------------------------+
#property copyright "LTRG"
#property version   "1.00"

#include <Trade\Trade.mqh>

#include "Include\LTRG_Inputs.mqh"
#include "Include\LTRG_Log.mqh"
#include "Include\LTRG_Indicators.mqh"
#include "Include\LTRG_Signal.mqh"
#include "Include\LTRG_Risk.mqh"
#include "Include\LTRG_Execution.mqh"
#include "Include\LTRG_Basket.mqh"

LtrgIndicators        g_ind;
CTrade                g_trade;
datetime              g_lastBarOpen=0;
ENUM_LTRG_EA_STATE    g_state=LTRG_STATE_IDLE;
int                   g_buyCooldownBarsLeft=0;
int                   g_sellCooldownBarsLeft=0;
double                g_sessionEquityPeak=0.0;
bool                  g_softLock=false;
bool                  g_hardLock=false;
bool                  g_lockout=false;
bool                  g_blockAdds=false;
BasketRuntime         g_bt;

bool LTRG_InitChecks(const ENUM_LTRG_LOG_LEVEL log)
  {
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
     {
      LTRG_LOG_E(log,"LTRG: terminal trading disabled");
      return(false);
     }
   if(!MQLInfoInteger(MQL_TRADE_ALLOWED))
     {
      LTRG_LOG_E(log,"LTRG: EA trading disabled");
      return(false);
     }
   const long mode=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE);
   if(mode==SYMBOL_TRADE_MODE_DISABLED)
     {
      LTRG_LOG_E(log,"LTRG: symbol trade disabled");
      return(false);
     }
   return(true);
  }

void LTRG_ResetBasket()
  {
   ZeroMemory(g_bt);
  }

void LTRG_RefreshBasketState()
  {
   if(LTRG_CountOurPositions(_Symbol,InpMagic)<=0)
     {
      LTRG_ResetBasket();
      if(!g_lockout)
         g_state=LTRG_STATE_IDLE;
      g_blockAdds=false;
      return;
     }
   if(!LTRG_RebuildBasketFromPositions(_Symbol,InpMagic,g_bt))
     {
      LTRG_LOG_E(InpLogLevel,"LTRG: basket rebuild failed");
      return;
     }
   if(g_bt.legs<=1)
      g_state=LTRG_STATE_ENTRY_ACTIVE;
   else
      g_state=LTRG_STATE_GRID_EXPANDING;
  }

void LTRG_OnNewBarDecrementCooldowns()
  {
   if(g_buyCooldownBarsLeft>0)
      g_buyCooldownBarsLeft--;
   if(g_sellCooldownBarsLeft>0)
      g_sellCooldownBarsLeft--;
  }

void LTRG_HandleEquity(const ENUM_LTRG_LOG_LEVEL log)
  {
   bool hardHit=false;
   LTRG_EquityUpdate(g_sessionEquityPeak,InpEquitySoftDDPercent,InpEquityHardDDPercent,
                     g_softLock,hardHit);

   if(hardHit && !g_lockout)
     {
      g_hardLock=true;
      g_softLock=true;
      g_lockout=true;
      LTRG_CloseAllBasket(_Symbol,InpMagic,g_trade,InpMaxRetries,InpRetryDelayMs,log);
      LTRG_ResetBasket();
      LTRG_LOG_E(log,"LTRG: equity HARD lock - flat all");
      return;
     }

   if(LTRG_CountOurPositions(_Symbol,InpMagic)<=0 && !g_lockout && g_sessionEquityPeak>0.0)
     {
      const double eq=AccountInfoDouble(ACCOUNT_EQUITY);
      const double ddPct=100.0*(g_sessionEquityPeak-eq)/g_sessionEquityPeak;
      if(ddPct<InpEquitySoftDDPercent*0.75)
         g_softLock=false;
     }
  }

bool LTRG_PermissionOk(const ENUM_LTRG_SIGNAL_DIR dir)
  {
   if(dir==LTRG_SIG_BUY)
      return(InpTradePermission==LTRG_PERM_BOTH || InpTradePermission==LTRG_PERM_BUY_ONLY);
   if(dir==LTRG_SIG_SELL)
      return(InpTradePermission==LTRG_PERM_BOTH || InpTradePermission==LTRG_PERM_SELL_ONLY);
   return(false);
  }

bool LTRG_TryEnterFromSignal(const SignalSnapshot &sig,const ENUM_LTRG_LOG_LEVEL log)
  {
   if(!InpTradingEnabled || g_lockout || g_softLock)
      return(false);
   if(!LTRG_SpreadOk(_Symbol,InpMaxSpreadPoints))
      return(false);
   if(!LTRG_PermissionOk(sig.direction))
      return(false);
   if(sig.direction==LTRG_SIG_BUY && g_buyCooldownBarsLeft>0)
      return(false);
   if(sig.direction==LTRG_SIG_SELL && g_sellCooldownBarsLeft>0)
      return(false);
   if(LTRG_CountOurPositions(_Symbol,InpMagic)>0)
      return(false);

   const ENUM_ORDER_TYPE ot=(sig.direction==LTRG_SIG_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   const double entry=(ot==ORDER_TYPE_BUY)?SymbolInfoDouble(_Symbol,SYMBOL_ASK)
                     :SymbolInfoDouble(_Symbol,SYMBOL_BID);

   double atr=0.0;
   if(!g_ind.AtrAt(1,atr))
      return(false);

   const double slDist=LTRG_SlDistancePrice(_Symbol,_Period,InpSLMode,InpSLFixedPoints,InpSLAtrMult,atr);
   double slPrice=0.0,tpPrice=0.0;
   if(ot==ORDER_TYPE_BUY)
      LTRG_BasketTargets(POSITION_TYPE_BUY,entry,sig.vwap,InpTP_RR,slDist,tpPrice,slPrice);
   else
      LTRG_BasketTargets(POSITION_TYPE_SELL,entry,sig.vwap,InpTP_RR,slDist,tpPrice,slPrice);

   LTRG_PriceStopsOk(_Symbol,ot,entry,slPrice,tpPrice);

   double lots=0.0;
   string note="";
   if(!LTRG_ComputeLots(_Symbol,InpLotMode,InpFixedLot,InpRiskPercent,InpClampMinLot,
                        ot,entry,slPrice,lots,note))
     {
      LTRG_LOG_E(log,StringFormat("LTRG: lot blocked (%s)",note));
      return(false);
     }

   const string cmt=LTRG_PosCommentEncode(1,sig.sweepBarVolume);
   uint ret=0;
   if(!LTRG_OpenMarket(g_trade,_Symbol,ot,lots,slPrice,tpPrice,cmt,
                       InpMaxRetries,InpRetryDelayMs,log,ret))
      return(false);

   if(ot==ORDER_TYPE_BUY)
      g_buyCooldownBarsLeft=InpCooldownBars;
   else
      g_sellCooldownBarsLeft=InpCooldownBars;

   g_state=LTRG_STATE_ENTRY_ACTIVE;
   LTRG_RefreshBasketState();
   g_bt.signalSweepLevel=(sig.direction==LTRG_SIG_BUY)?sig.sweepLevelBuy:sig.sweepLevelSell;

   LTRG_LOG_I(log,StringFormat("LTRG: ENTRY sym=%s ot=%d lot=%.4f sl=%.5f tp=%.5f ret=%u",
                               _Symbol,(int)ot,lots,slPrice,tpPrice,ret));
   return(true);
  }

bool LTRG_TryGridAdd(const ENUM_LTRG_LOG_LEVEL log)
  {
   if(!InpTradingEnabled || g_lockout || g_softLock || g_blockAdds)
      return(false);
   if(!LTRG_SpreadOk(_Symbol,InpMaxSpreadPoints))
      return(false);
   if(g_bt.legs<=0 || g_bt.legs>=InpMaxGridLegs)
      return(false);
   if(g_bt.legs>=InpMaxSimultaneousTrades)
      return(false);

   double atr=0.0;
   if(!g_ind.AtrAt(1,atr) || atr<=0.0)
      return(false);

   const double close1=iClose(_Symbol,_Period,1);
   const double step=InpGridStepAtrMult*atr;

   if(g_bt.type==POSITION_TYPE_BUY)
     {
      if(!(close1<=g_bt.lastEntryPrice-step))
         return(false);
     }
   else
     {
      if(!(close1>=g_bt.lastEntryPrice+step))
         return(false);
     }

   double vwapVal=0.0;
   if(!LTRG_SessionVWAPAt(_Symbol,_Period,1,vwapVal))
      return(false);
   if(!LTRG_FurtherFromVwap(g_bt.type,close1,vwapVal,g_bt.lastEntryPrice))
      return(false);

   double vma=0.0;
   if(!g_ind.VolumeMaAt(1,vma))
      return(false);
   if(!LTRG_ExhaustionOkForGridAdd(_Symbol,_Period,g_bt.initialSweepVolume,vma,
                                   InpExhaustionThreshold,InpVolumeMultiplier,true,g_bt.type))
      return(false);

   const double adv=MathAbs(close1-g_bt.firstEntryPrice);
   if(adv>InpMaxGridAtrDistance*atr)
      return(false);

   const ENUM_ORDER_TYPE ot=(g_bt.type==POSITION_TYPE_BUY)?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   const double entry=(ot==ORDER_TYPE_BUY)?SymbolInfoDouble(_Symbol,SYMBOL_ASK)
                     :SymbolInfoDouble(_Symbol,SYMBOL_BID);

   const double slDist=LTRG_SlDistancePrice(_Symbol,_Period,InpSLMode,InpSLFixedPoints,InpSLAtrMult,atr);
   double slPrice=0.0,tpPrice=0.0;
   LTRG_BasketTargets(g_bt.type,entry,vwapVal,InpTP_RR,slDist,tpPrice,slPrice);
   LTRG_PriceStopsOk(_Symbol,ot,entry,slPrice,tpPrice);

   double lots=0.0;
   string note="";
   if(!LTRG_ComputeLots(_Symbol,InpLotMode,InpFixedLot,InpRiskPercent,InpClampMinLot,
                        ot,entry,slPrice,lots,note))
      return(false);

   const int nextLeg=g_bt.legs+1;
   const long iv=(g_bt.initialSweepVolume>0?g_bt.initialSweepVolume:(long)iVolume(_Symbol,_Period,1));
   const string cmt=LTRG_PosCommentEncode(nextLeg,iv);
   uint ret=0;
   if(!LTRG_OpenMarket(g_trade,_Symbol,ot,lots,slPrice,tpPrice,cmt,
                       InpMaxRetries,InpRetryDelayMs,log,ret))
      return(false);

   if(ot==ORDER_TYPE_BUY)
      g_buyCooldownBarsLeft=InpCooldownBars;
   else
      g_sellCooldownBarsLeft=InpCooldownBars;

   LTRG_LOG_I(log,StringFormat("LTRG: GRID add leg=%d lot=%.4f ret=%u",nextLeg,lots,ret));
   LTRG_RefreshBasketState();
   return(true);
  }

void LTRG_CheckBasketExit(const ENUM_LTRG_LOG_LEVEL log)
  {
   if(g_bt.legs<=0)
      return;

   double atr=0.0;
   if(!g_ind.AtrAt(1,atr) || atr<=0.0)
      return;
   const double slDist=InpBasketSLAtrMult*atr;
   double vwapVal=0.0;
   if(!LTRG_SessionVWAPAt(_Symbol,_Period,1,vwapVal))
      return;

   double tpPrice=0.0,slPrice=0.0;
   LTRG_BasketTargets(g_bt.type,g_bt.avgPrice,vwapVal,InpTP_RR,slDist,tpPrice,slPrice);

   const double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   const double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);

   bool hit=false;
   if(g_bt.type==POSITION_TYPE_BUY)
     {
      if(bid<=slPrice)
         hit=true;
      if(bid>=tpPrice)
         hit=true;
      if(g_bt.signalSweepLevel>0.0 && bid<g_bt.signalSweepLevel)
         hit=true;
     }
   else
     {
      if(ask>=slPrice)
         hit=true;
      if(ask<=tpPrice)
         hit=true;
      if(g_bt.signalSweepLevel>0.0 && ask>g_bt.signalSweepLevel)
         hit=true;
     }

   if(!hit)
      return;

   LTRG_CloseAllBasket(_Symbol,InpMagic,g_trade,InpMaxRetries,InpRetryDelayMs,log);
   LTRG_LOG_I(log,"LTRG: basket exit (TP/SL/inval)");
   LTRG_ResetBasket();
   g_state=LTRG_STATE_FLAT;
  }

void LTRG_SyncBasketStopsOnBar(void)
  {
   if(g_bt.legs<=0)
      return;
   double atr=0.0;
   if(!g_ind.AtrAt(1,atr) || atr<=0.0)
      return;
   double vwapVal=0.0;
   if(!LTRG_SessionVWAPAt(_Symbol,_Period,1,vwapVal))
      return;
   const double slDist=InpBasketSLAtrMult*atr;
   double tpPrice=0.0,slPrice=0.0;
   LTRG_BasketTargets(g_bt.type,g_bt.avgPrice,vwapVal,InpTP_RR,slDist,tpPrice,slPrice);

   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      const ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL)!=_Symbol)
         continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=InpMagic)
         continue;

      const double open=PositionGetDouble(POSITION_PRICE_OPEN);
      const ENUM_ORDER_TYPE ot=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY)?
                               ORDER_TYPE_BUY:ORDER_TYPE_SELL;
      double sl=slPrice,tp=tpPrice;
      LTRG_PriceStopsOk(_Symbol,ot,open,sl,tp);
      uint ret=0;
      LTRG_ModifyPositionStops(g_trade,ticket,sl,tp,InpMaxRetries,InpRetryDelayMs,ret);
     }
  }

void LTRG_OnNewBar(const ENUM_LTRG_LOG_LEVEL log)
  {
   LTRG_OnNewBarDecrementCooldowns();
   LTRG_RefreshBasketState();

   SignalSnapshot sig;
   LTRG_EvaluateSignal(g_ind,InpSweepLookback,InpMinSweepDistanceATR,InpPivotLookback,
                       InpVolumeMultiplier,InpVolumeLookback,InpVWAPDeviationATR,
                       InpMinSignalScore,InpMinWickBodyRatio,InpClosePositionThresh,sig);

   if(g_bt.legs>0)
     {
      const bool opp=(sig.valid &&
                        ((g_bt.type==POSITION_TYPE_BUY && sig.direction==LTRG_SIG_SELL) ||
                         (g_bt.type==POSITION_TYPE_SELL && sig.direction==LTRG_SIG_BUY)));
      g_blockAdds=opp;
     }
   else
      g_blockAdds=false;

   if(InpLogLevel>=LTRG_LOG_DEBUG)
      LTRG_LOG_D(log,StringFormat("LTRG NB state=%d legs=%d sig=%d score=%d",
                                  (int)g_state,g_bt.legs,(int)sig.direction,sig.optionalScore));

   if(sig.valid && InpLogLevel>=LTRG_LOG_INFO)
      LTRG_LOG_I(log,StringFormat("LTRG SIG dir=%d score=%d swB=%d swS=%d rjB=%d rjS=%d",
                                  (int)sig.direction,sig.optionalScore,
                                  (int)sig.sweepBuy,(int)sig.sweepSell,
                                  (int)sig.rejectionBuy,(int)sig.rejectionSell));

   if(g_bt.legs<=0 && !g_lockout && !g_softLock)
     {
      if(sig.valid)
        {
         g_state=LTRG_STATE_SIGNAL_DETECTED;
         LTRG_TryEnterFromSignal(sig,log);
        }
     }
   else if(g_bt.legs>0 && !g_softLock && !g_lockout)
     {
      if(g_bt.legs<InpMaxGridLegs && g_bt.legs<InpMaxSimultaneousTrades)
         LTRG_TryGridAdd(log);
      LTRG_SyncBasketStopsOnBar();
     }
   else if(g_bt.legs>0)
     {
      LTRG_SyncBasketStopsOnBar();
     }
  }

int OnInit()
  {
   g_lastBarOpen=0;
   g_state=LTRG_STATE_IDLE;
   g_buyCooldownBarsLeft=0;
   g_sellCooldownBarsLeft=0;
   g_sessionEquityPeak=0.0;
   g_softLock=false;
   g_hardLock=false;
   g_lockout=false;
   g_blockAdds=false;
   LTRG_ResetBasket();

   if(!LTRG_InitChecks(InpLogLevel))
      return(INIT_FAILED);

   if(InpMaxGridLegs<1 || InpMaxSimultaneousTrades<1)
     {
      LTRG_LOG_E(InpLogLevel,"LTRG: max legs / max trades invalid");
      return(INIT_FAILED);
     }

   if(!g_ind.Init(_Symbol,_Period,InpATRPeriod,InpRSIPeriod,InpVolumeLookback))
     {
      LTRG_LOG_E(InpLogLevel,"LTRG: indicator init failed");
      return(INIT_FAILED);
     }

   LTRG_TradeConfigure(g_trade,InpMagic,InpSlippagePoints,_Symbol);

   g_sessionEquityPeak=AccountInfoDouble(ACCOUNT_EQUITY);
   LTRG_RefreshBasketState();
   if(g_bt.legs>0)
      LTRG_LOG_I(InpLogLevel,StringFormat("LTRG: recovered basket legs=%d avg=%.5f",g_bt.legs,g_bt.avgPrice));

   LTRG_LOG_I(InpLogLevel,"LTRG: init ok");
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   g_ind.Deinit();
  }

void OnTick()
  {
   LTRG_HandleEquity(InpLogLevel);
   LTRG_RefreshBasketState();

   if(g_bt.legs>0)
      LTRG_CheckBasketExit(InpLogLevel);

   const datetime t0=iTime(_Symbol,_Period,0);
   if(t0==0)
      return;
   if(t0==g_lastBarOpen)
      return;
   g_lastBarOpen=t0;

   LTRG_OnNewBar(InpLogLevel);
  }
