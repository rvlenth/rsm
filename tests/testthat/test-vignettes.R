find_pkg_root <- function(start = testthat::test_path()) {
    cur <- normalizePath(start, winslash = "/", mustWork = FALSE)
    repeat {
        if (file.exists(file.path(cur, "DESCRIPTION")) &&
            dir.exists(file.path(cur, "vignettes")) &&
            dir.exists(file.path(cur, "man"))) {
            return(cur)
        }
        parent <- dirname(cur)
        if (identical(parent, cur)) {
            return(NULL)
        }
        cur <- parent
    }
}

extract_vignette_calls <- function(text) {
    matches <- gregexpr('vignette\\("([^"]+)"', text, perl = TRUE)
    raw <- regmatches(text, matches)[[1]]
    sub('^vignette\\("([^"]+)"$', "\\1", raw, perl = TRUE)
}

test_that("documented vignette() calls resolve to existing package vignettes", {
    pkg_root <- find_pkg_root()
    if (!is.null(pkg_root)) {
        vig_names <- tools::pkgVignettes(dir = pkg_root)$names
        rd_files <- list.files(file.path(pkg_root, "man"), pattern = "\\.Rd$", full.names = TRUE)
        doc_files <- c(rd_files, file.path(pkg_root, "README.md"))
        doc_files <- doc_files[file.exists(doc_files)]
        for (f in doc_files) {
            txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
            refs <- extract_vignette_calls(txt)
            for (ref in refs) {
                expect_true(
                    ref %in% vig_names,
                    info = sprintf("%s references vignette(\"%s\")", basename(f), ref)
                )
            }
        }
    } else {
        doc_dir <- system.file("doc", package = "rsm")
        expect_true(nzchar(doc_dir))
        vig_names <- vignette(package = "rsm")$results[, "Item"]
        expect_true("plots" %in% vig_names)
        for (rd_name in names(tools::Rd_db("rsm"))) {
            rd_txt <- paste(as.character(tools::Rd_db("rsm")[[rd_name]]), collapse = "")
            for (ref in extract_vignette_calls(rd_txt)) {
                res <- vignette(ref, package = "rsm")
                expect_s3_class(res, "vignette")
            }
        }
    }
})

test_that("cross-vignette links target existing HTML vignettes without dead LaTeX hrefs", {
    pkg_root <- find_pkg_root()
    if (!is.null(pkg_root)) {
        vig_names <- tools::pkgVignettes(dir = pkg_root)$names
        expected_html <- paste0(vig_names, ".html")
        rmd_files <- list.files(file.path(pkg_root, "vignettes"), pattern = "\\.[Rr]md$", full.names = TRUE)
        for (f in rmd_files) {
            txt <- paste(readLines(f, warn = FALSE), collapse = "\n")
            expect_false(
                grepl("\\\\href\\{[^}]*\\.pdf\\}", txt, perl = TRUE),
                info = sprintf("%s contains raw LaTeX PDF \\href", basename(f))
            )
            html_links <- regmatches(txt, gregexpr("\\]\\(([A-Za-z0-9_-]+\\.html)\\)", txt, perl = TRUE))[[1]]
            for (lnk in html_links) {
                target <- sub("^\\]\\(([^)]+)\\)$", "\\1", lnk, perl = TRUE)
                expect_true(
                    target %in% expected_html,
                    info = sprintf("%s links to missing vignette %s", basename(f), target)
                )
            }
        }
        article_txt <- paste(readLines(file.path(pkg_root, "vignettes", "article-JSS.rmd"), warn = FALSE), collapse = "\n")
        expect_true(grepl("\\(plots\\.html\\)", article_txt))
        plots_txt <- paste(readLines(file.path(pkg_root, "vignettes", "plots.rmd"), warn = FALSE), collapse = "\n")
        expect_true(grepl("\\(article-JSS\\.html\\)", plots_txt))
    } else {
        doc_dir <- system.file("doc", package = "rsm")
        expect_true(nzchar(doc_dir))
        article_html <- paste(readLines(file.path(doc_dir, "article-JSS.html"), warn = FALSE), collapse = "\n")
        expect_true(grepl('href="plots\\.html"', article_html))
        plots_html <- paste(readLines(file.path(doc_dir, "plots.html"), warn = FALSE), collapse = "\n")
        expect_true(grepl('href="article-JSS\\.html"', plots_html))
        expect_true(file.exists(file.path(doc_dir, "plots.html")))
        expect_gt(file.size(file.path(doc_dir, "plots.html")), 0)
    }
})
