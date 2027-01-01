# PayBuddy build plan

PayBuddy is an Android app for MTN Ghana Mobile Money agents. The agent types a
customer number and an amount; the app dials `*171#` on the agent SIM and fills
in the USSD menus. It stops at the screen that shows the customer's name so the
agent can check it and type the PIN. **The app never types, reads or stores a
PIN.**

The approved screen mockups are the spec:
https://claude.ai/artifact/Sc8q6ft8kYfu6on8RyEUAF (they say "Agent Desk"; the
app is called PayBuddy).

## How the pieces fit

```
 Flutter (Dart)                                   Native (Kotlin, kept small)
 ───────────────────────────────────────────      ─────────────────────────────
 UI pages (1-8)                                    MainActivity
   │                                                 └ MethodChannel  paybuddy/native
 AppState (ChangeNotifier)                              dial(code, simIndex)
   │                                                    listSims()
 TransactionRunner ── UssdEngine ── FlowScript          isAccessibilityOn / openSettings
   │                     │  ▲                           replyUssd(text) / cancelUssd()
   │                     ▼  │                           pickContact()
   │                 NativePhone   ◄─── EventChannel  paybuddy/ussd  (screen text)
   │                                                 UssdAccessibilityService
 ResultParser                                          reads the phone app's USSD
 TransactionRepository (sqflite)                       dialog, types replies,
 SettingsStore (shared_preferences)                    presses Send / Cancel
```

* **Flow scripts** (`assets/flows/*.json`): one fixed script per transaction
  type, built into the app. Each step sends a fixed reply (`3`, `1`) or a value
  (`{number}`, `{amount}`), in a fixed order, or is `pause` to hand over to the
  agent. A short `expect` text is only a safety check. Agents can't edit flows.
* **USSD engine**: a pure-Dart state machine. It gets each screen's text, checks
  it against the current step, answers or stops. It stops on a mismatch (never
  guesses) and when the network does not answer within 30 s.
* **Hand-off**: at the pause step the engine stops typing, shows the customer
  name from the network in big letters, and waits for the agent to type the
  PIN in the phone's own USSD box.
* **Result parser**: reads the final network message for transaction ID,
  amount and new balance. If it can't tell success from failure, the record is
  saved as **Needs check**. The raw network message is always kept.
* **Local records**: sqflite table `transactions`; settings in
  shared_preferences.

## Milestones (each one is a commit with analyze + tests passing)

| # | Milestone | Done when |
|---|-----------|-----------|
| 0 | Plan, project setup, CI, theme, name, icon | This file; `PayBuddy` name; launcher icon (phone + check on yellow); Material 3 light/dark theme with `#FFCB05`; GitHub Actions builds a debug APK |
| 1 | Core logic (pure Dart) | Models, flow script loader, USSD engine, result parser, number/amount rules, records repository, settings store; unit tests |
| 2 | Native bridge (Kotlin) | Accessibility Service, dial on chosen SIM, SIM list, permission checks and pop-up, contact picker; Dart `Phone` interface + fake for tests |
| 3 | Page 1 Onboarding | Welcome, setup checklist, accessibility step, SIM step (optional balance test). App returns here if a permission is turned off |
| 4 | Page 2 Home | SIM chip, Balances card (money and airtime, a check for each, Top up airtime), today tiles, sections Money / Custom operations (four per row: Airtime, those added from More, then More), bottom nav |
| 5 | Page 3 Transaction form | Type toggle, number + contacts, amount + chips, MTN prefix tick / warning, block cash-in over float, confirm sheet |
| 6 | Page 4 Running overlay | Step list, hand-off card with customer name, stopped/error card, Cancel, 30 s timeout |
| 7 | Page 5 Result | Success / failed / not confirmed (Needs check) with It went through / It failed |
| 8 | Page 6 History | Search, chips, day groups with totals, filter sheet, detail with raw message, Copy ID, Repeat |
| 9 | Page 8 Settings | SIM, permissions, flow scripts (view only; fixed in the app), wait time, MTN prefixes, CSV export, delete history, theme. **No app lock** |
| 10 | Real menu texts | Fixed reply sequences from Ben's screenshots: cash-in, cash-out, balance and airtime done (2026-12-18) |
| M11 | Page 7 Reports | Period toggle, totals, daily chart (built while waiting for the *171# screenshots) |

## Agreed rules

* MTN prefixes 024, 025, 053, 054, 055, 059 (editable in Settings). Other
  prefixes only warn (number portability).
* An amount above the last known float warns after Continue and offers a balance check. It is never blocked.
* 30 s wait for the network per step (editable).
* "Not made by or affiliated with MTN"; no MTN logo or brand.

## What is still unknown

The real `*171#` menu texts and option numbers for cash-in, cash-out and
balance check. The shipped flow scripts are placeholders; the engine refuses to
continue when a screen doesn't match, so a wrong script stops safely before the
PIN.
