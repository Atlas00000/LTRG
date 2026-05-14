# LTRG Phase 1 — Roadmap (Execution Engine Only)

This roadmap matches `concept.md` and your latest additions: **mandatory sweep + rejection**, **optional confirmation score** (`MinSignalScore`), and **formal volume exhaustion** for grid adds. Testing stays with you; this plan only defines **what to build** and **how to batch work** so each weekly milestone is **build-complete** before you compile.

---

## Review of your MD additions

- **Signal scoring**: Splitting **required** (sweep + rejection) from **optional score** (RSI / volume / VWAP) removes the earlier ambiguity and keeps entries aligned with the core edge. Default `MinSignalScore = 1` (“at least one confirmation”) is clear and optimizable without opening score-only entries.
- **Volume exhaustion**: Tying grid adds to **weaker volume vs trap candle and vs volume MA** (with a spike block) is concrete enough to implement without extra indicators or “AI” heuristics. It also stays inside Phase 1 scope.

No change to overall Phase 1 boundary: **single symbol, single timeframe, one EA per chart**, market orders, no POC engine, no partial closes, no multi-symbol stack.

---

## Scope guardrails (Phase 1 — do not expand)

**In scope**

- Modular but **minimal** split: configuration, indicators/signals, risk gates, execution (orders), lightweight state + optional recovery from open positions by scan.
- Rules already written in `concept.md` (including gap answers and additions).

**Explicitly out of scope until a later phase**

- Multi-symbol scanning, portfolio / correlation / routing.
- Session templates beyond what **session VWAP** implies in code (no “London kill zone” filter layer).
- AI / adaptive optimization / walk-forward automation inside the EA.
- True volume-profile POC, staged exits, partial closes, pending-order grid, news filters.
- File/database persistence of state (v1 = reconstruct from positions + inputs per `concept.md`).
- Automated test harnesses in the repo (you own testing).

**Anti–overengineering**

- Prefer **plain functions + structs** over deep inheritance or plugin frameworks.
- One **new-bar** evaluation path shared by tester and live (`OnTick` + bar time change); no parallel timer-driven signal path.
- Use **inputs + enums** for behavior toggles instead of embedding many hardcoded “strategies.”
- Add code **only** when it maps to a bullet in `concept.md`; if it is not in the spec, it is backlog.

---

## Target architecture (minimal)

| Area | Responsibility |
|------|----------------|
| **Main EA** | `OnInit` / `OnDeinit` / `OnTick`; wires modules; no heavy logic. |
| **Config / inputs** | All `input` parameters; validation in `OnInit`. |
| **Indicators** | Create/release handles; provide last closed bar values. |
| **Signal** | Sweep, rejection, optional contributors, score; returns a small struct (direction, reasons, values). |
| **Risk** | Spread, deviation, volume normalize, equity steps, cooldown, max trades/legs, SL/TP / RR / VWAP target policy. |
| **Execution** | `OrderSend` / `CTrade`; filling mode from symbol; retries per your error matrix; structured logs. |
| **State** | Enum states from `concept.md`; transitions only from signal + risk + execution outcomes. |

Suggested layout (adjust names to taste): `Experts/LTRG/LTRG.mq5` + `Experts/LTRG/Include/*.mqh`. Keep include count **small** (on the order of **5–8** files), not dozens.

---

## “Compile once before testing” — weekly discipline

For **each week**:

1. Finish the week’s **integration** on disk (all includes consistent, no dangling declarations).
2. **Compile once** in MetaEditor (fix only what the compiler reports).
3. Run **your** tests (visual / strategy tester / demo) against that build.

During the week, avoid leaving the tree in a **non-compiling** state for days: use **stubs** or **`#ifdef`-style guards** only if you must pause mid-week — prefer completing the smallest vertical slice that still compiles. The weekly sections below are ordered so **each week ends in a full EA build**, not a half-linked library.

---

## Weekly implementation plan

### Week 1 — Scaffolding and non-trading shell

**Goal**: A **compilable** EA on the chart that logs and gates on **new bar only**, with **no live orders**.

**Deliverables**

