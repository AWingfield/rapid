# Contributing

Thanks for helping. Fixes to translations, hints and hooks are especially welcome.

- Words live in `Content/items.csv`. Run `swift run PackBuilder --check` before you open a pull request; it fails on any broken row and names the row id.
- Code changes need passing tests: `swift test`.
- Keep app copy short and plain. No exclamation marks except "Carregat!".
- Nothing political: no flags, parties or referendum topics.

## Sign-off (DCO)

Add a `Signed-off-by` line to each commit (`git commit -s`) to confirm you wrote the change and can license it under the project's licences ([Developer Certificate of Origin](https://developercertificate.org)). Code is MIT; anything in `Content/` is CC BY-SA 4.0.
