//+------------------------------------------------------------------+
//| LTRG_Types.mqh                                                   |
//+------------------------------------------------------------------+
#ifndef LTRG_TYPES_MQH
#define LTRG_TYPES_MQH

enum ENUM_LTRG_LOG_LEVEL
  {
   LTRG_LOG_OFF = 0,
   LTRG_LOG_ERROR = 1,
   LTRG_LOG_INFO = 2,
   LTRG_LOG_DEBUG = 3
  };

enum ENUM_LTRG_TRADE_PERMISSION
  {
   LTRG_PERM_BOTH = 0,
   LTRG_PERM_BUY_ONLY = 1,
   LTRG_PERM_SELL_ONLY = 2
  };

enum ENUM_LTRG_LOT_MODE
  {
   LTRG_LOT_FIXED = 0,
   LTRG_LOT_RISK_PERCENT = 1
  };

enum ENUM_LTRG_SL_MODE
  {
   LTRG_SL_FIXED_POINTS = 0,
   LTRG_SL_ATR = 1
  };

enum ENUM_LTRG_EA_STATE
  {
   LTRG_STATE_IDLE = 0,
   LTRG_STATE_SIGNAL_DETECTED = 1,
   LTRG_STATE_ENTRY_ACTIVE = 2,
   LTRG_STATE_GRID_EXPANDING = 3,
   LTRG_STATE_MANAGING_EXIT = 4,
   LTRG_STATE_FLAT = 5,
   LTRG_STATE_LOCKOUT = 6
  };

enum ENUM_LTRG_SIGNAL_DIR
  {
   LTRG_SIG_NONE = 0,
   LTRG_SIG_BUY = 1,
   LTRG_SIG_SELL = 2
  };

struct SignalSnapshot
  {
   ENUM_LTRG_SIGNAL_DIR direction;
   bool                 sweepBuy;
   bool                 sweepSell;
   bool                 rejectionBuy;
   bool                 rejectionSell;
   bool                 rsiDivBull;
   bool                 rsiDivBear;
   bool                 volumeSpike;
   bool                 vwapDeviationOk;
   int                  optionalScore;
   bool                 valid;          // mandatory + score
   double               sweepLevelBuy;  // reference low taken (buy sweep)
   double               sweepLevelSell; // reference high taken (sell sweep)
   double               vwap;
   double               atr;
   long                 sweepBarVolume; // tick volume on signal bar (shift 1)
  };

struct BasketRuntime
  {
   int               legs;
   ENUM_POSITION_TYPE type;      // POSITION_TYPE_BUY / SELL
   double            volumeLots;
   double            avgPrice;
   double            firstEntryPrice;
   double            lastEntryPrice;
   long              initialSweepVolume;
   double            signalSweepLevel; // invalidation reference
  };

#endif // LTRG_TYPES_MQH
