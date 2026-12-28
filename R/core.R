# All core routines use a fixed anchor population. Zero denotes no counterpart.
check_assignment <- function(z, min_arm = 1L) {
  if (!is.numeric(z) || anyNA(z) || !all(z %in% 0:1) ||
        min(sum(z), sum(1 - z)) < min_arm) {
    stop("Assignment must be binary with sufficiently populated arms")
  }
  invisible(TRUE)
}
contrast <- function(y, z) {
  check_assignment(z)
  if (length(y) != length(z) || any(!is.finite(y))) stop("Invalid outcomes")
  # Shift toward zero without expanding the range of mixed-sign outcomes.
  baseline <- if (min(y) > 0) min(y) else if (max(y) < 0) max(y) else 0
  y <- y - baseline
  mean(y[z == 1]) - mean(y[z == 0])
}
contrast_weights <- function(z) {
  check_assignment(z)
  z / sum(z) - (1 - z) / sum(1 - z)
}
assignments <- function(n, m, limit = 100000L) {
  if (m < 1 || m >= n || lchoose(n, m) > log(limit)) {
    stop("Invalid or excessive assignment support")
  }
  a <- combn(n, m)
  out <- matrix(0, nrow = ncol(a), ncol = n)
  for (i in seq_len(ncol(a))) out[i, a[, i]] <- 1
  out
}

# Tail comparisons depend on outcome units, independently of solver feasibility.
in_absolute_tail <- function(stats, observed, y) {
  spread <- max(abs(y - mean(y)))
  roundoff <- 100 * .Machine$double.eps * spread
  stats >= observed - max(1e-12 * observed, roundoff)
}

# A common decimal grid is usable only if every value round-trips and even
# the sum of absolute numerator terms fits the exact integer range of doubles.
contrast_ticks <- function(y) {
  n <- length(y)
  for (scale in 10^(0:15)) {
    ticks <- round(y * scale)
    if (max(abs(ticks)) > 2^53 / n^2) break
    if (all(ticks / scale == y)) return(list(values = ticks, scale = scale))
  }
  NULL
}
