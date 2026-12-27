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
#   - tabular_data/Galiano_Tracheophyta_record-annotations_2026-04-04.csv, listing each record annotated, by its
#     occurrenceID - copied into the site by R/build.R, where Find the Plants leaves out of its populations those
#     suspended from the EP calculation, and marks them in its table of records
#   - the taxon's EP, solow_EP, in tabular_data/Galiano_Tracheophyta_summary_2026-04-04-prepared-taxa.csv,
#     recalculated without the suspended records, and its reportingStatus, "unconfirmed" if only they found it again
#     since 2000. Only these values on the taxon's own line are changed, so that the rest of the file, as written by
#     assignBNames.js, is left as it was
#
# The EP is that of Solow's (1993) method as the site computes it for a population - see bioreportr.solowBayesFactor in
# static/bioreportr/js/solow.js - over the period of all the dated records, as galiano.solowParams has it. Run after
# scripts/prepare_obs.R and the preparation of the summary - see scripts/prepare_summary.R

decisions_file <- "workflow/keys/record_decisions_applied.csv"
obs_file <- "tabular_data/Galiano_Tracheophyta_catalogue_2025-12-30-selected-labels.csv"
taxa_file <- "tabular_data/Galiano_Tracheophyta_summary_2026-04-04-prepared-taxa.csv"
annotated_file <- "tabular_data/Galiano_Tracheophyta_record-annotations_2026-04-04.csv"

# The probability that a taxon is extirpated, from the years of its records, by Solow's (1993) method
solow_ep <- function (years, baseline_year, analysis_year) {
  years <- sort(years)
  T <- analysis_year - baseline_year
  n <- length(years)
  tn <- years[n] - baseline_year
  B <- if (n == 0 || tn <= 0) {
    0
  } else if (n == 1) {
    # The limit of the general factor below as n tends to 1, unbounded as the last record approaches the end of the
    # period - a record in the analysis year itself, or after it, is the strongest evidence that the taxon persists
    ln_ratio <- log(T / tn)
    if (ln_ratio <= 0) Inf else 1 / ln_ratio
  } else {
    denominator <- (T / tn) ^ (n - 1) - 1
    if (denominator <= 0) Inf else (n - 1) / denominator
  }
  pp <- if (is.infinite(B)) 1 else B / (1 + B)
  1 - pp
}

decisions <- timedFread(decisions_file) %>% filter(applied == "yes")
plantings <- decisions %>% filter(action == "planted")
doubts <- decisions %>% filter(action == "questionable")
obs <- timedFread(obs_file)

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

# Replace the value of one field of a line of the CSV file as written, any quoted field before it being taken whole
set_field <- function (line, column, value) {
  pattern <- paste0("^((?:\"(?:[^\"]|\"\")*\"|[^,]*),){", column - 1, "}")
  prefix <- str_extract(line, pattern)
  rest <- substr(line, nchar(prefix) + 1, nchar(line))
  paste0(prefix, sub("^[^,]*", value, rest))
}

ep_column <- which(names(taxa) == "solow_EP")
status_column <- which(names(taxa) == "reportingStatus")

for (taxon in unique(suspended$scientificName)) {
  kept <- obs %>% filter(scientificName == taxon, !(occurrenceID %in% suspended$occurrenceID))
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
