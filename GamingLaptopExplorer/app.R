library(shiny)
source("models.R", local = TRUE)

# Predictions use the same ten input fields, reference groups and transformations
# as the report. The startup fits and validation data are shared across sessions.
omr <- function(x) paste(formatC(x, digits = 0, format = "f", big.mark = ","), "OMR")
pct <- function(x) sprintf("%.1f%%", 100 * x)
min_budget <- ceiling(min(laptops$price_omr))
max_budget <- floor(max(laptops$price_omr))
budget_grid <- sort(unique(c(seq(min_budget, max_budget, length.out = 250), 800)))
curve_probs <- tier_probs(budget_grid)
palette_tier <- c(Entry = "#087c72", Mid = "#b05824", High = "#5657a4")

pick <- function(id, label, choices, selected) {
  selectInput(id, label, choices, selected, selectize = FALSE, width = "100%")
}
observed <- function(column) sort(unique(laptops[[column]]))
card <- function(...) div(class = "panel-card", ...)
detail <- function(title, ...) tags$details(tags$summary(title), ...)
metric <- function(label, value, accent = FALSE) {
  div(class = paste("metric", if (accent) "accent" else ""),
      span(class = "metric-label", label), strong(value))
}
page_heading <- function(title, subtitle) div(class = "heading", h2(title), p(subtitle))
gpu_info <- c(Entry = "Entry includes RTX x050 and integrated cards.",
              Mid = "Mid includes RTX x060 models and the Radeon RX 6700S.",
              High = "High includes RTX x070, x080 and x090 families.")

