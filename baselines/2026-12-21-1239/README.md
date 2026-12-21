# Dayline baseline — 2026-12-21 12:39

This baseline identifies the user's confirmed working iPhone build installed at 2026-12-21 12:39 (local time).

## Canonical artifact

- IPA: `dayline-personal-unsigned.ipa`
- IPA SHA-256: `a14570430db7e38787659fa49d6f40eccddaf996a2212b8fbcd9ccb7f5cf8873`
- Extracted Flutter asset root: `Payload/Runner.app/Frameworks/App.framework/flutter_assets/assets/dayline/`

## Exact embedded source fingerprints

| File | Size (bytes) | SHA-256 |
|---|---:|---|
| `index.html` | 348953 | `13e58ec07aafbd6934de3778079eb9a0ac2fd6c603efba56482f17225cfc945d` |
| `habits.js` | 21142 | `b86a52afd1aef69072b037b6e5370635acfb114a6b55d8d53d2ac4662589df91` |
| `habits.css` | 19712 | `f6cbca50350311f88312133aadde70d38ae720ca0bfc15c5e4dbe1976f790af1` |

## Important source-of-truth warning

The current working branch `feature/ios-first-native-steps-widgets` contains different versions of these three files. Their Git blob SHAs do not match the embedded files above. Therefore, do not treat the current branch contents as this baseline and do not build future baseline-based releases from it until the exact embedded source files have been restored into the repository and verified against these SHA-256 fingerprints.

The IPA uploaded in the Dayline project conversation is the canonical recovery artifact. Extract the three files from the path above, restore them to the repository's `mobile/assets/dayline/` directory, verify the SHA-256 values, then create the baseline source commit and tag.

## User-confirmed scope

At this checkpoint, the user confirms this is the preferred working version. The later planned Statistics mood section and Liquid Glass visual improvements had not yet been added. Do not introduce either change unless requested.

## Checkpoint metadata

- User-reported installation time: 2026-12-21 12:39
- Baseline branch: `baseline/2026-12-21-1239`
- Status: checkpoint metadata saved; exact source restoration still pending.
