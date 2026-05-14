//+------------------------------------------------------------------+
//| LTRG_Log.mqh                                                     |
//+------------------------------------------------------------------+
#ifndef LTRG_LOG_MQH
#define LTRG_LOG_MQH

#include "LTRG_Types.mqh"

void LTRG_Log(const int level,const ENUM_LTRG_LOG_LEVEL maxLevel,const string msg)
  {
   if(maxLevel==LTRG_LOG_OFF || level>(int)maxLevel)
      return;
   Print(msg);
  }

#define LTRG_LOG_E(ml, s) LTRG_Log(1, ml, s)
#define LTRG_LOG_I(ml, s) LTRG_Log(2, ml, s)
#define LTRG_LOG_D(ml, s) LTRG_Log(3, ml, s)

#endif // LTRG_LOG_MQH
