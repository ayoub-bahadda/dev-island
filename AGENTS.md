This is a Blood package (`package.blood` + `.blood` files) for a macOS notch HUD.
Run `blood guide` for syntax, `blood guide ui` for the UI toolkit.
Gate: `make check lint test`. Keep `model.blood`, `agents.blood`, `forms.blood` `store.blood` and `markdown.blood` pure; I/O goes through `Island.fx` into `main.blood`.
See CONTRIBUTING.md for the rules (non-blocking probes, low idle CPU).
