#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Organization: MathOpenTools
# Copyright (c) 2026 Enrique Pérez Herrero
# Install ER2-ENGINE into the current Quarto project, after checking
# that everything it needs is present.
#
#   ./install.sh            check the prerequisites, then install
#   ./install.sh --global   check, then install for every document in
#                           any folder (asks for the sudo password),
#                           and, if R is installed, for RStudio too
#   ./install.sh --rstudio  only the RStudio part of --global (below)
#   ./install.sh --check    only report what is present or missing
#   ./install.sh --version  only the versions installed
#   ./install.sh --no-check install without checking first
#
# Without cloning this repo:
#
#   quarto add MathOpenTools/ER2-ENGINE    # into the current project
#   curl -fsSL "$RAW/install.sh" | bash -s -- --global   # any folder
#
# where RAW is the URL below.
set -uo pipefail

REPO="MathOpenTools/ER2-ENGINE"
QUARTO_MIN="1.9.0"
RAW="https://raw.githubusercontent.com/$REPO/main"
# overridable for tests only (they run it under `unshare -r`)
SUDO=${GLOBAL_ENGINE_SUDO:-sudo}

ok()   { printf '  \033[32m✓\033[0m %s\n' "$*"; }
bad()  { printf '  \033[31m✗\033[0m %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }

# Compare dotted versions: version_ge 1.9.38 1.9.0
version_ge() {
  [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]
}

MISSING=0

check_quarto() {
  if ! command -v quarto >/dev/null 2>&1; then
    bad "quarto not found — install it from https://quarto.org/docs/download/"
    MISSING=$((MISSING+1)); return
  fi
  local v; v="$(quarto --version 2>/dev/null)"
  if version_ge "$v" "$QUARTO_MIN"; then
    ok "quarto $v (engine extensions need >= $QUARTO_MIN)"
  else
    bad "quarto $v is too old — engine extensions need >= $QUARTO_MIN"
    MISSING=$((MISSING+1))
  fi
}

# The Python the engine will use, found the same way the engine finds it
# (src/er2.ts, resolvePython): $ER2_PYTHON, else the interpreter the
# `er2` command was installed with, else python3.
er2_python() {
  if [ -n "${ER2_PYTHON:-}" ]; then echo "$ER2_PYTHON"; return; fi
  local er2 first second
  er2=$(command -v er2 2>/dev/null) || { echo python3; return; }
  case "$er2" in
    *.exe|*.EXE)
      # A Windows launcher keeps the interpreter as text near its end.
      local found
      found=$(tail -c 65536 "$er2" \
        | LC_ALL=C grep -aoE '[A-Za-z]:\\[^"<>|*?]*pythonw?\.exe' \
        | tail -1)
      echo "${found:-python}"; return ;;
  esac
  first=$(head -1 "$er2"); second=$(sed -n 2p "$er2")
  case "$first" in
    '#!/bin/sh'*)
      # pip's wrapper for a path with spaces: '''exec' "/path/python"
      # ...
      second=${second#\'\'\'exec\' \"}; echo "${second%%\"*}" ;;
    '#!/usr/bin/env '*) echo "${first#\#!/usr/bin/env }" ;;
    '#!'*)              echo "${first#\#!}" ;;
    *)                  echo python3 ;;
  esac
}

check_er2() {
  local py; py="$(er2_python)"
  if command -v er2 >/dev/null 2>&1; then
    ok "er2 command at $(command -v er2)"
  elif [ -z "${ER2_PYTHON:-}" ]; then
    warn "no er2 command on PATH; trying $py"
  fi
  local v; v="$("$py" -c 'import er2; print(er2.__version__)' 2>/dev/null)"
  if [ -z "$v" ]; then
    bad "$py cannot import er2 — install ER2 (https://github.com/MathOpenTools/ER2):"
    echo "        uv tool install er2"
    echo
    echo "        If ER2 is installed in another environment, put"
    echo "        this in your document:"
    echo "            er2:"
    echo "              python: /path/to/python"
    MISSING=$((MISSING+1)); return
  fi
  ok "er2 $v in $py"

  # A working ER2 must actually evaluate ER2: ^ is a power, / is exact.
  local answer
  # compile_er2 makes / exact (ER2 >= 0.8, its D22); before, preparse
  # did
  answer="$("$py" - 2>&1 <<'PY' | tr -d '[:space:]'
import er2
from er2 import prelude
try:
    from er2.preparser import compile_er2
    code = compile_er2(er2.preparse("2^10 + 1/2"), "<check>", "eval")
except ImportError:
    code = er2.preparse("2^10 + 1/2")
print(eval(code, prelude.namespace()))
PY
)"
  if [ "$answer" = "2049/2" ]; then
    ok "ER2 evaluates 2^10 + 1/2 exactly"
  else
    bad "ER2 did not evaluate 2^10 + 1/2 as expected" \
      "(got: ${answer:-<nothing>})"
    MISSING=$((MISSING+1))
  fi

  if "$py" -c 'import matplotlib' 2>/dev/null; then
    ok "matplotlib is available for figures"
  else
    warn "matplotlib is not installed in that environment; figures need it"
  fi
}