ui <- fluidPage(
  tags$head(tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
            tags$link(rel = "stylesheet", href = "style.css")),
  title = "Gaming laptop explorer",
  tags$header(div(class = "mast-inner", span(class = "course", "STAT5539  /  DATA ANALYSIS"),
                  h1("Gaming laptop explorer"),
                  p("Explore prices and graphics-card levels across 340 gaming laptop listings."))),
  tags$main(tabsetPanel(id = "view",
    tabPanel("Q1 · Predict price", value = "q1",
      page_heading("What should this laptop cost?", "Adjust the specifications to compare two model estimates in Omani rials."),
      div(class = "layout", card(h3("Laptop specifications"),
        div(class = "fields",
          pick("brand", "Brand", levels(laptops$brand), "Lenovo"),
          pick("cpu_tier", "Processor tier", tiers, "Mid"),
          pick("threads", "CPU threads", observed("threads"), 20),
          pick("ram_gb", "RAM (GB)", observed("ram_gb"), 16),
          pick("ddr5", "Memory type", c("DDR4"="No", "DDR5 family"="Yes"), "Yes"),
          pick("storage_gb", "SSD storage", c("512 GB"=512,"1 TB"=1024,"2 TB"=2048,"4 TB"=4096,"8 TB"=8192), 512),
          pick("gpu_series", "GPU series", levels(laptops$gpu_series), "RTX 40"),
          pick("gpu_memory_gb", "Dedicated GPU memory (GB)", observed("gpu_memory_gb"), 8),
          pick("screen_inches", "Screen size (inches)", observed("screen_inches"), 15.6),
          pick("resolution_mp", "Screen resolution (MP)", observed("resolution_mp"), 2.074)),
        p(class="hint", "2.074 MP corresponds to a 1920 × 1080 screen."),
        actionButton("reset", "Reset to report example")),
        div(class = "stack", card(h3("Estimated price"), uiOutput("prices"),
          p(class = "hint", "Both models predict log price and convert the estimate back to OMR."),
          uiOutput("rare")),
          card(h3("How the tree priced this laptop"),uiOutput("route"),
               if (file.exists("www/price-tree.png")) detail("Show the full fitted tree",
                      tags$img(class = "tree", src = "price-tree.png",
                         alt = "Regression tree. GPU memory supplies the root split at 7 GB. Each leaf shows a price and the number of training laptops."))),
          card(h3("Why can brand beat GPU series at one split?"),
               p("The tree chooses the variable that best separates log prices among the laptops at that node. After earlier splits left 39 laptops, brand separated them into groups priced around 727 and 1,039 OMR."),
               detail("Compare primary splits and importance",
                 p("A surrogate can reproduce a primary split and earn importance credit. These scores are in raw importance units."),
                 tableOutput("importance")))))),
    tabPanel("Q2 · Explore a budget", value = "q2",
      page_heading("Which GPU level can this budget buy?", "Choose a listing price to estimate the chances of Entry, Mid and High graphics."),
      div(class = "layout", card(h3("Listing price"),
        sliderInput("budget", "Budget (OMR)", min = min_budget, max = max_budget,
                    value = 800, step = 1, ticks = FALSE, width = "100%", sep = ","),
        div(class = "preset-row", actionButton("b600", "600 OMR"), actionButton("b800", "800 OMR"),
            actionButton("b1500", "1,500 OMR")),
        p(class = "hint", "The budget represents the price of one listing. Two laptops at the same price can have different GPUs.")),
        div(class = "stack", card(h3("GPU level probabilities"), uiOutput("tier_summary"),
                                   uiOutput("probabilities")),
          card(h3("How the probabilities change with price"),
               p(class = "hint", "Click a price on the chart to explore it. The dotted line marks your selection."),
               plotOutput("curves", height = "265px", click = "chart_click"),
               div(class="legend",lapply(tiers, function(t)
                 span(tags$i(style=paste0("background:",palette_tier[t])), t))))))),
    tabPanel("Model validation", value = "validation",
      page_heading("How well did the models predict?", "Ten-fold cross-validation gives each of the 340 listings one held-out prediction per model."),
      card(div(class="filter-row",div(h3("Explore the folds"),
          p("A fold is a group of 34 laptops. Each round trains on 306 and tests on the remaining 34.")),
          pick("fold", "Show predictions for", c("All 10 folds"="all", setNames(1:10, paste("Fold",1:10))),"all"))),
      div(class="validation-grid",card(h3("Q1 · Price prediction"), tableOutput("scores"),
          p(class = "hint", "MAE is the average absolute error. RMSE gives larger errors more weight. Predictive R² uses held-out prices on the OMR scale."),
          uiOutput("extreme"),
          detail("How the tree was validated",p("The report selected the tree complexity setting (CP = 0.01) using all listings and reused it in each fold. Its scores may be optimistic for the full tuning procedure."))),
        card(h3("Q2 · GPU classification"),uiOutput("accuracy"),tableOutput("confusion"),
             p(class="hint","Rows show actual GPU levels. Columns show predictions. Recall is the share of each actual level identified correctly."))),
      card(h3("What the data cover"),
           p("The project started with 346 listings from one Indian website. It used 340 complete listings for modelling and converted prices to OMR. Local Omani shop prices can differ.")))
  ))
)

