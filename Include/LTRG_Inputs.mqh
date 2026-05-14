//+------------------------------------------------------------------+
//| LTRG_Inputs.mqh — inputs grouped for optimization notes          |
//+------------------------------------------------------------------+
#ifndef LTRG_INPUTS_MQH
#define LTRG_INPUTS_MQH

#include "LTRG_Types.mqh"

//----- General (mostly frozen workflow) -----
input group "General"
input ulong              InpMagic                 = 20260514;
input ENUM_LTRG_LOG_LEVEL InpLogLevel            = LTRG_LOG_INFO;
input bool               InpTradingEnabled       = true;
input int                InpMaxRetries           = 3;
input int                InpRetryDelayMs         = 150;

//----- Risk framework (structure frozen; thresholds tunable) -----
input group "Risk / execution"
input ENUM_LTRG_TRADE_PERMISSION InpTradePermission = LTRG_PERM_BOTH;
input int                InpMaxSpreadPoints      = 45;
input int                InpSlippagePoints       = 20;
input int                InpMaxSimultaneousTrades = 5;
input int                InpMaxGridLegs         = 5;
input int                InpCooldownBars        = 2;
input ENUM_LTRG_LOT_MODE InpLotMode              = LTRG_LOT_FIXED;
input double             InpFixedLot             = 0.01;
input double             InpRiskPercent          = 1.0;
input bool               InpClampMinLot          = true;
input ENUM_LTRG_SL_MODE  InpSLMode               = LTRG_SL_ATR;
input int                InpSLFixedPoints        = 200;
input double             InpSLAtrMult            = 1.2;
input double             InpTP_RR                = 1.5;
input double             InpMaxGridAtrDistance   = 5.0;
input double             InpGridStepAtrMult      = 0.35;
input double             InpBasketSLAtrMult      = 2.0;

//----- Equity (tunable %) -----
input group "Equity safety"
input double             InpEquitySoftDDPercent  = 3.0;
input double             InpEquityHardDDPercent  = 8.0;

//----- Indicators / signal (defaults relaxed for M1/M5 sample collection) -----
input group "Signal / indicators"
input int                InpATRPeriod            = 10;
input int                InpRSIPeriod            = 10;
input int                InpSweepLookback        = 7;
input double             InpMinSweepDistanceATR  = 0.08;
input int                InpPivotLookback        = 2;
input double             InpVolumeMultiplier     = 1.35;
input int                InpVolumeLookback       = 12;
input double             InpVWAPDeviationATR     = 0.35;
input int                InpMinSignalScore       = 0;
input double             InpMinWickBodyRatio     = 1.35;
input double             InpClosePositionThresh  = 0.52;
input double             InpExhaustionThreshold = 1.05;

#endif // LTRG_INPUTS_MQH
