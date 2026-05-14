//+------------------------------------------------------------------+
//| LTRG_Execution.mqh                                               |
//+------------------------------------------------------------------+
#ifndef LTRG_EXECUTION_MQH
#define LTRG_EXECUTION_MQH

#include <Trade\Trade.mqh>
#include "LTRG_Log.mqh"

ENUM_ORDER_TYPE_FILLING LTRG_SelectFilling(const string sym)
  {
   const uint mask=(uint)SymbolInfoInteger(sym,SYMBOL_FILLING_MODE);
   if((mask&SYMBOL_FILLING_FOK)==SYMBOL_FILLING_FOK)
      return(ORDER_FILLING_FOK);
   if((mask&SYMBOL_FILLING_IOC)==SYMBOL_FILLING_IOC)
      return(ORDER_FILLING_IOC);
   return(ORDER_FILLING_RETURN);
  }

void LTRG_TradeConfigure(CTrade &trade,const ulong magic,const int deviationPts,const string sym)
  {
   trade.SetExpertMagicNumber((long)magic);
   trade.SetDeviationInPoints(deviationPts);
   trade.SetTypeFilling(LTRG_SelectFilling(sym));
   trade.SetAsyncMode(false);
  }

bool LTRG_ShouldRetrySend(const uint r)
  {
   return(r==TRADE_RETCODE_REQUOTE ||
          r==TRADE_RETCODE_PRICE_CHANGED ||
          r==TRADE_RETCODE_PRICE_OFF ||
          r==TRADE_RETCODE_CONNECTION ||
          r==TRADE_RETCODE_TIMEOUT ||
          r==TRADE_RETCODE_TOO_MANY_REQUESTS);
  }

bool LTRG_OpenMarket(CTrade &trade,const string sym,const ENUM_ORDER_TYPE type,
                     const double vol,const double sl,const double tp,const string comment,
                     const int maxRetries,const int retryDelayMs,
                     const ENUM_LTRG_LOG_LEVEL logLevel,uint &retOut)
  {
   retOut=0;
   for(int k=0; k<=maxRetries; k++)
     {
      const bool ok=(type==ORDER_TYPE_BUY)?
                      trade.Buy(vol,sym,0.0,sl,tp,comment):
                      trade.Sell(vol,sym,0.0,sl,tp,comment);
      retOut=(uint)trade.ResultRetcode();
      if(ok)
         return(true);

      if(retOut==TRADE_RETCODE_MARKET_CLOSED ||
         retOut==TRADE_RETCODE_NO_MONEY ||
         retOut==TRADE_RETCODE_INVALID_VOLUME ||
         retOut==TRADE_RETCODE_INVALID_STOPS)
        {
         LTRG_LOG_E(logLevel,StringFormat("LTRG send fail no-retry sym=%s ret=%u",sym,retOut));
         return(false);
        }

      if(!LTRG_ShouldRetrySend(retOut) || k==maxRetries)
        {
         LTRG_LOG_E(logLevel,StringFormat("LTRG send fail sym=%s ret=%u",sym,retOut));
         return(false);
        }
      if(retryDelayMs>0)
         Sleep(retryDelayMs);
     }
   return(false);
  }

bool LTRG_ClosePositionTicket(CTrade &trade,const ulong ticket,const int maxRetries,
                              const int retryDelayMs,uint &retOut)
  {
   retOut=0;
   for(int k=0; k<=maxRetries; k++)
     {
      if(trade.PositionClose(ticket))
         return(true);
      retOut=(uint)trade.ResultRetcode();
      if(!LTRG_ShouldRetrySend(retOut) || k==maxRetries)
         return(false);
      if(retryDelayMs>0)
         Sleep(retryDelayMs);
     }
   return(false);
  }

bool LTRG_CloseAllBasket(const string sym,const ulong magic,CTrade &trade,
                         const int maxRetries,const int retryDelayMs,
                         const ENUM_LTRG_LOG_LEVEL logLevel)
  {
   bool allOk=true;
   for(int i=PositionsTotal()-1; i>=0; i--)
     {
      const ulong ticket=PositionGetTicket(i);
      if(ticket==0 || !PositionSelectByTicket(ticket))
         continue;
      if(PositionGetString(POSITION_SYMBOL)!=sym)
         continue;
      if((ulong)PositionGetInteger(POSITION_MAGIC)!=magic)
         continue;
      uint ret=0;
      if(!LTRG_ClosePositionTicket(trade,ticket,maxRetries,retryDelayMs,ret))
        {
         allOk=false;
         LTRG_LOG_E(logLevel,StringFormat("LTRG close fail ticket=%I64u ret=%u",ticket,ret));
        }
     }
   return(allOk);
  }

bool LTRG_ModifyPositionStops(CTrade &trade,const ulong ticket,
                              const double sl,const double tp,
                              const int maxRetries,const int retryDelayMs,uint &retOut)
  {
   retOut=0;
   for(int k=0; k<=maxRetries; k++)
     {
      if(trade.PositionModify(ticket,sl,tp))
         return(true);
      retOut=(uint)trade.ResultRetcode();
      if(!LTRG_ShouldRetrySend(retOut) || k==maxRetries)
         return(false);
      if(retryDelayMs>0)
         Sleep(retryDelayMs);
     }
   return(false);
  }

#endif // LTRG_EXECUTION_MQH
