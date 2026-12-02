## Start of Setup Chunk: Libraries, API, & UI etc 
knitr::opts_chunk$set(echo = TRUE)

# These are the libraries needs to use the api
library(httr)
library(readr)
library(dplyr)
library(tidyverse)
library(jsonlite)

# These libraries are to run shiny
library(shiny)
library(ggplot2)
library(plotly)

#other libraries for our viz
library(leaflet)
library(lubridate)

# making the output file for saving API data locally
output_file <- "nyc_311_complaints.csv"

# grabbing the data from the NYC 311 API
fetch_data <- function(base_url, num_max_records, page_size) {
  record_offset <- 0
  all_data <- list()
  
  repeat {
    if (record_offset >= num_max_records) break  # this makes it stop fetching if we hit the max records
    
    # labeling the query parameters
    query_parameters <- list(
      "$select" = "unique_key,created_date,closed_date,resolution_description,complaint_type,descriptor,vehicle_type,agency,open_data_channel_type,borough,incident_zip,status,due_date,address_type,city,landmark,location_type,latitude,longitude",
      "$where"  = "created_date between '2024-01-01T00:00:00' and '2024-12-31T23:59:59'",
      "$offset" = format(record_offset, scientific = FALSE),  # Avoid scientific notation
      "$limit"  = page_size
    )
    
    # now im making the API request
    response <- GET(base_url, query = query_parameters)
    if (status_code(response) != 200) {
      stop("Failed to fetch data: ", content(response, "text"))
    }
    
    # turn the JSON response into a table
    data <- fromJSON(content(response, "text", encoding="UTF-8"))
    if (length(data) == 0) break  # Stop if no more data
    
    # adjusting the starting point and save the results
    record_offset <- record_offset + page_size
    all_data <- append(all_data, list(data))
    message("Fetched ", record_offset, " records so far...")
  }
  
  return(bind_rows(all_data))
}

# loading the data ie checking if local CSV exists or fetch from API. this is a fail safe
if (file.exists(output_file)) {
  complaints_data <- read.csv(output_file, stringsAsFactors = FALSE)
  message("Loaded existing data from CSV.")
} else {
  complaints_data <- fetch_data(
    base_url = "https://data.cityofnewyork.us/resource/erm2-nwe9.json",
    num_max_records = 50000,  # Max records to fetch
    page_size = 10000         # Batch size
  )
  
  # saving the fetched data to CSV
  write.csv(complaints_data, output_file, row.names = FALSE)
  message("Data saved to ", output_file)
}

# Convert time stamps to proper format
complaints_data <- complaints_data %>%
  mutate(
    created = as.POSIXct(created_date, format = "%Y-%m-%dT%H:%M:%S"),
    closed = as.POSIXct(closed_date, format = "%Y-%m-%dT%H:%M:%S"),
    response_time = as.numeric(difftime(closed, created, units = "days"))
  )

# pivot only datetime columns
tidy_time <- complaints_data %>%
  select(id = unique_key, created, closed) %>%
  pivot_longer(cols = c(created, closed), names_to = "time_metric", values_to = "time_value")

# merge response time back into dataset
tidy_complaints <- tidy_time %>%
  left_join(complaints_data %>% select(id = unique_key, response_time), by = "id")

# displaying first few rows of the processed dataset
head(complaints_data)