- New project: `LTRG.mq5` + minimal includes (`Types`, `Log`, `Config` or inline validated inputs).
- Inputs for magic, logging level, and **feature flag**: `TradingEnabled = false` (default false this week).
- New-bar detector; on new bar: log symbol, time, spread, bar OHLC.
- Stub modules: `SignalEvaluate()` returns “no signal”; `RiskCanOpen()` returns false when `TradingEnabled` is false; `Execution` empty or no-op.
- `OnInit`: validate symbol trade mode, stops level, volume step; log failures.

**Compile once → test**: Attach EA; confirm logs each new bar; confirm **no orders** with `TradingEnabled=false`.

**Do not**: Add indicators, grid, or `OrderSend` this week.

---

### Week 2 — Indicators and signal struct (still no orders)

**Goal**: Full **signal computation** on the **last closed bar** per `concept.md`, still **no trading**.

**Deliverables**

- Handles: ATR, RSI, session VWAP (per your spec), volume MA (e.g. SMA on tick volume).
- Implement: liquidity sweep, rejection candle, optional RSI divergence, volume spike, VWAP deviation; **mandatory** sweep + rejection + `OptionalScore >= MinSignalScore`.
- Single struct output: e.g. `SignalSnapshot` with direction enum, booleans, score, key prices (sweep level, VWAP).
- Log one structured line per signal (direction + components + score).

**Compile once → test**: Visual mode / tester; verify signal logs match chart **after bar close** only.

**Do not**: State machine beyond IDLE; no basket/grid; no risk lot math beyond maybe logging a hypothetical lot.

---

### Week 3 — Risk gates and single-market entry (no grid)

**Goal**: **First real orders**: at most **one position** in the signal direction; full **risk pipeline** except grid and basket complexity.

**Deliverables**

- `TradingEnabled` can be true; input `MaxGridLegs = 1` enforced in code path.
- Spread cap, slippage → `deviation`, filling mode query, permissions (buy/sell/both), max simultaneous trades = 1.
- Fixed lot and **% risk** lot from your formula; normalize to step; configurable min-lot reject vs clamp.
- SL/TP: per-position SL distance (fixed or ATR); TP from **VWAP-first else RR** as per doc; respect `SYMBOL_TRADE_STOPS_LEVEL`.
- Cooldown: **per direction**, **bar-based** after an entry.
- Basic `CTrade` send with your **limited retries** on requote / busy; structured log on success/failure.

**Compile once → test**: Forward test with **1 leg only**; verify SL/TP placement and logs.

**Do not**: Grid averaging, basket TP, equity level 2, or multi-leg state.

---

### Week 4 — State machine, grid legs, basket TP/SL, exhaustion

**Goal**: **Full Phase 1 trade path** as specified: counter-trend grid with caps, **volume exhaustion** for adds, **basket** TP (and basket SL if in spec), stop-add rules (max legs, spread, `MaxGridATRDistance`, opposite signal, equity soft stop).

**Deliverables**

- States: at minimum IDLE → SIGNAL_DETECTED → ENTRY_ACTIVE / GRID_EXPANDING → MANAGING_EXIT → FLAT / LOCKOUT (collapse if two states are redundant, but keep behavior).
- Grid: ATR step; legs capped; each leg market order; **grid adds** only with exhaustion rule (`CurrentVolume < InitialSweepVolume` AND `CurrentVolume < VolumeMA * ExhaustionThreshold`, block on new directional spike per doc).
- **MaxSimultaneousTrades** counts all legs; align with `MaxGridLegs` as in `concept.md`.
- Basket TP to VWAP (or RR fallback policy); flatten on basket SL / hard invalidation / equity **hard** level.
- `OnInit` **recovery**: scan open positions by magic; reconstruct leg count / direction / average price for continued management.

**Compile once → test**: Multi-leg scenarios, spread widen, opposite signal, restart with open basket.

**Do not**: Partial closes, POC profile, pending orders, second symbol, timer-based signals.

---

### Week 5 — Equity safety, error matrix polish, production hygiene

