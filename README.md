# PayBuddy

Faster MTN Mobile Money transactions for agents in Ghana. The agent types the
customer number and amount; PayBuddy dials `*171#` on the agent SIM and goes
through the USSD menus. It stops at the screen with the customer's name so the
agent can check it and type the PIN. **The app never types, reads or stores a
PIN.** Every transaction is saved on the phone with its transaction ID, amount,
new balance and the network's own message.

Independent tool for agents. Not made by or affiliated with MTN.

## Run it

Needs Flutter 3.44 (the version this project was created with) and an Android
phone with a SIM. USSD can't run on an emulator.

```sh
flutter pub get
flutter test
flutter run
```

Every push also builds a debug APK in GitHub Actions (Actions tab, the
`paybuddy-debug-apk` artifact) that can be installed directly.

On first start the app asks for three things: the Accessibility Service (to
read the USSD pop-ups and type menu answers), the phone calls permission (to
dial) and the agent SIM.

## How it works

* `docs/BUILD_PLAN.md`: architecture and milestones.
* `docs/FLOW_SCRIPTS.md`: the JSON flow script format.
* `assets/flows/`: built-in flow scripts for cash-in, cash-out and balance check.
  **Their menu texts are placeholders** until checked against real `*171#`
  screens. A wrong script stops safely before the PIN; it never guesses.
* `lib/core/`: pure Dart logic (USSD engine, result parser, rules, storage).
* `lib/ui/`: the pages, matching the approved mockups.
* `android/app/src/main/kotlin/`: the small native part: Accessibility Service,
  dialling on the chosen SIM, SIM list, permissions, contact picker.
