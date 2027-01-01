library(dplyr)
library(stringr)

source("scripts/utils.R")

# Take from the working list of the vascular plant workflow the taxa of the checklist, those excluded from it and those under review, in the
# shape of the working list of checklist-catalogue-alignment-workflow, which the shared scripts/prepare_excluded_taxa.R and
# scripts/prepare_curation_history.R read for the Lost Plants gallery's Excluded and Under review tabs. The list and its decisions are made
# upstream, in scripts/write_working_list.R, and none is made here: this only chooses which of its names the gallery
# shows. The note of an excluded name is the curator's reason for it, and that of one under review any note on it.
#
# Left out are:
#   - the names which are no taxon of their own: those above species, and species held above their infrataxa
#   - an excluded name whose taxon the checklist recognizes under another: as an infrataxon of its species, as a synonym
#     of one of its taxa, or as iNaturalist's taxonomy resolves it - e.g. Triteleia howellii, which iNaturalist treats as
#     Triteleia grandiflora. The decision on such a name was one on its records, not on a taxon. The names resolved by
#     iNaturalist are kept in a lookup, named as nameResolutions in bioreportr-prep.yaml, which is consulted first, so that
#     the project rebuilds without the network once it is filled.

upstream_file <- "workflow/working_list/Galiano_Tracheophyta_working_list.csv"
# Every decision and note, of which those on names give the synonyms
key_file <- "workflow/keys/common_review_key.csv"

prep <- yaml::read_yaml("bioreportr-prep.yaml")$data
working_list_file <- file.path("tabular_data", prep$workingList)
resolutions_file <- file.path("tabular_data", prep$nameResolutions)

blank <- function (x) is.na(x) | x == ""

# Under the names of the columns of the Biodiversity Galiano summary, with which it is read as one
upstream <- timedFread(upstream_file) %>%
  rename(Taxon = scientificName, ID = taxonID, verbatim_taxon_name = verbatimIdentification, common_name = vernacularName, Notes = taxonRemarks)
listed <- upstream %>% filter(goes_to == "checklist") %>% mutate(Notes = "")
excluded <- upstream %>% filter(goes_to == "excluded", str_detect(Taxon, " "), !str_detect(Taxon, " sp\\.?$")) %>% mutate(Notes = reason)

# ── Which names' taxa the checklist recognizes ────────────────────────────────────────────────────────────────────────

# The species of a name - but a hybrid named by its parents, e.g. Populus trichocarpa × deltoides, is neither of them
species_of <- function (name) ifelse(str_detect(name, "^\\S+ [^× ]\\S* × "), name, str_extract(name, "^\\S+ (× )?\\S+"))

# The name and id under which iNaturalist's taxonomy places each name, from the lookup, or else from iNaturalist's taxa
# API, observing its requested limit of a request a second
resolve_names <- function (names) {
  cache <- if (file.exists(resolutions_file)) timedFread(resolutions_file) %>% mutate(across(everything(), as.character)) else
    data.frame(name = character(), resolvedName = character(), resolvedId = character(), resolvedRank = character())
  missing <- setdiff(names, cache$name)
  if (length(missing) > 0) {
    found <- bind_rows(lapply(missing, function (name) {
      Sys.sleep(1)
      url <- paste0("https://api.inaturalist.org/v1/taxa?per_page=5&q=", utils::URLencode(name, reserved = TRUE))
      results <- tryCatch(jsonlite::fromJSON(url)$results, error = function (e) NULL)
      match <- if (is.null(results) || length(results) == 0) NULL else {
        exact <- which(tolower(results$matched_term) == tolower(name))
        if (length(exact) > 0) results[exact[1], ] else NULL
      }
      data.frame(name = name, resolvedName = if (is.null(match)) NA_character_ else match$name,
                 resolvedId = if (is.null(match)) NA_character_ else as.character(match$id),
                 resolvedRank = if (is.null(match)) NA_character_ else match$rank)
    }))
    cache <- bind_rows(cache, found)
    timedWrite(cache, resolutions_file)
  }
  cache %>% filter(name %in% names)
}

under_review <- upstream %>% filter(goes_to == "under review")

listed_species <- unique(species_of(listed$Taxon))
# The synonyms which hold for every source - not what one source alone meant by a name, whose other reports still stand
listed_synonyms <- timedFread(key_file) %>%
  filter(action == "rename", blank(source), blank(recordID), status != "superseded", newName %in% listed$Taxon) %>%
  pull(name)

# Why each excluded name's taxon counts as recognized on the checklist, or "" if it doesn't
resolved <- resolve_names(excluded$Taxon)
resolved <- resolved[match(excluded$Taxon, resolved$name), ]
excluded$recognized <- case_when(
  species_of(excluded$Taxon) %in% listed_species ~ "species listed",
  excluded$Taxon %in% listed_synonyms ~ "synonym listed",
  !blank(resolved$resolvedId) & resolved$resolvedId %in% as.character(listed$ID) ~ paste("listed as", resolved$resolvedName),
  !blank(resolved$resolvedName) & species_of(resolved$resolvedName) %in% listed_species ~ paste("listed as", resolved$resolvedName),
  TRUE ~ ""
)
recordLevel <- excluded %>% filter(recognized != "")
if (nrow(recordLevel) > 0) {
  wg("Left out as decisions on records, their taxa being recognized on the checklist: ",
     "{paste0(recordLevel$Taxon, ' (', recordLevel$recognized, ')', collapse = '; ')}")
}
excluded <- excluded %>% filter(recognized == "")

wg("Working list: {nrow(listed)} on the checklist, {nrow(excluded)} excluded, {nrow(under_review)} under review")
timedWrite(bind_rows(excluded, under_review, listed) %>%
  select(Taxon, ID, verbatim_taxon_name, common_name, family, introduction_status, confidence, n_total, n_research_grade,
         first_record_date, last_record_date, is_doubtful, is_persisting_or_waif, is_planted, review_status, Notes),
  working_list_file)