server <- function(input, output, session) {
  defaults <- list(brand="Lenovo", cpu_tier="Mid", threads=20, ram_gb=16, ddr5="Yes",
                   storage_gb=512,gpu_series="RTX 40",gpu_memory_gb=8,
                   screen_inches=15.6,resolution_mp=2.074)
  observeEvent(input$reset, {
    for (nm in names(defaults)) updateSelectInput(session, nm, selected = defaults[[nm]])
  })
  config <- reactive({
    numeric_fields <- c("threads","ram_gb","storage_gb","gpu_memory_gb","resolution_mp","screen_inches")
    categorical <- c("brand","cpu_tier","gpu_series","ddr5")
    values <- lapply(c(numeric_fields, categorical), function(nm) req(input[[nm]]))
    names(values) <- c(numeric_fields, categorical)
    for (nm in numeric_fields) values[[nm]] <- as.numeric(values[[nm]])
    for (nm in categorical) values[[nm]] <- factor(values[[nm]], levels=levels(laptops[[nm]]))
    as.data.frame(values)
  })
  estimated <- reactive({
    row <- config()
    c(regression = unname(predict(linear_fit, row)), tree = unname(predict(tree_fit, row)))
  })
  output$prices <- renderUI({
    values <- exp(estimated())
    div(class="metrics", metric("Linear regression", omr(values["regression"]), TRUE),
        metric("Regression tree", omr(values["tree"])))
  })
  output$rare <- renderUI({
    if (config()$storage_gb == 8192)
      div(class="note","Only one training listing had 8 TB of storage. The regression made its largest held-out error on that laptop.")
  })
  output$route <- renderUI({
    leaf <- leaf_path(estimated()["tree"])
    tagList(tags$ol(class="path", lapply(leaf$rules, tags$li)),
            p(class="hint", paste(leaf$n, "training laptops reached this final group.")))
  })
  output$importance <- renderTable(importance_table, digits=2, rownames=FALSE)
  move_budget <- function(value) {
    updateSliderInput(session, "budget", value=max(min_budget, min(max_budget, round(value))))
  }
  observeEvent(input$b600, move_budget(600))
  observeEvent(input$b800, move_budget(800))
  observeEvent(input$b1500, move_budget(1500))
  observeEvent(input$chart_click, move_budget(input$chart_click$x))
  probs <- reactive(tier_probs(req(input$budget)))
  output$tier_summary <- renderUI({
    p <- probs()
    best <- names(which.max(p))
    div(class="tier-result", span(class="metric-label",paste("Most likely at",omr(input$budget))),
        strong(paste(best, "GPU")), span(unname(gpu_info[best])))
  })
  output$probabilities <- renderUI({
    p <- probs()
    lapply(tiers, function(t) div(class="prob-row",
      div(class="prob-label",tags$b(t),span(pct(p[t]))),
      div(class="track",div(style=sprintf("width:%.3f%%;background:%s",100*p[t],palette_tier[t])))))
  })
  output$curves <- renderPlot({
    par(mar=c(3.5,3.7,0.6,0.8),mgp=c(2.1,0.6,0),las=1,fg="#495968",col.axis="#495968")
    matplot(budget_grid,curve_probs[,tiers],type="n",xlab="Listing price (OMR)",
            ylab="",yaxt="n",ylim=c(0,1),xaxs="i",yaxs="i",bty="n")
    at <- seq(0,1,.25)
    abline(h=at,col="#e0e6e8")
    axis(2,at=at,labels=paste0(at*100,"%"),tick=FALSE)
    matlines(budget_grid,curve_probs[,tiers],lty=1,lwd=3,col=palette_tier)
    abline(v=input$budget,lty=3,col="#394963")
    points(rep(input$budget,3),probs()[tiers],pch=21,bg=palette_tier,col="white",cex=1.4)
  }, alt="Estimated Entry, Mid and High probabilities by listing price. The selected price and its probabilities are shown above.")
  eval_rows <- reactive({
    req(input$fold)
    if(input$fold=="all") held_out else held_out[held_out$fold==as.integer(input$fold),]
  })
  output$scores <- renderTable({
    s <- price_scores(eval_rows())
    data.frame(Model=rownames(s), 'MAE (OMR)'=sprintf("%.1f",s[,"MAE"]),
               'RMSE (OMR)'=sprintf("%.1f",s[,"RMSE"]),
               'Predictive R²'=sprintf("%.3f",s[,"R2"]),check.names=FALSE)
  })
  output$extreme <- renderUI({
    if(input$fold %in% c("all","5"))
      p(class="note","Fold 5 contains the 8 TB Asus. Regression predicted 10,018 OMR for its actual price of 3,233 OMR, which pushed up RMSE.")
  })
  cm <- reactive(with(eval_rows(),table(actual_tier,predicted_tier)))
  output$accuracy <- renderUI({
    m <- cm()
    div(class="metrics",metric("Model accuracy",pct(sum(diag(m))/sum(m)),TRUE),
        metric("Always Entry",pct(sum(m["Entry",])/sum(m))))
  })
  output$confusion <- renderTable({
    m <- cm()
    total <- rowSums(m)
    data.frame(Actual=tiers,Entry=as.integer(m[,"Entry"]),Mid=as.integer(m[,"Mid"]),
               High=as.integer(m[,"High"]),Recall=ifelse(total>0,pct(diag(m)/total),"—"))
  }, digits=0)
}
shinyApp(ui, server)