check_extension() {
  # `quarto add` puts it in _extensions/<owner>/er2; a copy by hand,
  # in _extensions/er2
  if compgen -G "_extensions/er2/er2.js" >/dev/null ||
     compgen -G "_extensions/*/er2/er2.js" >/dev/null; then
    ok "the er2 engine is installed in this project"
  else
    warn "the er2 engine is not installed in this project yet"
  fi
}

# The version in an _extension.yml, or nothing if there is no such file.
ext_version() { sed -n 's/^version: *//p' "$1" 2>/dev/null; }

# The versions in use: the engine for every folder and the one of the
# project in the current folder, if any; ER2 and Quarto.
show_versions() {
  local share all v f
  share=$(quarto --paths 2>/dev/null | tail -n 1)
  all="$share/extension-subtrees/er2-engine/_extensions/er2/_extension.yml"
  v=$(ext_version "$all")
  echo "ER2-ENGINE  ${v:-not installed} (every folder)"
  for f in _extensions/er2/_extension.yml _extensions/*/er2/_extension.yml; do
    [ -f "$f" ] && echo "ER2-ENGINE  $(ext_version "$f") (this folder)"
  done
  v=$("$(er2_python)" -c 'import er2; print(er2.__version__)' 2>/dev/null)
  echo "ER2         ${v:-not installed}"
  v=$(quarto --version 2>/dev/null)
  echo "Quarto      ${v:-not installed}"
}

# Install for every document, in any folder: the extension from
# `quarto add`, copied into Quarto's share/extension-subtrees by
# tools/global-engine.sh (see that script for how and why), then a
# test render in an empty folder.
GTMP=""
cleanup() { if [ -n "$GTMP" ]; then rm -rf "${GTMP:?}"; fi; }
install_global() {
  local tmp ext here script out
  tmp=$(mktemp -d)
  GTMP=$tmp
  trap cleanup EXIT
  echo "Downloading $REPO ..."
  (cd "$tmp" && quarto add "$REPO" --no-prompt >/dev/null 2>&1) || {
    bad "quarto add failed"; exit 1; }
  ext=$(dirname "$(find "$tmp/_extensions" -name er2.js | head -1)")
  [ -f "$ext/_extension.yml" ] || { bad "no er2 engine downloaded"; exit 1; }
  here=$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd)
  script="$here/tools/global-engine.sh"
  if [ ! -f "$script" ]; then
    script="$tmp/global-engine.sh"
    curl -fsSL "$RAW/tools/global-engine.sh" -o "$script" || {
      bad "could not download tools/global-engine.sh"; exit 1; }
  fi
  echo "Installing the engine for every folder (needs root) ..."
  $SUDO bash "$script" install "$ext" || { bad "install failed"; exit 1; }
  mkdir -p "$tmp/check"
  # shellcheck disable=SC2016  # the backticks are a literal code fence
  printf -- '---\nengine: er2\n---\n\n```{er2}\n2^10\n```\n' \
    >"$tmp/check/check.qmd"
  if (cd "$tmp/check" && quarto render check.qmd --to html --quiet \
      >/dev/null 2>&1) && out=$(grep -c '>1024<' "$tmp/check/check.html") &&
     [ "$out" -gt 0 ]; then
    echo
    ok "installed ER2-ENGINE $(ext_version "$ext/_extension.yml"):" \
      "engine: er2 now works in any folder"
    echo "  (to undo: sudo /usr/local/share/quarto-engines/global-engine.sh" \
      "remove er2)"
  else
    bad "installed, but a test document in an empty folder did not render"
    exit 1
  fi
}

# RStudio runs a chunk (Run, Run All) without Quarto, through knitr.
# The er2addin R package (tools/rstudio/er2addin) gives it an er2
# engine with one ER2 session, so state carries from chunk to chunk,
# and the "Insert ER2 chunk" addin; a hook in ~/.Rprofile registers
# the engine whenever knitr loads.
RPROFILE_BEGIN="# >>> er2addin (ER2-ENGINE install.sh) >>>"
install_rstudio() {
  if ! command -v Rscript >/dev/null 2>&1; then
    warn "R is not installed: nothing to set up for RStudio"
    return 0
  fi
  local here pkg rtmp lib profile
  here=$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" 2>/dev/null && pwd)
  pkg="$here/tools/rstudio/er2addin"
  rtmp=$(mktemp -d)
  if [ ! -f "$pkg/DESCRIPTION" ]; then
    curl -fsSL "https://codeload.github.com/$REPO/tar.gz/main" |
      tar -xz -C "$rtmp" --strip-components=3 \
        "${REPO#*/}-main/tools/rstudio/er2addin" || {
      bad "could not download the RStudio package"
      rm -rf "${rtmp:?}"
      return 1
    }
    pkg="$rtmp/er2addin"
  fi
  echo "Installing the RStudio package (er2 chunks, Run and Run All) ..."
  # shellcheck disable=SC2016  # R code, not shell
  lib=$(Rscript -e 'l <- Sys.getenv("R_LIBS_USER")
    dir.create(l, recursive = TRUE, showWarnings = FALSE)
    need <- c("jsonlite", "processx", "rstudioapi", "knitr")
    need <- need[!vapply(need, requireNamespace, NA, quietly = TRUE)]
    if (length(need)) install.packages(need, lib = l,
      repos = "https://cloud.r-project.org", quiet = TRUE)
    cat(l)' 2>/dev/null)
  if [ -z "$lib" ] || ! R CMD INSTALL -l "$lib" "$pkg" >/dev/null 2>&1; then
    bad "could not install the R package er2addin"
    rm -rf "${rtmp:?}"
    return 1
  fi
  rm -rf "${rtmp:?}"
  profile="$HOME/.Rprofile"
  if ! grep -qF "$RPROFILE_BEGIN" "$profile" 2>/dev/null; then
    cat >>"$profile" <<EOT

$RPROFILE_BEGIN
# er2 chunks run in one ER2 session in RStudio (Run, Run All) and knitr
setHook(packageEvent("knitr", "onLoad"), function(...) {
  if (requireNamespace("er2addin", quietly = TRUE)) {
    er2addin::register_er2_engine()
  }
})
# <<< er2addin <<<
EOT
  fi
  # shellcheck disable=SC2016  # R code, not shell
  if [ "$(Rscript -e 'invisible(loadNamespace("knitr"))
      cat(is.function(knitr::knit_engines$get("er2")))' 2>/dev/null)" = TRUE ]
  then
    ok "RStudio: er2 chunks run with Run and Run All (restart RStudio)"
  else
    bad "RStudio: the er2 knitr engine is not registered"
    return 1
  fi
}

if [ "${1:-}" = "--version" ]; then
  show_versions
  exit
fi

echo "ER2-ENGINE — checking prerequisites"
echo
check_quarto
check_er2
[ "${1:-}" = "--check" ] && check_extension
echo

if [ "${1:-}" = "--check" ]; then
  if [ "$MISSING" -eq 0 ]; then echo "Everything needed is present."; exit 0
  else echo "$MISSING requirement(s) missing."; exit 1; fi
fi

if [ "$MISSING" -ne 0 ] && [ "${1:-}" != "--no-check" ]; then
  echo "Not installing: $MISSING requirement(s) missing" \
    "(use --no-check to override)."
  exit 1
fi

if [ "${1:-}" = "--global" ]; then
  install_global
  install_rstudio
  exit
fi
if [ "${1:-}" = "--rstudio" ]; then
  install_rstudio
  exit
fi

echo "Installing $REPO into $(pwd) ..."
if quarto add "$REPO" --no-prompt; then
  echo
  ok "installed"
  cat <<'EOT'

Use it by setting the engine in a document's front matter:

    ---
    title: "My document"
    engine: er2
    ---

    ```{er2}
    sym x
    factor(x^2 - 1), phi(2^61 - 1), 1/3
    ```

Then: quarto render my-document.qmd
EOT
else
  echo
  bad "quarto add failed"
  exit 1
fi
