library(dplyr)
library(stringr)

source("scripts/utils.R")
source("scripts/project.R")

# Assign each taxon of the prepared summary its provincial concern, by which the site's Conservation filter and its Protected
# Areas pane tell the taxa of concern: "concern" if its provincial rank includes S1, S2 or S3, e.g. S3S4, "secure" if it is only of
# S4 or S5, and "unknown" if it has no such rank, e.g. an exotic's SNA. It is told from provincial_status, the rank which the site
# shows, so that the two never disagree - so run after scripts/assign_conservation_status.R, which assigns that from the
# BC Conservation Data Centre's table

summary <- timedFread(project$summaryFile) %>%
  select(-any_of("provincial_concern")) %>%
  mutate(provincial_concern = case_when(
    !inSummary %in% 1 ~ "",
    str_detect(provincial_status, "S[123]") ~ "concern",
    str_detect(provincial_status, "S[45]") ~ "secure",
    TRUE ~ "unknown"
  )) %>%
  relocate(provincial_concern, .after = provenance_status)

wg("{sum(summary$provincial_concern == 'concern')} taxa are of provincial concern, and {sum(summary$provincial_concern == 'secure')} secure")
timedWrite(summary, project$summaryFile)
