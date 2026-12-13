# Predicting Gaming Laptop Prices and GPU Tiers

**STAT5539 · Data Analysis · Project II** &nbsp; | &nbsp; Sultan Qaboos University · Fall 2026

**Project team** &nbsp; Nasser Al Badaai and Salim Al Mazroui

A retailer listed an Asus ROG Strix SCAR 18 for **OMR 3,233**. When we held it out of training, linear regression predicted **OMR 10,018** and a regression tree predicted **OMR 2,041**. It was the only laptop in our sample with 8 TB of storage. How much should one unusual laptop influence the choice of model?

We used 340 listings to answer two questions a buyer might ask. How much should a laptop with these specifications cost? Which graphics card tier can I expect at a given price?

[Run the Shiny app](#run-the-shiny-app) · [Reproduce the report](#reproduce-the-report) · [View the model code](GamingLaptopExplorer/models.R)

## 1. How well can specifications predict price?

We fitted a multiple linear regression and a regression tree to the natural log of price. Both used the same ten predictors and the same ten validation folds. Each round trained on 306 listings and tested on 34. We converted the predictions back to Omani rials before scoring them.

| Model | Mean absolute error (OMR) | Root mean squared error (OMR) | Predictive R² |
| :--- | ---: | ---: | ---: |
| Multiple linear regression | 128.1 | 405.8 | 0.294 |
| Regression tree | 126.8 | 210.1 | 0.811 |

**The tree had the lower overall error.** Average absolute errors differed by just OMR 1.3. Root mean squared error (RMSE) gave the large miss on the 8 TB Asus much more weight. When we omitted that one prediction from scoring, regression had the lower RMSE, at OMR 171.3 versus OMR 200.2 for the tree. We kept the listing in the main results.

- **Linear regression.** Each additional GB of dedicated GPU memory was associated with a 4.73% higher price, holding the other modelled features constant (95% CI 3.76%–5.71%).
- **Regression tree.** The first split separated laptops with less than 7 GB of dedicated GPU memory from the rest. Seven splits using GPU memory, screen resolution and brand formed eight price groups.

## 2. Which GPU tier is most likely at a given price?

We used ordinal logistic regression to estimate the probabilities of three ordered graphics card tiers from a single listing price. At **OMR 800**, the model estimated a **38%** chance of Entry, **52%** of Mid and **10%** of High.

Across the ten validation folds, the model classified **286 of 340 listings correctly (84.1%)**. Always predicting Entry would have classified 229 correctly (67.4%).

| Actual GPU tier | Correctly classified | Recall |
| :--- | ---: | ---: |
| Entry | 214 of 229 | 93.4% |
| Mid | 23 of 53 | 43.4% |
| High | 49 of 58 | 84.5% |

The model classified 25 of the 53 Mid laptops as Entry. For a buyer looking for a mid-range GPU, the listing price alone leaves considerable uncertainty. Check the exact GPU model before comparing offers.

## Dataset and preparation

We used [Gaming laptop dataset for data cleaning](https://www.kaggle.com/datasets/adityayelmar11/gaming-laptop-dataset-for-data-cleaning) by **adityayelmar11** on Kaggle. The source contains 346 Indian online listings and 11 fields.

- We converted prices at the project’s fixed rate of INR 247.46 per OMR. We checked storage units against model names and filled missing hardware details using matching models and specifications.
- We excluded the single Qualcomm listing and five listings with incomplete specifications, leaving 340 for modelling.
- The price models used CPU tier, thread count, RAM capacity, DDR5 status, storage, GPU memory, GPU series, screen size, resolution and brand. We excluded the website’s composite specification score to avoid counting the same hardware information twice.
- We assigned RTX x060 cards and the Radeon RX 6700S to Mid, RTX x070 through x090 families to High, and the remaining cards to Entry.

## Run the Shiny app

The [Gaming Laptop Explorer](GamingLaptopExplorer/app.R) includes the [prepared data and fold assignments](GamingLaptopExplorer/data/laptops.csv). You can run it without downloading the raw CSV. From the repository root, run these commands in R.

```r
install.packages(c("shiny", "MASS", "rpart"))
shiny::runApp("GamingLaptopExplorer")
```

![The Gaming Laptop Explorer estimates OMR 615 with linear regression and OMR 722 with a regression tree for the default Lenovo configuration.](laptop-explorer.png)

Try the default Lenovo configuration in **Predict price**. Regression estimates OMR 615 and the tree estimates OMR 722. In **Explore a budget**, change the price from OMR 600 to OMR 800. In **Model validation**, select fold 5 to see the effect of the 8 TB Asus.

## Reproduce the report

1. Install R and Quarto. Install the report packages once in the R console.

   ```r
   install.packages(c("tidyverse", "knitr", "rmarkdown", "rpart", "rpart.plot",
                      "MASS", "brant", "nnet"))
   ```

2. Download the [raw dataset](https://www.kaggle.com/datasets/adityayelmar11/gaming-laptop-dataset-for-data-cleaning) and place `Gaming_laptop_uncleaned.csv` beside [Project2_GamingLaptops_final.qmd](Project2_GamingLaptops_final.qmd).
3. Open the Quarto file in RStudio and select **Render**, or run the following command in a terminal from the repository root.

   ```sh
   quarto render Project2_GamingLaptops_final.qmd --to html
   ```

4. Open `Project2_GamingLaptops_final.html` for the cleaning steps, model diagnostics, validation results and worked examples.

## Limitations

- The listings describe one Indian market snapshot. Converting prices to OMR does not account for Omani shipping costs, taxes or retailer margins.
- We selected the tree’s complexity parameter (CP = 0.01) using all 340 listings before validation. Reusing that setting across folds may make the tree’s performance look optimistic.
- Rare configurations can lead to large extrapolation errors. The regression residuals also showed departures from normality, so the confidence intervals are approximate.
- Exponentiating a predicted mean log price gives a geometric mean. The hardware associations describe these listings and cannot establish what an individual upgrade would cost.
