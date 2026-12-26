library(testthat)

library(lavaan)

test_that("Models with equality constraints", {

# Adapted from https://lavaan.ugent.be/tutorial/syntax2.html

data(HolzingerSwineford1939)
model <-
"
visual  =~ x1 + v2*x2 + v2*x3
textual =~ x4 + x5 + x6
speed   =~ x7 + x8 + x9
"

system.time(fit <- cfa(model = model,
                       data = HolzingerSwineford1939,
                       se = "boot",
                       bootstrap = 50,
                       iseed = 1234))
ci_boot <- standardizedSolution_boot(fit,
                                     boot_pvalue_min_size = 50)

fit2 <- cfa(model = model,
            data = HolzingerSwineford1939,
            se = "none")
boot_ci_test <- bootstrapLavaan(fit2, R = 50,
                                FUN = get_std,
                                iseed = 1234)
bl_est <- bootstrapLavaan(fit2, R = 50,
                                FUN = coef,
                                iseed = 1234)
fit_bl_est <- fit
fit_bl_est@boot$coef <- bl_est
ci_boot_bl_est <- standardizedSolution_boot(fit_bl_est,
                                            boot_pvalue_min_size = 50)

# Cannot compare with get_std results because, even with same seed,
# bootstrapLavaan and se="boot" does not result in the same set
# of bootstrap samples.

expect_equal(
  attr(ci_boot_bl_est, "boot_est_std"),
  boot_ci_test,
  ignore_attr = TRUE
)

})

test_that("std_names handles dropped parameterTable rows without mismatch", {
  set.seed(1234)
  n <- 200
  x <- rnorm(n)
  m <- 0.3 * x + rnorm(n)
  y <- 0.3 * m + 0.2 * x + rnorm(n)
  dat <- data.frame(x, m, y)

  mod_eq_def <- "
    m ~ a*x
    y ~ b*m + cp*x
    a == b
    ab := a*b
  "
  fit_eq <- suppressWarnings(sem(model = mod_eq_def,
                                 data = dat,
                                 se = "boot",
                                 bootstrap = 20,
                                 iseed = 1234))
  fit_stored <- store_boot(fit_eq, type = "std.all")
  ci_boot <- suppressWarnings(
    standardizedSolution_boot(fit_stored,
                              type = "std.all",
                              boot_pvalue_min_size = 20)
  )

  boot_mat <- attr(ci_boot, "boot_est_std")
  expect_identical(ncol(boot_mat), nrow(ci_boot))
  expect_identical(colnames(fit_stored@external$sbt_boot_std),
                   colnames(boot_mat))
  expect_true("ab" %in% colnames(boot_mat))

  mod_2l_eq <- "
    level: 1
      fw =~ y1 + l2*y2 + l3*y3
      fw ~ x1 + x2 + x3
    level: 2
      fb =~ y1 + y2 + y3
      fb ~ w1 + w2
    l2 == l3
    diff := l2 - l3
  "
  fit_2l <- sem(model = mod_2l_eq,
                data = Demo.twolevel,
                cluster = "cluster")
  std_2l <- standardizedSolution(fit_2l, se = FALSE)
  nms_2l <- semboottools:::std_names(fit_2l)
  expect_identical(length(nms_2l), nrow(std_2l))
  expect_true(all(c("fb=~y1.l2", "y1~~y1.l2", "diff") %in% nms_2l))

  mod_efa <- 'efa("efa")*f1 + efa("efa")*f2 =~ x1 + x2 + x3 + x4 + x5 + x6'
  fit_efa <- sem(model = mod_efa, data = HolzingerSwineford1939)
  std_efa_lv <- standardizedSolution(fit_efa, type = "std.lv", se = FALSE)
  nms_efa_lv <- semboottools:::std_names(fit_efa, type = "std.lv")
  expect_identical(length(nms_efa_lv), nrow(std_efa_lv))
})

