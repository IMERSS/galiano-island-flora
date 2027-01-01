library(dplyr)
library(stringr)

source("scripts/utils.R")
source("scripts/project.R")

# Apply the curators' decisions on single records which bear on the extirpation probability (EP) of a taxon: a record from a
# planting is annotated as such, and suspended from the calculation. These decisions are made upstream with all others on
# records, in workflow/keys/record_decisions.csv, never here. Each names its
# record by its ID, so that no other near it is taken for planted, e.g. Harvey Janszen's specimen of Meconella oregana of 1980.
# They are read from workflow/keys/record_decisions_applied.csv, which the consolidation of the records writes.
#
# A record which its source has as cultivated, e.g. a captive iNaturalist observation, needs no decision, and is suspended too. One
# which a curator decides is not planted is no longer marked so by the consolidation.
#
# A record whose identification a curator finds questionable is annotated too, with the reason, but still counts.
#
# Writes:
#   - tabular_data/<recordAnnotations of bioreportr.yaml>, listing each record annotated, by its
#     occurrenceID - copied into the site by R/build.R, where Find the Plants leaves out of its populations those
#     suspended from the EP calculation, and marks them in its table of records
#   - the taxon's EP, solow_EP, in tabular_data/<summary of bioreportr.yaml>,
#     recalculated without the suspended records, and its reportingStatus, "unconfirmed" if only they found it again
#     since 2000. Only these values on the taxon's own line are changed, so that the rest of the file, as written by
#     assignBNames.js, is left as it was
#
# The EP is that of solow_ep in scripts/utils.R, by Solow's (1993) method as the site computes it for a population - see bioreportr.solowBayesFactor in
# static/bioreportr/js/solow.js - over the period of all the dated records, as bioreportr.storyPage.solowParams has it. Run after
# scripts/prepare_obs.R and the preparation of the summary - see scripts/prepare_summary.R

decisions_file <- "workflow/keys/record_decisions_applied.csv"
obs_file <- file.path("tabular_data", config$labels)
taxa_file <- file.path("tabular_data", config$summary)
annotated_file <- file.path("tabular_data", config$recordAnnotations)

decisions <- timedFread(decisions_file) %>% filter(applied == "yes")
plantings <- decisions %>% filter(action == "planted")
doubts <- decisions %>% filter(action == "questionable")
obs <- timedFread(obs_file)

# Those of the checklist's own taxa alone, without those kept off it, which scripts/prepare_set_aside.R brings in beside them
if ("checklist" %in% names(obs)) obs <- obs %>% filter(checklist == "listed")

years <- suppressWarnings(as.integer(substr(obs$eventDate, 1, 4)))
baseline_year <- min(years, na.rm = TRUE)
analysis_year <- max(years, na.rm = TRUE)

# The records decided on, which are listed even if there are none. An iNaturalist observation has its address here for its ID
record_id <- str_remove(obs$occurrenceID, "^https?://www\\.inaturalist\\.org/observations/")
annotated <- obs %>%
  mutate(planting = match(record_id, as.character(plantings$recordID)), doubt = match(record_id, as.character(doubts$recordID)),
         suspend = !is.na(planting) | degreeOfEstablishment %in% "cultivated") %>%
  filter(suspend | !is.na(doubt)) %>%
  transmute(occurrenceID, scientificName, eventDate, recordedBy,
            annotation = case_when(!is.na(planting) ~ "planted", suspend ~ "cultivated", TRUE ~ "questionable"), excludeFromEP = suspend,
            note = str_squish(paste(case_when(!is.na(planting) ~ plantings$reason[planting], suspend ~ "Marked as captive or cultivated on iNaturalist.", TRUE ~ ""),
                                    coalesce(doubts$reason[doubt], "")))) %>%
  distinct(occurrenceID, .keep_all = TRUE)

timedWrite(annotated, annotated_file)

# Recalculate the EP of each taxon with records suspended - and its reporting status, which is "confirmed" for a
# historical taxon found again since project$recentYear, as bioreportr.yaml gives it, so that one found again only in records now suspended, e.g. of a planted
# population, is "unconfirmed" again. Only these values on its line of the summary are changed
suspended <- annotated %>% filter(excludeFromEP)
taxa <- timedFread(taxa_file)
lines <- readLines(taxa_file, encoding = "UTF-8")

ep_column <- which(names(taxa) == "solow_EP")
status_column <- which(names(taxa) == "reportingStatus")

for (taxon in unique(suspended$scientificName)) {
  kept <- obs %>% filter(identified_as(., taxon), !(occurrenceID %in% suspended$occurrenceID))
  kept_years <- suppressWarnings(as.integer(substr(kept$eventDate, 1, 4)))
  kept_years <- kept_years[!is.na(kept_years)]
  # Without any dated record but those suspended, there is nothing from which to tell it
  ep <- if (length(kept_years) == 0) "" else round(solow_ep(kept_years, baseline_year, analysis_year), 3)
  for (r in which(taxa$scientificName == taxon)) {
    status <- taxa$reportingStatus[r]
    new_status <- if (status == "confirmed" && !any(kept_years >= project$recentYear)) "unconfirmed" else status
    lines[r + 1] <- set_field(lines[r + 1], ep_column, as.character(ep))
    lines[r + 1] <- set_field(lines[r + 1], status_column, new_status)
    message(taxon, ", without ", sum(suspended$scientificName == taxon), " suspended records: EP ", taxa$solow_EP[r], " -> ", ep,
            ", status ", status, " -> ", new_status)
  }
}

writeLines(lines, taxa_file, useBytes = TRUE)
