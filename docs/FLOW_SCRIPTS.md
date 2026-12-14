# Flow scripts

Each transaction type has a JSON flow script. The built-in ones are in
`assets/flows/`; an agent can import or edit their own in Settings, which
replaces the built-in one on that phone.

```json
{
  "id": "cash_in",            // cash_in, cash_out or balance
  "name": "Cash-in",
  "version": 1,
  "updated": "2026-12-14",
  "placeholder": true,        // menu texts still need checking on a real phone
  "dial": "*171#",
  "steps": [
    { "label": "Choosing Transfer Money", "expect": ["Transfer Money"], "choose": "Transfer Money" },
    { "label": "Entering customer number", "expect": ["number"], "reply": "{number}" },
    { "label": "Entering amount", "expect": ["amount"], "reply": "{amount}" },
    { "label": "Your turn: name check and PIN", "expect": ["PIN"], "pause": true }
  ]
}
```

Each step waits for the next USSD pop-up and then:

| Key | Meaning |
|-----|---------|
| `label` | Shown in the running overlay. |
| `expect` | Text(s) that must **all** be on the pop-up (case and spacing ignored). If they aren't, the app presses Cancel and stops. It never guesses. |
| `choose` | Pick a menu option by its words. The app finds the number in front of it (`3. Cash In` -> replies `3`), so a reordered menu still works. |
| `reply` | Type this. `{number}` is the customer number (`0241234567`), `{amount}` the amount (`200` or `200.50`). |
| `pause` | Stop typing. The app shows the customer name and the agent types the PIN. Must be the **last** step, and there must be exactly one. |
| `name` | Optional regular expression with a `(?<name>...)` group to find the customer name on the pause pop-up. Without it the app tries common patterns such as `to AMA MENSAH`. |

Each step must have exactly one of `choose`, `reply` or `pause`. If the
network doesn't answer a step within the wait time (30 s by default), the app
cancels the session.

After the pause, the next pop-up is taken as the network's final message and
read for the transaction ID, amount and new balance. If the app can't tell
whether it went through, the transaction is saved as **Needs check**.
