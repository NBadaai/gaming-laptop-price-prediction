# Each row is one complete listing from the project's Quarto cleaning pipeline.
laptops <- read.csv("data/laptops.csv", stringsAsFactors = FALSE, fileEncoding = "UTF-8")
tiers <- c("Entry", "Mid", "High")
laptops$gpu_level <- ordered(laptops$gpu_level, levels = tiers)
laptops$cpu_tier <- factor(laptops$cpu_tier, levels = tiers)
laptops$gpu_series <- factor(laptops$gpu_series, levels = c("Older", "RTX 40", "RTX 50"))
laptops$ddr5 <- factor(laptops$ddr5, levels = c("No", "Yes"))
laptops$brand <- relevel(factor(laptops$brand), ref = "Lenovo")

price_formula <- log_price ~ threads + ram_gb + storage_gb + gpu_memory_gb +
  resolution_mp + screen_inches + ddr5 + cpu_tier + gpu_series + brand
linear_fit <- lm(price_formula, data = laptops)
# The project selected CP = 0.01. No further tuning is needed for app predictions.
tree_fit <- rpart::rpart(price_formula, data = laptops, method = "anova",
                        control = rpart::rpart.control(cp = 0.01, xval = 0))
tier_fit <- MASS::polr(gpu_level ~ log_price, data = laptops, Hess = TRUE)

tier_probs <- function(price) {
  predict(tier_fit, newdata = data.frame(log_price = log(price)), type = "probs")
}

# The ten fixed groups reproduce the project's held-out scores. Fitting each
# fold once at app startup lets all sessions explore the same validation run.
validate_fold <- function(i) {
  held_out <- laptops$fold == i
  train <- laptops[!held_out, ]
  test <- laptops[held_out, ]
  lm_i <- lm(price_formula, data = train)
  tree_i <- rpart::rpart(price_formula, data = train, method = "anova",
                         control = rpart::rpart.control(cp = 0.01, xval = 0))
  tier_i <- MASS::polr(gpu_level ~ log_price, data = train)
  data.frame(fold = i, actual = test$price_omr,
             regression = exp(predict(lm_i, test)), tree = exp(predict(tree_i, test)),
             actual_tier = test$gpu_level, predicted_tier = predict(tier_i, test))
}
held_out <- do.call(rbind, lapply(sort(unique(laptops$fold)), validate_fold))

price_scores <- function(x) {
  score <- function(p) {
    error <- p - x$actual
    c(MAE = mean(abs(error)), RMSE = sqrt(mean(error^2)),
      R2 = 1 - sum(error^2) / sum((x$actual - mean(x$actual))^2))
  }
  rbind(Regression = score(x$regression), Tree = score(x$tree))
}

feature_names <- c(gpu_memory_gb = "GPU memory", resolution_mp = "Resolution",
                   brand = "Brand", gpu_series = "GPU series", storage_gb = "Storage",
                   cpu_tier = "CPU tier", threads = "CPU threads", ram_gb = "RAM",
                   screen_inches = "Screen size", ddr5 = "DDR5")
importance <- tree_fit$variable.importance
split_counts <- table(factor(tree_fit$frame$var, levels = names(importance)))
importance_table <- data.frame(Variable = unname(feature_names[names(importance)]),
                               Splits = as.integer(split_counts),
                               Importance = round(unname(importance), 2))

# Each fitted leaf has a distinct log-price prediction in this project. Use it
# to locate the terminal node and retrieve its actual rules from rpart.
leaves <- tree_fit$frame[tree_fit$frame$var == "<leaf>", ]
stopifnot(!anyDuplicated(leaves$yval))
leaf_path <- function(log_price) {
  i <- match(as.numeric(log_price), leaves$yval)
  node <- as.integer(rownames(leaves)[i])
  path <- rpart::path.rpart(tree_fit, nodes = node, print.it = FALSE)[[1]][-1]
  path <- sub("gpu_memory_gb", "GPU memory (GB)", path, fixed = TRUE)
  path <- sub("resolution_mp", "Resolution (MP)", path, fixed = TRUE)
  path <- sub(">= *", " at least ", path)
  path <- sub("< *", " below ", path)
  path <- sub("brand=", "Brand in ", path, fixed = TRUE)
  list(n = leaves$n[i], rules = gsub(",", ", ", path, fixed = TRUE))
}
