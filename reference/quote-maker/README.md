# Quote Maker v2.11: the source, for the quote module

`stg-quote-maker-source-2.11.0.tgz` is the source of ST Green Quote Maker v2.11 (26 Oct 2026), the Windows app
that makes ST Green's quotations today. It is kept here so that the quote module in Arka can be built from it,
and so that it is not lost with a chat session again (that happened once).

- **From:** the product owner, attached in the chat on 26 Nov 2026 (request R51). He is its author, Shravan
  Chaudhary (request R52).
- **Licence:** `LICENSE.txt` and `NOTICE.txt` inside the archive. The software and its designs belong to Shravan
  Chaudhary. Do not give this archive to anyone outside ST Green. Where its code or designs are used in Arka,
  the credit "Developed by Shravan Chaudhary" and the copyright notices stay.
- **Kept as it came:** nothing in the archive is changed here. It holds no keys or passwords (checked on
  26 Nov).

## Reading it

Unpack it outside the repository, in a new empty folder:

```
mkdir /tmp/qm && tar -xzf reference/quote-maker/stg-quote-maker-source-2.11.0.tgz -C /tmp/qm --no-same-owner
```

Read in this order:

| File | What it gives |
| --- | --- |
| `GUIDE.md` | What the app does, version by version, and every setting |
| `data/defaults.json` | Every setting with its default, and the whole product list |
| `src/shared/catalog.js` | The rules of the dropdowns: which watts, sizes and batteries are offered |
| `src/shared/compute.js` | The calculations: units, the bill, the subsidy, payback, off-grid |
| `src/shared/vm.js` | The words and figures a PDF gets |
| `src/renderer/settings-ui.js`, `src/renderer/app.js` | The settings screens and the quote form |
| `templates/` | The two PDF designs, ST Green Signature and ST Green Classic |
| `test/` | Its own test figures, to check Arka's sums against |

What it has, and what that changes in Arka's plan, is in `docs/leads-visits-quotes.md`, sections 19 and 20.
