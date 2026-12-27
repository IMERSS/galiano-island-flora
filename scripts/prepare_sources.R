library(dplyr)
library(stringr)

source("scripts/utils.R")

# Assemble the Galiano Island vascular plant catalogue and summary from the outputs of the vascular plant
# workflow, in workflow/ - see its README.md - in the shapes which the Saanich
# Peninsula Flora pipeline expects. This takes the place of checklist-catalogue-alignment-workflow, which produces the
# Saanich catalogue and list:
#
#   - big_data/Galiano_Tracheophyta_catalogue_2025-12-30.csv - every record, read next by scripts/prepare_obs.R
#   - tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv - the reduced summary, ready for assignBNames.js
#
# Every record comes from the workflow's consolidated records, those of iNaturalist among them. A record of a cultivated plant,
# e.g. a captive observation, is shown as such, and suspended from its taxon's extirpation probability and reporting status by
# scripts/apply_record_annotations.R.
#
# The names are those of the workflow's working list, which holds every name reported for the island and the decision on
# each: the checklist is filtered from it, and each record is named as it names it. A decision is never made here, but
# upstream - see notes/workflow-schematic-DRAFT.md. The decisions on single records, e.g. a corrected identification or
# position, are applied by the consolidation. Its records keep their Darwin Core names and values. A record which a curator has rejected is left out.
#
# Each taxon's extirpation probability, solow_EP, is computed here by Solow's (1993) method from the years of its
# records - a stand-in for the EP which the Saanich alignment workflow supplies.

working_list_dir <- "workflow/working_list"
summary_file <- file.path(working_list_dir, "Galiano_Tracheophyta_checklist.csv")
upstream <- timedFread(file.path(working_list_dir, "Galiano_Tracheophyta_working_list.csv")) %>%
  mutate(across(everything(), ~ coalesce(as.character(.x), "")))
consolidated_file <- "workflow/synthesized/Galiano_Island_vascular_plant_records_consolidated.csv"
# The records of names which are not on the checklist, some of which the working list knows by a name which is
others_file <- sub("consolidated.csv", "not_on_summary.csv", consolidated_file, fixed = TRUE)

catalogue_file <- "big_data/Galiano_Tracheophyta_catalogue_2025-12-30.csv"
summary_orig_file <- "tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv"

# The columns of a record which the site uses. They are Darwin Core terms, under the names and with the values which the
# workflow's records have, so that a record is the same from its source to the site and to what is downloaded from it. The
# later scripts add the site's own two, for which Darwin Core has no term: iNaturalistTaxonId, by which a record is joined to its
# taxon, and ProtectedArea, the protected area it falls in
catalogueColumns <- c("scientificName", "eventDate", "occurrenceID", "basisOfRecord", "recordedBy", "decimalLatitude",
                      "decimalLongitude", "coordinateUncertaintyInMeters", "verbatimElevation", "locality",
                      "institutionCode", "datasetName", "catalogNumber", "recordNumber",
                      "identifiedBy", "establishmentMeans", "degreeOfEstablishment", "verbatimIdentification",
                      "georeferenceRemarks")

# --- The summary --------------------------------------------------------------------------------------------------

summary <- timedFread(summary_file) %>% filter(Phylum == "Tracheophyta")

# A copy of the summary in tabular_data, the checklist read by scripts/prepare_curation_history.R for the notes on each
# taxon - named as the list in bioreportr-prep.yaml. It is copied byte for byte, since its notes hold quotation marks
# which a round trip through fread and timedWrite would double
summary_copy_file <- file.path("tabular_data", yaml::read_yaml("bioreportr-prep.yaml")$data$list)
file.copy(summary_file, summary_copy_file, overwrite = TRUE)

# --- The records ----------------------------------------------------------------------------------------------------

blank <- function (x) is.na(x) | x == ""

# Records which a curator has rejected are kept in the consolidated records, but are not for the site
set_aside <- "curator's decision for this record: DELETE"

records <- bind_rows(lapply(c(consolidated_file, others_file), function (file) {
  timedFread(file) %>% mutate(across(everything(), as.character))
})) %>%
  filter(!str_detect(coalesce(identificationRemarks, ""), set_aside))

