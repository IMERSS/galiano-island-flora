# Write Galiano's checklist of vascular plants: the taxa which its working list sends there, as the curated summary describes each, with its reporting
# status and its first and last reports. Those are never kept by hand, but found afresh from the records which now have its name, so a record since
# identified as something else no longer counts for the taxon under which it was first reported. Left out are records which a curator has set aside,
# and those of planted or cultivated plants.
#   Reporting.Status   confirmed if reported both before and since recentYear of bioreportr.yaml, reported if only before, new and
#                      the year if only since, or no record. An undated record counts as before, but for one of iNaturalist, which counts
#                      as neither. An infrataxon whose species was reported before is not new, since that may have been the same plant
#   Collected.Reported..y.m.d. ... Accession.Number   the earliest record of any source but iNaturalist. An undated one comes
#                                                  before those since recentYear
#   First.Observed, Observer, iNaturalist.Link     the earliest observation on iNaturalist
#   Last.Reported ... Last.Record                  the latest record of all
#
# Input:  the working list, the common review key, the summary and the records
# Output: workflow/working_list/Galiano_Tracheophyta_checklist.csv, read by scripts/prepare_sources.R
# Run from the project's root, by workflow/run_workflow.R

suppressMessages({ library(dplyr); library(stringr) })
source("scripts/project.R")
source("scripts/review_key.R")

key <- read_text("workflow/keys/common_review_key.csv")
summary <- read_text("workflow/summaries/Tracheophyta_summary.csv") %>% mutate(across(everything(), str_squish))
listed <- read_text(config$commonWorkingList) %>% filter(goes_to == "checklist")
accepted <- listed$scientificName
records <- bind_rows(lapply(c("consolidated", "not_on_summary"), function(part) read_text(paste0("workflow/synthesized/Galiano_Island_vascular_plant_records_", part, ".csv")))) %>%
  mutate(across(everything(), str_squish),
         occurrenceID = str_remove(occurrenceID, "^https?://www\\.inaturalist\\.org/observations/"),
         set.aside = str_detect(identificationRemarks, "curator's decision for this record: DELETE"), Taxon = names_now(key)$of_record(scientificName, identificationRemarks),
         day = ifelse(!set.aside & str_detect(eventDate, "^\\d{4}"), str_extract(eventDate, "^\\d{4}(-\\d{2}(-\\d{2})?)?"), ""),
         origin = case_when(datasetName == "iNaturalist" ~ "iNaturalist", datasetName != "" ~ datasetName, TRUE ~ institutionCode))

recent.year <- project$recentYear
planted <- key$recordID[key$recordID != "" & key$action == "planted" & key$status == "standing"]
kept <- records %>% filter(!set.aside, degreeOfEstablishment != "cultivated", !occurrenceID %in% planted, !catalogNumber %in% planted) %>%
  mutate(iNat = datasetName == "iNaturalist", year = as.integer(str_sub(day, 1, 4)), undated = day == "",
         until = ifelse(str_detect(eventDate, "/\\d{4}"), str_extract(eventDate, "(?<=/)\\d{4}(-\\d{2}(-\\d{2})?)?"), day),
         before = ifelse(undated, !iNat, year < recent.year), since = !undated & coalesce(year >= recent.year, FALSE),
         record = case_when(iNat ~ paste0("iNat:", occurrenceID), catalogNumber != "" ~ catalogNumber, occurrenceID != "" ~ occurrenceID, TRUE ~ recordNumber))
first.reports <- kept %>% filter(!iNat) %>% arrange(!before, undated, day, basisOfRecord != "PreservedSpecimen") %>% distinct(Taxon, .keep_all = TRUE) %>%
  transmute(Taxon, Collected.Reported..y.m.d. = day, Collector.Source = recordedBy, Collection.List = origin, Accession.Number = record)
first.observations <- kept %>% filter(iNat, !undated) %>% arrange(day) %>% distinct(Taxon, .keep_all = TRUE) %>%
  transmute(Taxon, First.Observed = day, Observer = recordedBy, iNaturalist.Link = record)
last.reports <- kept %>% filter(!undated) %>% arrange(desc(until), basisOfRecord != "PreservedSpecimen") %>% distinct(Taxon, .keep_all = TRUE) %>%
  transmute(Taxon, Last.Reported = until, Last.Reporter = recordedBy, Last.Source = origin, Last.Record = record)
reported.before <- unique(kept$Taxon[kept$before])
statuses <- kept %>% group_by(Taxon) %>% summarise(since = any(since), first.year = if (any(since)) min(year[since]) else NA_integer_, .groups = "drop")
reports <- data.frame(Taxon = accepted) %>% left_join(statuses, by = "Taxon") %>%
  mutate(before = Taxon %in% reported.before | (str_detect(Taxon, " (ssp|var)\\. ") & word(Taxon, 1, 2) %in% intersect(reported.before, word(accepted, 1, 2)[str_detect(accepted, " (ssp|var)\\. ")])),
         since = coalesce(since, FALSE),
         Reporting.Status = case_when(before & since ~ "confirmed", since ~ paste("new", first.year), before ~ "reported", TRUE ~ "no record")) %>%
  select(Taxon, Reporting.Status) %>%
  left_join(first.reports, by = "Taxon") %>% left_join(first.observations, by = "Taxon") %>% left_join(last.reports, by = "Taxon") %>%
  mutate(across(everything(), ~ coalesce(.x, "")))


described <- listed %>% filter(!scientificName %in% summary$Taxon) %>%
  transmute(Taxon = scientificName, Common.Name = vernacularName, Kingdom = "Plantae", Phylum = "Tracheophyta", Family = family, ID = taxonID)
checklist <- bind_rows(summary %>% filter(Taxon %in% accepted), described) %>% left_join(reports, by = "Taxon") %>% relocate(Notes, ID, .after = last_col()) %>% arrange(Taxon)
stopifnot(setequal(checklist$Taxon, accepted))

# What has changed in the reports since the last run, e.g. as observations are identified anew

last.file <- "workflow/working_list/Galiano_Tracheophyta_checklist.csv"
if (file.exists(last.file)) {
  last <- read_text(last.file)
  for (column in intersect(names(reports)[-1], names(last))) {
    was <- last[[column]][match(checklist$Taxon, last$Taxon)]
    now <- checklist[[column]]
    i <- which(!is.na(was) & was != now)
    if (length(i) > 0) message(column, " changed for ", length(i), ": ", paste0(checklist$Taxon[i], " (", was[i], " -> ", now[i], ")", collapse = ", "))
  }
}

write.csv(checklist, last.file, row.names = FALSE, na = "")
message(nrow(checklist), " taxa on the checklist")
