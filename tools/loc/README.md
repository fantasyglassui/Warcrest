# Translations

The German, French and Spanish files in `Locales/` are generated from here.

- `all.json`: every English string, in order. `de.txt`, `fr.txt`, `es.txt`: `index<TAB>translation` per line (newlines written as `\n`).
- New strings: put `[english, german, french, spanish]` rows in a JSON file, run `python3 add.py rows.json`, then `python3 gen.py`.
- `python3 extract.py out.json` lists the strings the code uses (compare with `all.json` to find new ones).
- `python3 prune.py` drops strings the code no longer uses. Add the code first, then translations, then prune.
- Keep `%s` / `%d` in the same order as the English (tests/test_locale.py checks).