# Name each record as the working list does - by its own name if it is one of the list's taxa, or else by the taxon which
# the list knows under that name, unless it knows more than one. The records of a name reported only to species, where
# the checklist has several of its infrataxa, stay at the species - see scripts/prepare_provisional_taxa.R
known <- upstream %>%
  select(Taxon, name = verbatim_taxon_name) %>%
  tidyr::separate_rows(name, sep = "; ") %>%
  filter(name != "", !name %in% upstream$Taxon) %>%
  distinct(name, Taxon)
known <- known %>%
  filter(!name %in% name[duplicated(name)]) %>%
  bind_rows(upstream %>% transmute(Taxon, name = Taxon))

catalogue <- records %>%
  mutate(scientificName = coalesce(known$Taxon[match(scientificName, known$name)], scientificName)) %>%
  select(all_of(catalogueColumns))

unlisted <- setdiff(catalogue$scientificName, upstream$Taxon)
wg("{length(unlisted)} names of records are not in the working list, and so are not shown")

dir.create("big_data", showWarnings = FALSE)
timedWrite(catalogue, catalogue_file)

# --- Solow's extirpation probability ------------------------------------------------------------------------------

# The probability that a taxon is extirpated, from the years of its records, by Solow's (1993) method, over the period
# of all the dated records - as scripts/apply_record_annotations.R computes it, which recalculates it for any taxon with
# records suspended, and as the site computes it for a population, see bioreportr.solowBayesFactor in
# static/bioreportr/js/solow.js
solow_ep <- function (years, baseline_year, analysis_year) {
  years <- sort(years)
  T <- analysis_year - baseline_year
  n <- length(years)
  tn <- years[n] - baseline_year
  B <- if (n == 0 || tn <= 0) {
    0
  } else if (n == 1) {
    # The limit of the general factor below as n tends to 1, unbounded as the last record approaches the end of the
    # period - a record in the analysis year itself is the strongest evidence that the taxon persists - see
    # notes/solow-singularity-correction.md in saanich-peninsula-flora
    ln_ratio <- log(T / tn)
    if (ln_ratio <= 0) Inf else 1 / ln_ratio
  } else {
    denominator <- (T / tn) ^ (n - 1) - 1
    if (denominator <= 0) Inf else (n - 1) / denominator
  }
  pp <- if (is.infinite(B)) 1 else B / (1 + B)
  1 - pp
}

years <- suppressWarnings(as.integer(substr(catalogue$eventDate, 1, 4)))
firstYear <- min(years, na.rm = TRUE)
lastYear <- max(years, na.rm = TRUE)

solow <- data.frame(scientificName = catalogue$scientificName, year = years) %>%
  filter(!is.na(year)) %>%
  group_by(scientificName) %>%
  summarise(solow_EP = round(solow_ep(year, firstYear, lastYear), 3), .groups = "drop")

# --- The reporting status -----------------------------------------------------------------------------------------

# Each taxon's reporting status is that of the checklist, which the workflow works out from the same records by the year from
# which a record counts as recent, recentYear in the settings of bioreportr.yaml - see
# workflow/scripts/Tracheophyta_working_list.R. A taxon of which no record now has the name is "unknown"
summary_status <- function (status) {
  case_when(
    status == "confirmed" ~ "confirmed",
    str_detect(status, "^new") ~ "new",
    status == "reported" ~ "unconfirmed",
    TRUE ~ "unknown"
  )
}

# --- The reduced summary ------------------------------------------------------------------------------------------

vouchered <- unique(catalogue$scientificName[catalogue$basisOfRecord == "PreservedSpecimen"])

reducedList <- summary %>%
  left_join(solow, by = c("Taxon" = "scientificName")) %>%
  transmute(
    scientificName = Taxon,
    link_name = Taxon,
    link_taxon_id = ID,
    taxon_rank = case_when(
      !blank(Hybrid) | str_detect(Taxon, "×") ~ "hybrid",
      !blank(Variety) ~ "variety",
      !blank(Subspecies) ~ "subspecies",
      TRUE ~ "species"
    ),
    infrataxon_status = ifelse(!blank(Variety) | !blank(Subspecies), "infrataxon", "non-infrataxon"),
    provenance_status = ifelse(Taxon %in% vouchered, "voucher", "no_voucher"),
    introduction_status = ifelse(Origin %in% c("native", "exotic"), Origin, "unknown"),
    reportingStatus = summary_status(Reporting.Status),
    solow_EP = solow_EP,
    phylum = "Tracheophyta"
  )

timedWrite(reducedList, summary_orig_file)

# Next: node node_modules/imerss-bioinfo/src/assignBNames.js tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv --DwCA