#Creating UI
ui <- fluidPage(
  titlePanel("Data Challenge: NYC 311 Complaints Dashboard"),
  h4("Christina Ouch, Mia Chastain, Jayrylle Jaylo"),
  h5(Sys.Date()),
  
  h2("Project Overview"),
  p("As part of the Winter 2025 BIS 412 Advanced Data Visualization course at the University of Washington Bothell, this dashboard analyzes trends in NYC 311 complaints across boroughs, highlighting seasonal and situational trends that impact city services."),
 
  # about tab 
  tabsetPanel(
    tabPanel("About",
             h4("Challenge Information"),
             p("The challenge is to develop an interactive dashboard that analyzes NYC 311 service requests from NYCOpenData. This dashboard's objective is to use historical and real-time data visualizations to give relevant insights to various stakeholders. By showing patterns and trends in service requests, decision-makers may improve response processes, allocate resources more efficiently, and identify problem areas. Stakeholders are city officials, government agencies, community leaders, and residents. The dashboards aim to present exploratory data analysis or narrative-driven insights through visual media."),
             
             h4("Data Biography"),
             p("The dataset used for this challenge is the 311 Service Requests from 2010 to Present dataset provided by NYC OpenData. Updated daily, this comprehensive dataset includes over 39 million rows, each representing a unique service request. Filtered for 2024 only in this dashboard."),
             tags$li(tags$a("Data Source", 
                            href="https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2010-to-Present/erm2-nwe9/about_data", 
                            target="_blank")),
             
             h4("Our Guiding Question"),
             p("How do complaint types in NYC fluctuate across boroughs and vary across the 
                city in 2024, and what seasonal or situational factors might influence these trends?"),
             
             h4("GitHub Repository & Notes"),
             p("There have been no conflicts of interest, biases, or limitations. Find all project related files, commits, and documentation in the team repository:"),
             tags$ul(
               tags$li(tags$a("Team Repository", 
                              href="https://github.com/UWB-Adv-Data-Vis-2025-Wi-A/data-challenge-nyc-311-cmj", 
                              target="_blank")),
               
             )
    ),
    
    # Start of analysis and visualizations   
    tabPanel("Top Complaints",
             fluidRow(
               column(10, plotlyOutput("top_complaints", height = "500px")),
               column(10, htmlOutput("complaint_description"))
             )
    ),
    
    tabPanel("Geographic Trends",
             fluidRow(
               column(12,leafletOutput("map", height = "450px")),
               column(12, htmlOutput("map_description"))
             )
    ),
    
    tabPanel("Heatmap", 
             fluidRow(
               column(10, plotOutput("heatmap", height = "300px"))
             ),
             fluidRow(
               column(10, htmlOutput("heatmap_description"))
             )
    ),
    
    # New Conclusion Tab
    tabPanel("Conclusion",
             fluidRow(
               column(10, htmlOutput("conclusion_text"))
             )
    )
  )
)

# Defining the server function with all output definitions inside
server <- function(input, output) {
  # Start of Jay's Workspace
  
  # This is counting the complaints by type and borough and then is sorting it in descending order
  top_complaints <- complaints_data %>%
    count(complaint_type, sort = TRUE) %>%
    slice_max(n, n = 10)
  
  # This counts complaint type and location type
  complaint_locations <- complaints_data %>%
    count(complaint_type, location_type) %>%
    filter(complaint_type %in% top_complaints$complaint_type)
  
  # This merges location counts into the top complaints
  top_complaints <- left_join(top_complaints, complaint_locations, by = "complaint_type") %>%
    mutate(hover_text = paste("Location Type:", location_type, "<br>Complaints:", n.y))  # Tooltip now shows location type
  
  # This is making the bar chart with ggplot2
  output$top_complaints <- renderPlotly({
    g <- ggplot(data = top_complaints) +
      geom_col(aes(x = reorder(complaint_type, n.x), y = n.x, fill = complaint_type, text = hover_text)) +
      ggtitle("Top 10 NYC 311 Complaints") +
      labs(x = "Complaint Type", y = "Number of Complaints") +
      coord_flip() +
      theme(legend.position = "none")
    
    ggplotly(g, tooltip = "text")  # Render ggplotly for interactivity
  })
  
  output$complaint_description <- renderUI({
    HTML("
      <h3>Understanding NYC’s Most Common Complaints</h3>
      <p>NYC residents rely on the 311 system to report a wide range of issues, and in 2024, some key complaint types stood out. Heat/hot water problems were the most reported issue, with 7,880 complaints coming from residential buildings. This highlights a persistent challenge, especially in older apartment buildings during the colder months.</p>
      <p>Illegal parking follows closely, with 7,777 complaints related to street and sidewalk violations. Given NYC’s limited parking spaces and high vehicle density, this remains a major frustration for residents. Noise complaints, particularly from residential areas, are also a big concern (4,280 reports), likely tied to construction, nightlife, or increased home activity.</p>
      <p>Other significant complaints include blocked driveways (2,838 reports), unsanitary conditions (1,879 reports), and abandoned vehicles (often found in vacant lots). While these issues may not always be seasonal, they tend to spike in response to specific situational factors such as population movement, weather changes, and local policies.</p>
    ")
  })
  
  # End of Jay's Workspace
  
  # Start of Mia's & Christina's workspace
  
  # Ensure latitude and longitude are numeric
  geo_complaints <- complaints_data %>%
    filter(!is.na(latitude) & !is.na(longitude)) %>%
    mutate(latitude = as.numeric(latitude), longitude = as.numeric(longitude))
  
  # Create an interactive clustered map
  output$map <- renderLeaflet({
    leaflet(data = geo_complaints) %>%
      addTiles() %>%  # Uses OpenStreetMap tiles (no API needed)
      
      # Adds clustered circle markers for complaints to run easier and see better
      addCircleMarkers(
        ~longitude, ~latitude,
        color = "red", radius = 2, opacity = 0.5,
        clusterOptions = markerClusterOptions(),
        popup = ~paste(
          "<b>Complaint Type:</b>", complaint_type, "<br>",
          "<b>Borough:</b>", borough, "<br>",
          "<b>Status:</b>", status
        )
      ) %>%
      
      # Legend for complaint level colors in the clusters
      addLegend(
        "bottomright", 
        colors = c("green", "yellow", "orange"), 
        labels = c("Low Complaints", "Medium Complaints", "High Complaints"), 
        title = "Complaint Density"
      ) %>%
      
      addControl("<h3>NYC 311 Complaints Map</h3>", position = "topright") # Adds the title
  })
  
  output$map_description <- renderUI({
    HTML("
      <h3>Geographic Trends: Where Complaints Are Concentrated</h3>
      <p>The complaint map highlights which areas see the most issues, reinforcing that certain boroughs and neighborhoods face bigger challenges than others.</p>
      <ul>
        <li><strong>Manhattan and Brooklyn:</strong> Highest complaint densities, especially near major intersections and high traffic areas. Transportation related complaints (like illegal parking and blocked driveways) are a major concern here.</li>
        <li><strong>Queens and the Bronx:</strong> Medium complaint levels, potentially linked to a mix of residential and urban infrastructure issues.</li>
        <li><strong>Staten Island:</strong> Fewest complaints, probably due to lower population density and a suburban layout.</li>
      </ul>
      <p>Zooming into neighborhood level maps, high complaint areas usually coincide with major roads and intersections, reinforcing the link between urban congestion and resident frustrations. Residential complaints, such as heating and plumbing issues, are scattered across neighborhoods with older apartment buildings.</p>
    ")
  })
  
  
  # End of Mia's & Christina's Workspace
  
  # Start of Christina's workspace
  
  # process data for the heatmap
  data_for_plot <- reactive({
    df <- complaints_data %>%
      mutate(
        # convert created_date to datetime format with timezone
        created_dt = lubridate::ymd_hms(created_date, tz = "America/New_York"),
        # taking hour from created datetime
        hour = lubridate::hour(created_dt),
        # organizing time of day based on the hour
        time_of_day = case_when(
          hour >= 0 & hour < 6   ~ "Overnight (12am-6am)",
          hour >= 6 & hour < 12  ~ "Morning (6am-12pm)",
          hour >= 12 & hour < 18 ~ "Afternoon (12pm-6pm)",
          hour >= 18 & hour < 24 ~ "Evening (6pm-12am)",
          TRUE                   ~ "Unknown"
        )
      ) %>%
      # filtering out missing or unspecified boroughs and unknown times of day
      filter(!is.na(borough), borough != "Unspecified", time_of_day != "Unknown") %>%
      # grouping data by borough and time of day and count 
      group_by(borough, time_of_day) %>%
      summarise(count = n(), .groups = "drop")
    
    # math for quartiles for complaint counts
    q <- quantile(df$count, probs = c(0.25, 0.50, 0.75, 1.00), na.rm = TRUE)
    
    # organizing complaint counts into LOW, MODERATE, HIGH, and CRITICAL
    df <- df %>%
      mutate(
        count_cat = case_when(
          count <= q[1] ~ "LOW",
          count <= q[2] ~ "MODERATE",
          count <= q[3] ~ "HIGH",
          count <= q[4] ~ "CRITICAL",
          TRUE ~ "CRITICAL"
        )
      )
    
    return(df) # this is returning the processed data
  })
  
  # rendering the heatmap plot
  output$heatmap <- renderPlot({
    df <- data_for_plot() 
    
    # making sure time_of_day is an ordered factor for proper plotting
    df$time_of_day <- factor(
      df$time_of_day,
      levels = c(
        "Overnight (12am-6am)",
        "Morning (6am-12pm)",
        "Afternoon (12pm-6pm)",
        "Evening (6pm-12am)"
      )
    )
    
    # making sure count categories are ordered for consistent color mapping
    df$count_cat <- factor(
      df$count_cat,
      levels = c("LOW", "MODERATE", "HIGH", "CRITICAL")
    )
    # finally creating the heatmap using ggplot
    ggplot(df, aes(x = time_of_day, y = borough, fill = count_cat)) +
      geom_tile(color = "#333333") + # adding tile grid with the dark borders
      geom_text(aes(label = count), color = "#333333", size = 4) + # overlaying complaint counts
      scale_fill_manual(
        values = c(
          "LOW"      = "#82E0AA", # Light green
          "MODERATE" = "#F9E79F", # Yellow
          "HIGH"     = "#F8C471", # Orange
          "CRITICAL" = "#F1948A"  # Red
        )
      ) +
      # setting plot labels
      labs(
        title = "NYC 311 Complaints by Borough & Time of Day",
        x = "Time of Day",
        y = "Borough",
        fill = "Category"
      ) +
      # putting in theme with custom text styling
      theme_minimal() +
      theme(
        axis.text.x = element_text(angle = 30, hjust = 1, face = "bold"),
        axis.text.y = element_text(face = "bold"),
        axis.title.x = element_text(face = "bold"),
        axis.title.y = element_text(face = "bold"),
        plot.title = element_text(face = "bold"),
        panel.grid  = element_blank()
      )
  })
  
  output$heatmap_description <- renderUI({
    HTML("
      <h3>How Complaints Change Across Boroughs and Time of Day</h3>
      <p>The heatmap reveals that complaints aren’t evenly distributed across NYC’s boroughs, and they also happen at the same rate throughout the day.</p>
      <ul>
        <li><strong>Brooklyn:</strong> Consistently has the highest volume of complaints, usually in the morning and afternoon due to high population density, aging infrastructure, and heavy street congestion.</li>
        <li><strong>Queens:</strong> Follows a similar pattern, with peaks in the afternoon and evening. Many complaints in this borough are categorized as “High” or “Critical,” showing high levels of complaints</li>
        <li><strong>Manhattan and Staten Island:</strong> Report fewer complaints overall, maybe this is because of better infrastructure and services.</li>
        <li><strong>The Bronx:</strong> Experiences medium to high complaint levels, particularly in the morning and afternoon, potentially reflecting struggles with older residential buildings and street conditions.</li>
      </ul>
      <p>The time of day is a major factor in complaint trends. Mornings tend to have spikes in heating complaints as residents wake up and notice cold apartments, while parking complaints increase in the afternoon and evening. Noise complaints rise later in the evening, reflecting nightlife and other disturbances.</p>
    ")
  })
  # End of Christina's workspace
  
  output$conclusion_text <- renderUI({
    HTML("
      <h3>Conclusion: What the Data Tells Us About NYC Complaints in 2024</h3>
      <p>Complaint types in NYC change a lot across boroughs and change throughout the day due to urban density, infrastructure, and resident activity as shown in the data. To summarize:</p>
      <ul>
        <li><strong>Brooklyn and Queens:</strong> See the highest complaint volumes, while Staten Island has the least.</li>
        <li><strong>Time Trends:</strong> Morning spikes are driven by heating and plumbing issues, while evenings see more noise and traffic related complaints.</li>
        <li><strong>Hotspots:</strong> Complaint hotspots align with high-density areas, busy intersections, and residential clusters.</li>
        <li><strong>Seasonality:</strong> Seasonal factors like winter heating failures and summer noise complaints shape complaint trends throughout the year.</li>
      </ul>
      <p>On top of those factors, complaint patterns are found to also be heavily influenced by seasons and situational trends.</p>
      <ul>
        <li>Winter: Drives up heating complaints. With nearly 8,000 reports of heating issues from residential buildings, cold months put pressure on landlords and building systems.</li>
        <li>Busier Seasons: Illegal parking and traffic related complaints increase as more people travel into and around the city during holidays and summer.</li>
        <li>Nightlife: Noise complaints usually spike during nightlife hours and summer months, usually in Manhattan and Brooklyn.</li>
        <li>Weather Events: Sanitation and street condition complaints might rise after storms or seasonal changes due to heavy rains, snow, or increased foot traffic.</li>
      </ul>
      <p> By tracking these data trends with dashboards like this, the city can improve public services and address these issues more proactively.</p>
    ")
  })
  # End of Christinas Workspace
}

# launching the Shiny app
shinyApp(ui, server)

