# SPDX-License-Identifier: MIT
# Organization: MathOpenTools
# Copyright (c) 2026 Enrique Pérez Herrero

# One ER2 session per R session: the runner of the Quarto engine in
# --serve mode, reading a job per line. RStudio runs one chunk at a
# time (Run, Run All), so the state of earlier chunks must survive.
.er2 <- new.env(parent = emptyenv())

#' The knitr engine for er2 chunks
#'
#' Runs an er2 chunk in a persistent ER2 session, so names defined in
#' one chunk are there in the next, as when Quarto renders the
#' document. RStudio uses it for Run and Run All on er2 chunks;
#' knitr (R Markdown) uses it when rendering. Registered by
#' [register_er2_engine()].
#'
#' The Python that runs ER2 is the option `er2.python`, else the
#' environment variable `ER2_PYTHON`, else the Python of the `er2`
#' command, else `python3`.
#' @param options knitr chunk options; `options$code` is the code.
#' @return The chunk's output: text, and figures as image paths.
#' @examples
#' if (interactive()) {
#'   register_er2_engine()
#' }
#' @export
eng_er2 <- function(options) {
  code <- paste(options$code, collapse = "\n")
  knitting <- isTRUE(getOption("knitr.in.progress"))
  if (!isTRUE(options$eval)) {
    return(if (knitting) knitr::engine_output(options, code, "") else "")
  }
  figdir <- if (knitting) {
    dirname(knitr::fig_path("", options, number = 1))
  } else {
    tempfile("er2-figures-")
  }
  stem <- paste0("er2-", if (is.null(options$label)) "chunk" else options$label)
  item <- list(
    kind = "cell", code = code,
    figures = list(format = "png", dir = figdir, stem = stem)
  )
  result <- er2_job(list(item))[[1]]
  text <- character()
  figures <- character()
  failed <- NULL
  for (out in result$outputs) {
    if (out$type == "stream") {
      text <- c(text, out$text)
    } else if (out$type == "display") {
      text <- c(text, paste0(out$data[["text/plain"]], "\n"))
    } else if (out$type == "figure") {
      figures <- c(figures, file.path(figdir, out$name))
    } else if (out$type == "error") {
      failed <- out$traceback
      text <- c(text, out$traceback)
    }
  }
  text <- sub("\n$", "", paste(text, collapse = ""))
  if (knitting) {
    if (!is.null(failed) && !isTRUE(options$error)) {
      stop("ER2 error in chunk '", options$label, "':\n", failed, call. = FALSE)
    }
    out <- list(text)
    if (length(figures)) out <- c(out, list(knitr::include_graphics(figures)))
    return(knitr::engine_output(options, out = out))
  }
  # RStudio's notebook: text as is, figures as knit_image_paths.
  if (!length(figures)) {
    return(text)
  }
  list(text, structure(figures, class = c("knit_image_paths", "knit_asis")))
}

#' Register the er2 knitr engine
#'
#' Makes er2 chunks run in a persistent ER2 session (see [eng_er2()]).
#' The package registers it when it is loaded after knitr; to have it in
#' every RStudio session, add this line to `~/.Rprofile`:
#'
#' `setHook(packageEvent("knitr", "onLoad"), function(...) er2addin::register_er2_engine())`
#' @return Nothing; called for its effect on knitr's engines.
#' @examples
#' if (requireNamespace("knitr", quietly = TRUE)) {
#'   register_er2_engine()
#' }
#' @export
register_er2_engine <- function() {
  knitr::knit_engines$set(er2 = eng_er2)
  invisible()
}

#' Restart the ER2 session
#'
#' Ends the ER2 session that er2 chunks run in; the next chunk starts a
#' new, empty one (in the current working directory).
#' @return Nothing.
#' @examples
#' er2_restart()
#' @export
er2_restart <- function() {
  if (!is.null(.er2$proc) && .er2$proc$is_alive()) .er2$proc$kill()
  .er2$proc <- NULL
  invisible()
}

er2_python <- function() {
  python <- getOption("er2.python", Sys.getenv("ER2_PYTHON"))
  if (nzchar(python)) {
    return(path.expand(python))
  }
  # RStudio started from the desktop may not have ~/.local/bin on PATH,
  # where uv and pipx put the er2 command.
  commands <- c(Sys.which("er2"), path.expand("~/.local/bin/er2"))
  for (command in commands[nzchar(commands) & file.exists(commands)]) {
    first <- readLines(command, n = 1L, warn = FALSE)
    found <- regmatches(first, regexec("^#!\\s*(/\\S*python\\S*)\\s*$", first))
    if (length(found[[1]]) == 2 && file.exists(found[[1]][2])) {
      return(found[[1]][2])
    }
  }
  if (.Platform$OS.type == "windows") "python" else "python3"
}

er2_session <- function() {
  proc <- .er2$proc
  if (!is.null(proc) && proc$is_alive()) {
    return(proc)
  }
  runner <- system.file("python", "er2_runner.py", package = "er2addin")
  .er2$proc <- processx::process$new(
    er2_python(), c("-u", runner, "--serve"),
    stdin = "|", stdout = "|", stderr = "|", wd = getwd(),
    env = c("current", MPLBACKEND = "Agg", PYTHONIOENCODING = "utf-8")
  )
  .er2$proc
}

er2_job <- function(items) {
  proc <- er2_session()
  job <- jsonlite::toJSON(list(items = items), auto_unbox = TRUE)
  proc$write_input(paste0(job, "\n"))
  errors <- character()
  line <- character()
  tryCatch(
    repeat {
      proc$poll_io(200)
      line <- proc$read_output_lines(n = 1)
      errors <- c(errors, proc$read_error_lines())
      if (length(line)) break
      if (!proc$is_alive()) {
        .er2$proc <- NULL
        stop("The ER2 session ended (", er2_python(), "):\n",
          paste(c(errors, proc$read_all_error_lines()), collapse = "\n"),
          call. = FALSE
        )
      }
    },
    interrupt = function(e) {
      er2_restart()
      stop("Interrupted: the ER2 session was restarted, run the chunks ",
        "again.",
        call. = FALSE
      )
    }
  )
  result <- jsonlite::fromJSON(line, simplifyVector = FALSE)
  if (!is.null(result$fatal)) {
    er2_restart()
    stop(result$fatal, call. = FALSE)
  }
  result$items
}

.onLoad <- function(libname, pkgname) {
  if (isNamespaceLoaded("knitr")) register_er2_engine()
}
