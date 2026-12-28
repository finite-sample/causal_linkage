library(testthat)
source("../../R/core.R")
source("../../R/graph.R")

test_that("optimization agrees with independent enumeration on random graphs", {
  set.seed(722)
  for (r in 1:40) {
    n <- sample(2:5, 1)
    b <- n + 1L
    g <- matrix(runif(n * b) < .4, n, b)
    g[cbind(1:n, 1:n)] <- TRUE
    outside <- rep(r %% 2 == 0, n)
    w <- rnorm(n)
    y <- runif(b, -1, 2)
    maps <- enumerate_linkages(g, outside)
    values <- apply(maps, 1, function(map) {
      observed <- map > 0
      v <- sum(w[observed] * y[map[observed]])
      c(
        v + sum(pmin(-w[!observed], 2 * w[!observed])),
        v + sum(pmax(-w[!observed], 2 * w[!observed]))
      )
    })
    fit <- linkage_bounds(w, y, g, c(-1, 2), outside)
    expect_equal(fit$lower, min(values[1, ]))
    expect_equal(fit$upper, max(values[2, ]))
  }
})

test_that("outside options and error budgets are substantive constraints", {
  g <- matrix(TRUE, 2, 2)
  full <- linkage_bounds(c(.5, .5), c(0, 10), g)
  expect_equal(c(full$lower, full$upper), c(5, 5))
  partial <- linkage_bounds(c(.5, .5), c(0, 10), g, c(0, 10), c(TRUE, TRUE))
  expect_equal(c(partial$lower, partial$upper), c(0, 10))
  g <- diag(2) == 0
  fixed <- linkage_bounds(c(1, -1), c(0, 10), g)
  repaired <- linkage_bounds(c(1, -1), c(0, 10), g, off_graph_budget = 2)
  expect_equal(fixed$lower, 10)
  expect_equal(repaired$lower, -10)
  expect_error(linkage_bounds(c(1, 1), c(0, 1), g, trusted = 1:2), "feasible")
  expect_equal(linkage_bounds(c(1, -1), c(0, 10), matrix(TRUE, 2, 2),
                 trusted = 2:1, trusted_error_budget = 2
               )$lower, -10)
  expect_error(linkage_bounds(1:2, c(0, 1), matrix(FALSE, 2, 2)), "feasible")
})

test_that("unsupported assignment supports fail explicitly", {
  expect_error(
    sharp_null_p(1:4, c(1, 1, 0, 0), matrix(c(0, 0, 1, 1), 1)),
    "Invalid assignment support"
  )
  a <- assignments(4, 2)
  expect_error(sharp_null_p(1:4, a[1, ], rbind(a, a[1, ])), "Invalid assignment support")
})

test_that("bounds reject malformed counts and logical donor indices", {
  graph <- matrix(TRUE, 2, 2)
  bounds <- function(...) linkage_bounds(c(1, -1), c(0, 10), graph, ...)
  for (k in list(.5, -1, 3, NA, Inf, c(1, 2), TRUE, "1")) {
    expect_error(bounds(off_graph_budget = k), "integer counts")
    expect_error(bounds(trusted = 1:2, trusted_error_budget = k), "integer counts")
  }
  expect_error(bounds(cardinality = c(0, 1e20)), "Invalid constraints")
  expect_error(bounds(trusted = c(TRUE, NA)), "Invalid trusted")
  expect_equal(bounds(trusted = c(NA, NA)), bounds())
  expect_error(sharp_null_p(1:3, c(1, 0)), "Invalid outcomes")
})

test_that("partial linkage witnesses meet both budgets and attain signed bounds", {
  g <- diag(3) == 1
  y <- c(0, 2, 7)
  w <- c(-2, 1, 3)
  trusted <- c(1, NA, 0)
  fit <- linkage_bounds(w, y, g, c(-1, 8), c(TRUE, FALSE, TRUE), c(1, 2),
                        off_graph_budget = 1, trusted = trusted, trusted_error_budget = 1)
  maps <- as.matrix(expand.grid(0:3, 1:3, 0:3))
  valid <- function(p) {
    matched <- p > 0
    matched[2] && sum(matched) <= 2 && !anyDuplicated(p[matched]) &&
      sum(p[matched] != which(matched)) <= 1 && sum(p != trusted, na.rm = TRUE) <= 1
  }
  maps <- maps[apply(maps, 1, valid), , drop = FALSE]
  values <- function(p) {
    v <- w * c(NA, y)[1 + p]
    outside <- w[p == 0]
    sum(v, na.rm = TRUE) + c(sum(pmin(-outside, 8 * outside)), sum(pmax(-outside, 8 * outside)))
  }
  endpoints <- apply(maps, 1, values)
  expect_true(valid(fit$lower_map) && valid(fit$upper_map))
  expect_equal(c(fit$lower, fit$upper), range(endpoints))
  expect_equal(values(fit$lower_map)[1], fit$lower)
  expect_equal(values(fit$upper_map)[2], fit$upper)
})
