# Fantasy MMORPG

## Gold and refinement

Gold is character-bound Durable Character State. It is earned from approved Journey rewards and can be spent on the durable potion services (`Z`, `X`, and `C`) or the starter fallback service. Gold cannot be transferred between characters or accounts.

High-risk refinement is available only at the dedicated Refinement NPC in the Tenebris Primary Hub:

- Press `V` to inspect the equipped weapon and receive an exact quote.
- The quote shows the fee, success chance, destruction risk, and consent requirement.
- Press `Y` to submit that single consented attempt.
- A failed `+10 → +11` attempt destroys the Item Instance. No protection consumable is available in the public MVP.

Purchases and refinement results are committed through Nakama Durable Commands with permanent operation receipts. Retrying an operation ID returns the original result, including after reconnecting.

## Verification

Run the Godot tests from the repository root:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
for test in game/tests/*_tests.gd; do
  "$GODOT" --headless --path game --script "${test#game/}"
done
```

Additional checks:

```sh
node --test infrastructure/nakama/tests/*.mjs
node --check infrastructure/nakama/modules/index.js
bash -n infrastructure/nakama/tests/onboarding_rpc_test.sh
```

The Nakama RPC contract requires the local Docker stack to be running before executing `infrastructure/nakama/tests/onboarding_rpc_test.sh`.
