# ER2-ENGINE

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.png">
    <img src="assets/logo.png" width="220"
         alt="ER2-ENGINE: a Quarto engine for ER2">
  </picture>
</p>

[![Version](https://img.shields.io/github/v/release/MathOpenTools/ER2-ENGINE?label=version)](https://github.com/MathOpenTools/ER2-ENGINE/releases/latest)
[![CI](https://github.com/MathOpenTools/ER2-ENGINE/actions/workflows/test.yml/badge.svg)](https://github.com/MathOpenTools/ER2-ENGINE/actions/workflows/test.yml)
[![Quarto](https://img.shields.io/badge/quarto-%E2%89%A5%201.9-2596be)](https://quarto.org)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Documentation](https://img.shields.io/badge/docs-Quarto-blue)](https://mathopentools.github.io/ER2-ENGINE/)
[![ER2 — mathematical Python](https://raw.githubusercontent.com/MathOpenTools/ER2/main/assets/er2-badge.svg)](https://mathopentools.github.io/ER2/)

Run [ER2](https://github.com/MathOpenTools/ER2) code inside
[Quarto](https://quarto.org) documents as ` ```{er2} ` cells, and have it
highlighted as ER2.

**[Documentation →](https://mathopentools.github.io/ER2-ENGINE/)**

This repository is the sibling of
[PARI-GP-ENGINE](https://github.com/MathOpenTools/PARI-GP-ENGINE): the same
kind of extension, the same layout, for a different language. It provides:

| Part | What it is |
| --- | --- |
| **Engine** | A Quarto [engine extension](https://quarto.org/docs/extensions/engine.html) that executes ` ```{er2} ` cells with ER2, one session per document, and puts the results — text, LaTeX, figures — in the rendered document. |
| **Highlighting** | ER2's own KDE/Skylighting syntax definition (`er2.xml`: `sym`, `5r`, `^^` and the constants `oo`, `I`, `pi`, `E` on top of Python), applied automatically. |

````markdown
---
engine: er2
---

```{er2}
sym x
factor(x^2 - 1), phi(2^61 - 1), 1/3
```
````

| | |
| --- | --- |
| **Quarto** | 1.9 or newer |
| **ER2** | installed, with the `er2` command on `PATH` (or named explicitly) |
| **Platforms** | Linux and macOS, both in CI. Not Windows: ER2 needs `cypari2`, which has no Windows build (use WSL) |
| **Install** | `quarto add MathOpenTools/ER2-ENGINE` |
| **Licence** | MIT |

**Status: 0.4.0** (2026-12-23), for ER2 0.12; what changed is in
[CHANGELOG.md](CHANGELOG.md). See [PLAN.md](PLAN.md) for the milestones
and the decisions behind the design.

## Why an engine, when ER2 already runs in Quarto

ER2 runs in Quarto through its Jupyter kernel: `jupyter: er2` and
` ```{python} ` cells. That route is ER2's own and stays the right one when a
document needs editor Python tooling or has to mix languages. What it cannot
do is execute a block written ` ```{er2} ` — Quarto picks the engine from the
block's language before any kernel is asked.

This engine does not use Jupyter at all. Like PARI-GP-ENGINE with `gp`, it
runs ER2's interpreter as an external program, once per document: a small
runner script, shipped inside the extension, under the Python ER2 is
installed in. So there is no kernel to install and no daemon to restart.
[PLAN.md](PLAN.md) has the comparison.

## Requirements

- **Quarto ≥ 1.9** — engine extensions do not exist in earlier versions.
- **ER2**, from [PyPI](https://pypi.org/project/er2/): `uv tool install er2`
  (or `pipx install er2`, or `pip install er2`).
  The engine uses the Python behind the `er2` command, so whatever
  environment ER2 is installed in is the one documents run in.
  From ER2 0.10 SymPy is an optional extra: documents that compute with
  it (`sqrt(x)`, `pi`, `log`) need `uv tool install
  "er2[sympy]"`; without it such a cell stops with an error that says so.
- **Matplotlib**, only for figures, in that same environment.

### Compatibility

What each release of ER2-ENGINE has been tested with:

| ER2-ENGINE | ER2 | Python | Quarto |
| --- | --- | --- | --- |
| 0.2.0 (2026-11-30) | 0.9.0 | 3.12–3.14, as ER2 (CI on 3.14) | 1.9 or newer |
| 0.3.0 (2026-12-09) | 0.11.0, with `er2[sympy]` (CI, Linux and macOS); ER2's `main`, with and without `er2[sympy]` (CI, Linux) | 3.12–3.14 (CI on 3.14) | 1.9 or newer (tested with 1.9.38) |
| 0.4.0 (2026-12-23) | 0.12.0, with `er2[sympy]` (CI, Linux and macOS); ER2's `main`, with and without `er2[sympy]` (CI, Linux) | 3.13–3.14, as ER2 (CI on 3.14) | 1.9 or newer (tested with 1.9.38) |

CI tests every commit with the latest ER2 on PyPI and with ER2's `main`
branch, so the next ER2 release is covered before it is published.
Without SymPy the test suite runs (the one SymPy case is skipped); the
examples and the site need it. ER2 releases outside that range may work,
but nothing tests them; Python
3.15 does not, until cypari2, which ER2 depends on, has wheels for it.

## Installing

**For every document, in any folder** (Linux and macOS; it checks the
prerequisites, asks for your password once, and tests the result):

```bash
curl -fsSL https://raw.githubusercontent.com/MathOpenTools/ER2-ENGINE/main/install.sh | bash -s -- --global
```

From a clone, `./install.sh --global` does the same. Then `engine: er2`
works in any `.qmd`, from the terminal, RStudio, Positron or VS Code, and
keeps working after Quarto upgrades. If R is installed, it also sets up
RStudio, so that *Run* and *Run All* on `{er2}` chunks work (below).

**Into one project**, to carry the engine with it (for a project you
share):

```bash
quarto add MathOpenTools/ER2-ENGINE
```

Or clone the repository and run the installer, which checks the
prerequisites first and tells you exactly what is missing:

```bash
./install.sh            # check, then install into the current project
./install.sh --check    # report only, install nothing
./install.sh --version  # the versions installed
```

### Where Quarto looks for the engine

Quarto has no global extensions: it finds this one only in `_extensions/`
next to the document, or in the `_extensions/` of the Quarto project the
document belongs to (the nearest folder above with a `_quarto.yml`). If it
does not find it, it falls back to Jupyter and stops with "Jupyter is not
available in this Python installation". To install once for a whole tree
of folders, put a `_quarto.yml` (`project: type: default`) in its top
folder and run `quarto add` there. To use ER2 in any folder with nothing
per folder, use ER2's Jupyter route (`jupyter: er2`), or make the engine
available to every document with `sudo tools/global-engine.sh install
_extensions/er2` (Quarto internals, not a documented feature); all are
explained in
[Get started](https://mathopentools.github.io/ER2-ENGINE/getting-started.html).

### RStudio

RStudio does two different things with a `.qmd`:

- **Render** (Ctrl+Shift+K) runs Quarto, so it works wherever the command
  line does: with this engine where Quarto finds it (see *Where Quarto
  looks for the engine*), and with `jupyter: er2` in any folder once
  `QUARTO_PYTHON` is in `~/.Renviron`.
- **Run** (the ▶ of a chunk, Ctrl+Enter) and **Run All** (Ctrl+Alt+R) do
  not use Quarto: RStudio runs the chunk itself, through knitr. Without
  an `er2` knitr engine it starts a new `er2` process for every chunk, so
  a name defined in one chunk is gone in the next (`NameError: name 'K'
  is not defined`).

The R package in `tools/rstudio/er2addin` fixes the second: its knitr
engine runs every `{er2}` chunk in **one ER2 session** (the engine's own
runner, kept open), so Run and Run All keep the state from chunk to chunk,
show ER2's tracebacks and show Matplotlib figures under the chunk. It also
adds *Addins → Insert ER2 chunk*, because RStudio's *Insert chunk* button
has a fixed list of languages.

`install.sh --global` sets it all up when R is installed; on its own:

```bash
curl -fsSL https://raw.githubusercontent.com/MathOpenTools/ER2-ENGINE/main/install.sh | bash -s -- --rstudio
```

(`./install.sh --rstudio` from a clone). It installs the package and the
R packages it needs into your R library, and adds to `~/.Rprofile` the
hook that registers the engine whenever knitr loads:

```r
setHook(packageEvent("knitr", "onLoad"), function(...) {
  if (requireNamespace("er2addin", quietly = TRUE)) {
    er2addin::register_er2_engine()
  }
})
```

Then restart RStudio. The session starts in the working directory at the
first chunk and lasts as long as the R session: `er2addin::er2_restart()`
(or *Session → Restart R*) gives an empty one; interrupting a chunk
(Esc) restarts it too. It uses the same Python as the engine: the option
`er2.python`, else `ER2_PYTHON`, else the Python of the `er2` command
(also in `~/.local/bin` when RStudio's `PATH` lacks it).

To give the addin a shortcut, open *Tools → Modify Keyboard Shortcuts*,
search for "ER2" and press the keys (for example Ctrl+Alt+Shift+I, next
to Ctrl+Alt+I for an R chunk). Or use a snippet: open *Tools → Edit Code
Snippets → Markdown*, add these lines at the end (the indented lines start
with a tab) and save, then type `er2` in a `.qmd` and press Shift+Tab:

````text
snippet er2
	```{er2}
	${0}
	```
````

## Using it

Set `engine: er2` in the front matter, then write ` ```{er2} ` cells. Every
cell runs in **one** ER2 session, in order, so anything a cell defines is
still there in the next one. As in a notebook, a cell whose last line is an
expression shows its value — as maths when it has a LaTeX form — unless the
line ends with `;`.

### Cell options

Written as `#|` comments at the top of a cell.

| Option | Default | Effect |
| --- | --- | --- |
| `eval` | `true` | Run the cell. `false` shows the code without running it. |
| `echo` | `true` | Show the source. |
| `output` | `true` | Show the output. `asis` inserts printed text as raw markdown. |
| `error` | `false` | `true` renders exceptions into the document; `false` stops the render. |
| `warning` | `true` | `false` hides what the cell wrote to stderr. |
| `include` | `true` | `false` drops the cell from the output entirely (it still runs). |
| `latex` | `true` | `false` shows values as plain text instead of maths. |
| `classes` | — | Extra CSS classes for the code block. |
| `filename` | — | Filename label above the code block. |
| `label` | — | Cell label; a `fig-…` label makes the first figure cross-referenceable. |
| `fig-cap` | — | Figure caption. |
| `fig-alt` | — | Alternative text of a figure. |
| `fig-width` | — | Width of a figure. |

### Document options

Everything under `er2:` in the front matter, all optional:

```yaml
---
engine: er2
er2:
  python: /path/to/python   # a Python that can `import er2`
  timeout: 300              # seconds before the render gives up
  highlight: true           # inject the syntax definition automatically
  latex: true               # show values as maths
  fig-format: svg           # default: svg for HTML, pdf for LaTeX, png otherwise
  fig-dpi: 96
  prelude: |                # ER2 code run once, before the first cell
    sym x, y
  echo: true                # defaults for every cell in the document
  output: true
  error: false
  warning: true
---
```

Without `python:`, the engine uses `$ER2_PYTHON`, then the interpreter of the
`er2` command on `PATH`, then `python3`.

### Inline code

`` `{er2} expr` `` in prose is evaluated where it appears, so it sees whatever
the cells above it left behind. `` `{er2} latex(f)` `` is inline maths.

### Figures

Every Matplotlib figure left open at the end of a cell is saved and shown,
then closed: SVG for HTML, PDF for LaTeX, PNG otherwise.

### Caching

`freeze: auto` or `freeze: true` work as with any engine. Note that Quarto
honours `freeze` only in a render of a whole project; a single file rendered
on its own is always executed.

## Examples

`examples/` holds a numbered series, each document short and about one thing.
`make examples` renders all of them. They use ER2 0.7 features (matrices,
finite fields, series); the engine itself also works with older ER2.

| | |
| --- | --- |
| [`hello.qmd`](examples/hello.qmd) | The smallest thing that works. |
| [`01-syntax.qmd`](examples/01-syntax.qmd) | The five differences from Python, and nothing else. |
| [`02-number-theory.qmd`](examples/02-number-theory.qmd) | Factorisation, arithmetic functions and primes, on PARI. |
| [`03-algebra.qmd`](examples/03-algebra.qmd) | Matrices, finite fields, resultants, Gröbner bases, number fields. |
| [`04-series.qmd`](examples/04-series.qmd) | Power series, generating functions, Dirichlet series, Euler products. |
| [`05-plots.qmd`](examples/05-plots.qmd) | Matplotlib figures with captions and cross-references. |

## Development

```bash
make build      # compile src/er2.ts -> _extensions/er2/er2.js
make test       # render the test documents and check the output
make examples   # render examples/
make check      # all of the above, plus lint
make doctor     # report whether quarto and er2 are usable
make lint       # ruff on the runner
make docs       # render the documentation site into docs/_site
make clean-install  # install the published release into an empty directory
```

`ER2_PYTHON=/path/to/ER2/.venv/bin/python make test` runs the tests against a
particular ER2 checkout; the figure tests are skipped where Matplotlib is not
installed.

`make clean-install` is the one check that does not use the repository: it
runs `quarto add` in an empty directory outside it and renders a document
with execution, inline code, highlighting and a figure. `REF=--local`
installs the working tree instead.

### Continuous integration

- [`test.yml`](.github/workflows/test.yml), on every push and pull request,
  on Linux and macOS: installs ER2 from its repository and Quarto, rebuilds
  the engine and **fails if the committed `er2.js` is stale**, then runs the
  tests, the examples, the docs site and a clean install of the working tree.
- [`clean-install.yml`](.github/workflows/clean-install.yml), weekly: installs
  the *published* release with `quarto add` and renders with it.
- [`release.yml`](.github/workflows/release.yml), on a `v*` tag: checks the
  tag agrees with `VERSION`, `_extension.yml` and `CITATION.cff`, runs
  everything, publishes the release with that version's changelog section,
  and installs what it just published on Linux and macOS.
- [`pages.yml`](.github/workflows/pages.yml): renders `docs/` and deploys it
  to GitHub Pages.

## Limitations

- Quarto allows **one engine per document**, so a document using `er2`
  cannot also run `{python}` cells. ER2's Jupyter route does not have this
  limit.
- Only Matplotlib figures are captured.
- HTML output (`_repr_html_`, such as a pandas table) is used only in HTML
  formats; elsewhere the value falls back to LaTeX or plain text.

## License

(c) Enrique Pérez Herrero. MIT, see [LICENSE](LICENSE). `er2.xml` comes from
[ER2](https://github.com/MathOpenTools/ER2) (`examples/er2.xml`), also MIT.

The extension runs ER2 as an external program, in whatever Python ER2 is
installed in, and neither includes nor links against it or its
dependencies — among them `cypari2` and PARI/GP, which are GPL.