**Goal**: Behavior matches **equity soft vs hard**, full **error matrix** logging, and **optimization-ready inputs** without adding new alpha.

**Deliverables**

- Session equity peak tracking; **Level 1** stop new entries; **Level 2** close all; clear separation from LOCKOUT.
- Complete retcode handling table from `concept.md` (requote, invalid stops, market closed, no money, invalid volume) with capped retries and logs.
- Input groups, comments for “safe to optimize” vs “frozen” per doc; no extra filters.
- Final pass: no indicator leaks (`IndicatorRelease` in `OnDeinit`), no tick-heavy work outside new bar + pre-send checks.

**Compile once → test**: Stress scenarios you define (equity steps, invalid stops, reconnect).

**Do not**: New signals, session filters, AI, or “nice to have” UX beyond logging.

---

## Definition of done (Phase 1 execution engine)

- [ ] New-bar-only evaluation path; deterministic in tester vs live for the same data.
- [ ] Entry rule: sweep AND rejection AND `OptionalScore >= MinSignalScore`; no score-only entries.
- [ ] Market orders only; grid within `MaxGridLegs`; exhaustion rule enforced on adds.
- [ ] Risk: spread, deviation/filling, lot modes, SL/ATR, TP VWAP-first / RR fallback, cooldown, max trades, magic, buy/sell permissions.
- [ ] Equity soft/hard behavior; basket exit conditions; restart recovery via position scan.
- [ ] Structured logs suitable for your manual test analysis.

Anything outside this checklist is **Phase 2+** unless `concept.md` is updated first.

---

## Suggested timeline summary

| Week | Focus | Orders? |
|------|--------|---------|
| 1 | Shell, logging, new bar, init validation | No |
| 2 | Full signal + indicators | No |
| 3 | Risk + single entry/exit | Yes (1 leg) |
| 4 | Grid + basket + state + recovery | Yes (full grid) |
| 5 | Equity tiers + errors + cleanup | Yes (hardened) |

If you prefer a **4-week** cadence, merge Week 5 items into Week 4 **only** if time allows without skipping recovery or equity behavior — those are part of the stated Phase 1 risk model, not optional polish.

---

## Implementation micro-todos (repo state)

Use this as a compile-and-test checklist. Source lives under `Experts/LTRG/`.

- [ ] **Compile once** in MetaEditor: `LTRG.mq5` (includes pull from `Include/*.mqh`).
- [ ] **Week 1–2 sanity**: attach EA with `InpTradingEnabled=false`; confirm new-bar logs; enable trading only when ready.
- [ ] **Inputs**: review `Include/LTRG_Inputs.mqh` groups; set `InpMagic`, spread, grid caps, equity % for your account class.
- [ ] **Week 3 path**: first signal → single market entry; SL/TP and cooldown visible in Terminal.
- [ ] **Week 4–5 path**: adverse move → second leg only if exhaustion + VWAP distance rules pass; basket modify on each new bar; basket exit on TP/SL/invalidate; restart with open positions → comment `L1v…` parses and basket continues.
- [ ] **Equity**: force soft (no new entries) then hard (flatten + lockout) in tester; remove/reload EA to clear lockout.
- [ ] **Hedging vs netting**: logic assumes **per-position** legs with the same magic; on strict netting accounts behavior may differ — validate on your broker mode.

### Files added

| File | Role |
|------|------|
| `LTRG.mq5` | `OnInit` / `OnTick` / `OnDeinit`, state wiring |
| `Include/LTRG_Inputs.mqh` | All `input` parameters |
| `Include/LTRG_Types.mqh` | Structs / enums |
| `Include/LTRG_Log.mqh` | Thin logging macros |
| `Include/LTRG_Indicators.mqh` | ATR/RSI handles + session VWAP + volume SMA |
| `Include/LTRG_Signal.mqh` | Sweep, rejection, score, exhaustion helpers |
| `Include/LTRG_Risk.mqh` | Spread, lots, stops normalize, basket targets, equity update |
| `Include/LTRG_Execution.mqh` | `CTrade` send/close/modify with retries |
| `Include/LTRG_Basket.mqh` | Position scan, comment encode/decode |
