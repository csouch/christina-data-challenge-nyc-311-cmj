# NYC 311 Complaints Dashboard

An interactive R Shiny dashboard exploring NYC 311 service requests by complaint type, borough, location, and time of day. Built by a three-person team for the Winter 2025 BIS 412 Advanced Data Visualization course at the University of Washington Bothell. We also wrote the data challenge it answers.

## My role

I co-authored the challenge and built this dashboard with Mia Chastain and Jay Jaylo. My parts:

- **Requirements:** defined the stakeholders and wrote the guiding analytical question
- **Data documentation:** chose the fields relevant to the question and wrote the data biography explaining what each one is for
- **Data pipeline:** wrote the R code that pulls requests from the NYC Open Data API in batches, saves a local copy so the app doesn't re-download every run, and converts timestamps to calculate response times
- **Heatmap:** built the borough × time-of-day heatmap, grouping requests into four time-of-day windows and ranking the counts into LOW / MODERATE / HIGH / CRITICAL by quartile. Helped with Mia's wonderful interactive visualization.

Jay built the Top Complaints chart and Mia built the Geographic Trends map. The challenge went through a peer review committee and was supervised by Prof. Caleb Trujillo.

## The question

**How do complaint types in NYC fluctuate across boroughs and vary across the city, and what seasonal or situational factors might influence these trends?**

**Stakeholders:** city officials, government agencies, community leaders, and residents. The goal is to show patterns in service requests so decision-makers can improve response processes, allocate resources more efficiently, and identify problem areas.

## What's in the dashboard

| Tab | What it shows |
|---|---|
| **About** | The challenge, data biography, and guiding question |
| **Top Complaints** | Interactive bar chart of the 10 most common complaint types, with location type in the hover tooltip (plotly) |
| **Geographic Trends** | Clustered map of where complaints occur, with complaint type, borough, and status in each popup (leaflet) |
| **Heatmap** | Complaint counts by borough and time of day, color-coded by quartile (ggplot2) |
| **Conclusion** | Summary of the patterns and what may drive them |

## The data

**Source:** [311 Service Requests from 2010 to Present](https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2010-to-Present/erm2-nwe9), NYC Open Data. The full dataset has more than 39 million rows and is updated daily, with each row representing one service request.

**How it's pulled:** the script queries the Socrata API (`httr` + `jsonlite`), selecting only the fields below and filtering to requests created in 2024. It pages through results 10,000 at a time, up to 50,000 records, then saves them to `nyc_311_complaints.csv`. On later runs the app loads that file instead of calling the API again.

| Fields | Why they matter |
|---|---|
| Unique Key, Created Date, Closed Date, Resolution Description | Identify each request and track its lifecycle, including response times |
| Complaint Type, Descriptor | The basis for analyzing what residents are reporting |
| Agency, Vehicle Type | Who is responsible, and more detail on the complaint |
| Borough, Incident Zip, Latitude, Longitude | Geographic comparisons and mapping |
| Address Type, City, Landmark, Location Type | Location context for each request |
| Status, Due Date | Progress and timeliness of resolution |
| Open Data Channel Type | How requests are submitted (phone, online, mobile), showing how residents engage |

## Limitations and what I'd do differently

- **The sample covers only the first week of 2024.** The 50,000-record cap filled up with requests from January 1–6, 2024. That explains why heat/hot water complaints top the list. The findings describe one winter week, not the full year, so the seasonal patterns in the Conclusion tab are hypotheses to test rather than results. Next time I'd check the date range of the pulled data first, and pull a random or evenly spread sample across all 12 months.
- **Top Complaints bar heights.** The chart joins complaint counts to location types for the tooltip. Complaint types with more than one location type get one row per location type, which stacks and inflates their bars (for example Abandoned Vehicle, Dirty Condition, and Street Condition). Counting once per complaint type before building the tooltip would fix it.

## How to run it

1. Download or clone this repo.
2. Open `data-challenge-nyc-311-cmj.Rproj` in RStudio, then open `nyc311_data_challenge.R`.
3. Install the packages if you don't have them:
   ```r
   install.packages(c("httr", "jsonlite", "tidyverse", "lubridate", "shiny", "plotly", "leaflet"))
   ```
4. Click **Run App** (or select all and run). The dashboard opens in a new window.

The app uses the included `nyc_311_complaints.csv`. To pull fresh data from the API instead, delete or rename that file before running.



## Credits

**Authored by:** Christina Ouch ([@csouch](https://github.com/csouch)), Mia Chastain ([@absoluteconfusion](https://github.com/absoluteconfusion)), Jay Jaylo ([@jjayl0](https://github.com/jjayl0))

**Challenge review committee:** Yared A. (chair, [@yasefa0](https://github.com/yasefa0)), Micheal A. ([@hanmich](https://github.com/hanmich)), Kathy V. ([@vukathy031](https://github.com/vukathy031)), Mia C. ([@absoluteconfusion](https://github.com/absoluteconfusion)), Branden W. ([@RedNovaUltimate](https://github.com/RedNovaUltimate))

**Edited and supervised by:** Prof. Caleb Trujillo ([@calebtru](https://github.com/calebtru))

**Original team repository:** [UWB-Adv-Data-Vis-2025-Wi-A/data-challenge-nyc-311-cmj](https://github.com/UWB-Adv-Data-Vis-2025-Wi-A/data-challenge-nyc-311-cmj) (private to the course)

## References

- NYC 311 (2025). *311 Service Requests from 2010 to Present.* NYC Open Data. https://data.cityofnewyork.us/Social-Services/311-Service-Requests-from-2010-to-Present/erm2-nwe9 (accessed February 13, 2025)
- Andrews, C. (2024). *From calls to insights: Analyzing 311 service requests in Calgary.* Medium. https://medium.com/@carolyn.A13/from-calls-to-insights-analyzing-311-service-requests-in-calgary-bc24d917d5c9
- Socrata API documentation: https://dev.socrata.com/
