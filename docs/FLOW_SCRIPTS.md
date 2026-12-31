# Flow scripts

Each transaction type has one **fixed** flow script in `assets/flows/`. Agents
can view a flow in Settings but can't edit or import one. When MTN changes a
menu, update the JSON here and release a new app version.

A flow is a fixed sequence of replies. The app never searches a menu for an
option by its words: it sends `3`, then `1`, then the customer number, and so on,
in this exact order.

The real cash-in flow, taken from screenshots of a `*171#` session on an MTN
agent SIM:

```json
{
  "id": "cash_in",            // cash_in, cash_out, airtime, to_agent or balance
  "name": "Cash-in",
  "version": 2,
  "updated": "2026-12-18",
  "dial": "*171#",
  "steps": [
    { "label": "Choosing Cash In", "expect": ["MainMenuAgent", "3) Cash In"], "reply": "3" },
    { "label": "Choosing Mobile Money User", "expect": ["Cash In", "1) Mobile Money User"], "reply": "1" },
    { "label": "Entering customer number", "expect": ["Enter mobile number"], "reply": "{number}" },
    { "label": "Repeating customer number", "expect": ["Repeat mobile number"], "reply": "{number}" },
    { "label": "Entering amount", "expect": ["Enter amount"], "reply": "{amount}" },
    {
      "label": "Your turn: name check and PIN",
      "expect": ["Cashin to", "Enter MM PIN"],
      "name": "Cashin to (?<name>.+?)\\s+233\\d{9}",
      "pause": true
    }
  ],
  "success": ["Receive Cash In made from"]
}
```

| Key | Meaning |
|-----|---------|
| `label` | Shown in the running overlay. |
| `dial` | The code to dial. It may contain `{number}` and `{amount}`, like airtime's `*171*22*{amount}*{number}#`. |
| `reply` | What to send on this screen: a fixed menu number (`"3"`), `{number}` (the customer number, `0241234567`), `{amount}` (`200` or `200.50`) or `{reference}` (the agent's reference from the To agent form, or `00` when left empty). |
| `expect` | A safety check, not a search: text that must be on the screen before the reply is sent (case and spacing are ignored). If it isn't, the app presses Cancel and stops, so a number is never typed into the wrong menu. An empty list means no check. |
| `pause` | Stop sending. The app shows the customer name and the agent types the PIN. This must be the **last** step, there must be exactly one, and it needs `expect`. |
| `name` | A regular expression with a `(?<name>...)` group that finds the customer name on the pause screen. |
| `success` | Words in the final message that mean the transaction went through. MTN's cash-in message says `Receive Cash In made from <agent> for GHS 1.00 to 233…`, which has no "successful" in it. |
| `pending` | Words in the final message that mean the network is still waiting. MTN answers a cash-out with `Waiting for Authorization` while the customer approves on their own phone. The app saves it as **Needs check** with a note to check for the SMS before paying out. |
| `placeholder` | `true` while a flow hasn't been checked against real screenshots. It shows as "Example" in Settings. |

Each step has exactly one of `reply` or `pause`. If the network doesn't answer
a step within the wait time (30 s by default), the app cancels the session.

After the pause, the next pop-up is the network's final message. The app reads
the amount, transaction ID and new balance from it if they're there. If it can't
tell whether the transaction went through, it saves it as **Needs check**.

Status: cash-in, cash-out and balance check all come from real `*171#`
screenshots. Cash-out is `2` > `1` > number > number again > "Amount" > PIN.
Balance check is `7` (My Wallet) > `1` (Check Balance) > "Fee is GHS 0.00. Enter
MM PIN". The result reads "Current Balance: GHS 4,776.03, Available Balance: GHS
4,776.03", and the **current** balance becomes the float on Home.

Airtime has no menus. The whole request is one code,
`*171*22*{amount}*{number}#` (for example `*171*22*5*0248704080#`), so its only
step is the PIN hand-off at "Send GHS 5 Airtime to 233… Enter MM PIN". The
result reads "Airtime payment made for GHS 1.00 to 233… TransactionID: 96359700231".
A USSD code can't contain a decimal point, so the form only allows whole cedis
for airtime.

Agent to agent (`to_agent`): `*171#` > 1 (Pay To) > 1 (Agent) > number > repeat
number > amount > "Enter Reference", where the app sends `{reference}`: what the agent
typed in the form's optional Reference box (letters, numbers and spaces, up to 30), or `00`
when it is empty > hand-off at
"Confirm payment to - 233…. for GHS 100 with reference: 00. … Enter MM PIN". MTN
shows no agent or business name here, so the agent checks the number. The result
reads "Payment made for GHS 100.00 to 233… Current Balance: GHS 4,376.03, …
Transaction ID: 96376401624", and the current balance becomes the float.

Airtime check (`airtime_left`): `*124#` answers at once, with no menu and no PIN:
"Your a/c is GHC3.48,SMS: 3229Units,J4u:0.00GHC,BOR a/c 0.00GHC". The first
amount is the airtime left shown on Home. It never touches the float. The step's
optional `action` is the text Settings shows for it.
