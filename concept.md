We are building an MT5 Expert Advisor (EA) centred around the following trading concept and system architecture:
[Liquidity Trap Reversal Grid (Advanced Mean Reversion Grid)
Core Edge
Most failed breakouts create:
trapped traders,
forced liquidation,
sharp reversions.
This system grids INTO:
failed expansion reversals.

Indicator Blend
Liquidity Sweeps
RSI Divergence
Volume Spike
VWAP Deviation
Rejection Candles

Core Logic
Detect failed breakout.
Build staggered entries INTO reversion.
Scale out near:
VWAP,
POC,
opposite liquidity.
Grid density adapts to:
ATR,
displacement size,
volume exhaustion.

]
Current Development Scope (Phase 1):
The focus right now is strictly on building the automated execution engine based on the selected indicators and signal logic. We are intentionally keeping the system lightweight and modular at this stage.
Important:
Do NOT introduce advanced filtering, AI layers, session filters, portfolio management, adaptive optimisation, or overengineered logic yet.
Do NOT add unnecessary complexity outside the core execution workflow.
The goal is simply to automate trade execution reliably using the selected indicators and trading conditions.
Core Objective:
Build a configurable execution engine capable of:
Reading indicator values and market conditions in real time
Evaluating entry conditions
Executing buy/sell trades automatically
Managing basic trade risk
Providing clean parameter configuration for optimization and future scaling
Execution Engine Requirements:
Configurable indicator inputs
Configurable entry conditions
Buy/sell execution logic
Support for market orders initially
Clean order validation before execution
Low-latency and lightweight processing
Modular architecture for future expansion
Basic Risk Management & Position Sizing:
Include foundational risk and trade management features only, such as the following:
Fixed lot size input
Optional risk-based position sizing (% (risk per trade)
Stop Loss (fixed points/pips or ATR-based if applicable)
Take Profit configuration
Risk-to-reward ratio support
Maximum spread filter
Slippage control
Maximum simultaneous open trades
Basic cooldown between trades
Magic number management
Equity/balance safety checks
Configurable trading permissions (buy only / sell only / both)
One Symbol vs Multi-Symbol
Use:
Single symbol
Single timeframe
Based strictly on the current chart
This is the correct decision for Phase 1.
Benefits:
Simpler execution flow
Easier debugging
Lower CPU usage
Cleaner state management
More reliable order tracking
Avoids synchronization complexity
Architecture assumption:
One EA instance per chart
One symbol context
One timeframe context
Avoid for now:
multi-symbol scanning
centralized portfolio engine
cross-chart communication
symbol routing
correlation logic
Future extensibility:
Your modular structure should still isolate the following:
signal engine
execution engine
risk engine
This makes future multi-symbol expansion possible without rewriting the core.
The EA should:
Be modular and extensible
Use clean separation of concerns
Support future integration of:
filters
session logic
AI optimization
volatility layers
portfolio controls
advanced trade management
multi-strategy routing
Architecture Goals:
Clean and maintainable codebase
Production-style folder structure
Clear module responsibilities
Configurable engine design
Scalable architecture without premature complexity
High execution reliability
Easy debugging and testing
Suggested Focus Areas:
Signal evaluation pipeline
Indicator management system
Trade execution module
Risk management module
Position sizing engine
Configuration/input management
Logging and debugging utilities
State and trade tracking
What I need from you:
Design the execution engine architecture
Define module responsibilities and execution workflow
Recommend an MT5 production-grade folder structure
Suggest industry best practices for EA development
Keep implementation practical, scalable, and efficient
Avoid unnecessary abstraction or feature creep
Prioritize configurability, maintainability, and execution reliability
The current objective is NOT strategy perfection or advanced intelligence.
The objective is building a strong, configurable execution foundation first.

Gap Answered
* **Formal signal spec**

  * **Liquidity Sweep**

    * Primary timeframe: chart timeframe only (Phase 1 simplicity).
    * Buy sweep:

      * Current candle low breaks previous `SweepLookback` lows.
      * Candle closes back above swept level.
    * Sell sweep:

      * Current candle high breaks previous `SweepLookback` highs.
      * Candle closes back below swept level.
    * Parameters:

      * `SweepLookback = 5–20 bars`
      * `MinSweepDistanceATR = 0.1–0.3 ATR`
      * `RequireCloseBackInside = true`
  * **RSI Divergence**

    * RSI source: close price.
    * Default:

      * `RSI Period = 14`
    * Bullish:

      * Price makes lower low.
      * RSI makes higher low.
    * Bearish:

      * Price makes higher high.
      * RSI makes lower high.
    * Use swing-based detection:

      * `PivotLookback = 2–5 bars`
  * **Volume Spike**

    * Tick volume only (native MT5).
    * Current bar volume >

      * `VolumeMultiplier × average(last N bars)`
    * Defaults:

      * `VolumeMultiplier = 1.5–2.5`
      * `VolumeLookback = 20`
    * Optional:

      * Require spike on sweep candle only.
  * **VWAP Deviation**

    * Use session VWAP.
    * Deviation measured as:

      * `abs(price - VWAP) / ATR`
    * Trigger:

      * Minimum distance from VWAP before reversal allowed.
    * Defaults:

      * `VWAPDeviationATR = 0.5–1.5`
  * **Rejection Candle**

    * Buy:

      * Long lower wick.
      * Close in upper portion of candle.
    * Sell:

      * Long upper wick.
      * Close in lower portion.
    * Parameters:

      * `MinWickBodyRatio = 2.0`
      * `ClosePositionThreshold = 0.65`
  * **Signal Alignment**

    * Minimum required:

      * Liquidity sweep + rejection candle.
    * Optional confirmations:

      * RSI divergence.
      * Volume spike.
      * VWAP deviation.
    * Do NOT require all filters simultaneously in v1.
    * Allow configurable scoring:

      * `MinSignalScore = 2–4`

* **Entry / exit finite-state rules**

  * Suggested states:

    * `IDLE`
    * `SIGNAL_DETECTED`
    * `ENTRY_ACTIVE`
    * `GRID_EXPANDING`
    * `MANAGING_EXIT`
    * `FLAT`
    * `LOCKOUT`
  * Failed breakout becomes valid when:

    * Sweep occurs.
    * Candle closes back inside prior range.
    * Rejection candle confirmed at close.
  * Entry timing:

    * Enter only after candle close.
    * No intrabar triggering in v1.
  * Stop adding grid legs when:

    * Max legs reached.
    * Equity safety triggered.
    * Spread exceeds threshold.
    * Distance exceeds `MaxGridATRDistance`.
    * Opposite signal appears.
  * Flatten immediately when:

    * Basket SL hit.
    * Equity protection hit.
    * Hard invalidation level broken.
  * Hold until TP when:

    * Reversion structure still intact.
    * No hard invalidation.

* **Grid policy**

  * Step size:

    * Prefer ATR-based spacing.
    * More adaptive than fixed points.
    * Example:

      * `GridStep = 0.3–0.8 ATR`
  * Max legs:

    * Conservative v1:

      * `2–5 legs`
  * Direction:

    * Pure countertrend fade only in v1.
    * Avoid trend-following hybrid complexity.
  * Grid expansion:

    * Add only if:

      * Price extends further away from VWAP.
      * Volume exhaustion still valid.
  * Interaction with max simultaneous trades:

    * Grid legs count toward total open trade cap.
    * Example:

      * `MaxSimultaneousTrades = MaxGridLegs`

* **VWAP / POC**

  * VWAP:

    * Use session VWAP only.
    * Reset daily/session start.
    * Lightweight and reliable.
  * POC:

    * Defer true volume-profile POC to later phase.
    * MT5 lacks native robust profile handle.
    * For v1:

      * Use VWAP as primary mean target.
      * Optional pseudo-POC approximation later.

* **Order model details**

  * Market-only execution for v1.
  * No partial closes initially.
  * Simpler trade accounting and testing.
  * TP model:

    * Single basket TP preferred.
  * R:R interaction:

    * TP derived from:

      * Fixed RR OR VWAP target.
    * Suggested:

      * Dynamic target priority:

        * VWAP first.
        * Else RR fallback.
  * Staged exits:

    * Defer to Phase 2.

* **Position sizing**

  * Fixed lot mode:

    * Direct user-defined lot.
  * Risk mode:

    * Formula:

      * Risk Amount =

        * `AccountBalance × RiskPercent`
      * Lot Size =

        * `RiskAmount / (SLPoints × TickValuePerPoint)`
  * Include:

    * Tick value normalization.
    * Contract size awareness.
    * Symbol digits handling.
  * If lot < broker min:

    * Either:

      * Reject trade.
      * Or clamp to minimum.
    * Make configurable.
  * If lot > broker max:

    * Clamp to max allowed.
  * Always normalize:

    * `SYMBOL_VOLUME_STEP`

* **Slippage / deviation**

  * Use:

    * `ORDER_FILLING_FOK` or `IOC`
    * Based on symbol-supported filling mode.
  * Slippage input:

    * Map to:

      * `request.deviation`
  * Store per-symbol capability:

    * Query broker-supported filling mode dynamically.
  * Avoid hardcoded filling types.

* **Cooldown definition**

  * Best v1:

    * Per direction.
  * Example:

    * Buy cooldown independent from sell cooldown.
  * Use bar-based cooldown:

    * More deterministic in tester/live parity.
  * Example:

    * `CooldownBars = 3–10`
  * Avoid clock-time cooldowns initially.

* **Equity safety**

  * Trigger:

    * Drawdown from session equity peak.
  * Example:

    * `MaxSessionDD = 3–8%`
  * Action hierarchy:

    * Level 1:

      * Stop new entries.
    * Level 2:

      * Force close all positions.
  * Separate:

    * Soft lock.
    * Hard emergency stop.

* **Backtest vs live parity**

  * Use identical signal path in both.
  * Avoid:

    * Timer-driven signal generation.
    * Tick-fragment logic.
  * Prefer:

    * Closed-bar logic only.
  * Use:

    * `OnTick()` + new-bar detection.
  * Keep all indicators deterministic.

* **State persistence**

  * Survive restart via:

    * Magic number.
    * Position scan on init.
  * Reconstruct:

    * Basket direction.
    * Average entry.
    * Grid count.
  * Avoid file/database persistence in v1.
  * Stateless rebuild is cleaner initially.

* **Error handling matrix**

  * Requote:

    * Retry limited times.
  * Invalid stops:

    * Recalculate respecting:

      * `SYMBOL_TRADE_STOPS_LEVEL`
  * Market closed:

    * Skip and log.
  * No money:

    * Reject further entries.
  * Trade context busy:

    * Retry with short delay.
  * Invalid volume:

    * Normalize and retry once.
  * Max retries:

    * `1–3`
  * Logging:

    * Structured logs with:

      * symbol
      * state
      * retcode
      * spread
      * lot
      * SL/TP

* **Optimization boundaries**

  * Safe to optimize:

    * ATR grid multiplier.
    * RSI period.
    * VWAP deviation threshold.
    * Volume spike multiplier.
    * SL ATR multiplier.
    * TP RR ratio.
    * Cooldown bars.
    * Max spread.
  * Freeze initially:

    * Core failed breakout structure.
    * Rejection candle logic.
    * State machine behavior.
    * Risk framework.
    * Execution workflow.
  * Avoid optimizing:

    * Too many filters simultaneously.
    * Large parameter ranges.
    * Multi-condition combinatorics.
  * Preserve discretionary narrative:

    * “Trap → exhaustion → reversion”
    * Do not mutate core edge into random indicator stacking.

additions 
* **Signal scoring clarification**

  * Recommended architecture:

    * **Mandatory base conditions**

      * Liquidity sweep = REQUIRED
      * Rejection candle = REQUIRED
    * **Optional confirmation score**

      * RSI divergence
      * Volume spike
      * VWAP deviation
  * Final entry rule:

    * `Sweep == true`
    * `Rejection == true`
    * `OptionalScore >= MinSignalScore`
  * Example scoring:

    * RSI divergence = +1
    * Volume spike = +1
    * VWAP deviation = +1
  * Suggested defaults:

    * `MinSignalScore = 1`
    * Meaning:

      * Sweep + rejection + at least ONE confirmation.
  * Strong recommendation:

    * Do NOT allow score-only entries without sweep/rejection.
  * Reason:

    * The actual edge is:

      * liquidity trap
      * failed expansion
      * rejection
    * RSI/volume/VWAP are contextual enhancers, not primary edge creators.
  * This keeps:

    * strategy identity stable
    * optimization cleaner
    * fewer false positives
    * easier debugging

* **Formalized “volume exhaustion still valid” rule**

  * Recommended v1 definition:

    * “No fresh expansion participation.”
  * Grid-add exhaustion condition:

    * Current bar volume must be:

      * `< VolumeSpikeMultiplier × VolumeMA`
    * OR:

      * `< previous sweep candle volume`
  * Simpler preferred rule:

    * “No new volume spike since initial entry.”
  * Practical implementation:

    * Initial trap candle:

      * usually high volume.
    * Subsequent extension:

      * should show weaker participation.
  * Suggested exact logic:

    * `CurrentVolume < InitialSweepVolume`
    * AND
    * `CurrentVolume < (VolumeMA * ExhaustionThreshold)`
  * Defaults:

    * `ExhaustionThreshold = 1.0`
    * `VolumeMA = SMA(20)`
  * Grid add allowed only if:

    * Price extends further from VWAP.
    * No fresh breakout-volume expansion appears.
  * Grid expansion blocked if:

    * Another major spike appears in trend direction.
  * Reason:

    * Prevents averaging into:

      * genuine momentum continuation
      * institutional expansion
      * regime transition
  * Conceptually:

    * You want:

      * “trap fading”
    * Not:

      * “trend fighting during active participation.”
