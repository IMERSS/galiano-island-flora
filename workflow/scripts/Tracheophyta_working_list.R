# The working list of Galiano Island's vascular plants: every name reported for the island, with the decision on each, from
# which the checklist, the names excluded from it and the names still under review are all filtered.
#
# This is a step of the workflow, run after the records are consolidated and the decisions pooled, and written afresh on every
# run: see ../run_workflow.R. Never edit its output. A decision is made in the review sheet, or in
# the file for its step of the workflow, reaches this list through the common review key, and changes the checklist from there.
#
# Input:  ../synthesized/Galiano_Island_vascular_plant_records_consolidated.csv and _not_on_summary.csv   every record
#         ../keys/common_review_key.csv     every decision and note, written by pool_review_decisions.R
#         ../summaries/Tracheophyta_summary.csv   the description of the taxa accepted: their names, classification, origin, status and notes
#         ../../big_data                the grade and common names of the iNaturalist observations
# Output: ../working_list/Galiano_Tracheophyta_working_list.csv    one row for each name
#         ../working_list/Galiano_Tracheophyta_checklist.csv       the taxa accepted, as the summary describes them, and
#                                                                 their reporting status and first and last reports, from the records
#         ../working_list/Galiano_Tracheophyta_excluded_taxa.csv   the names excluded, and why
#         ../working_list/Galiano_Tracheophyta_under_review.csv    the names on which there is no decision yet
#
# Columns of the working list, the first of them those of the working list which the website's scripts read:
#   Taxon, ID, verbatim_taxon_name   the current name, and every name under which it was reported or is known to the key
#   n_total ... last_record_date     its records, each counted under one name only
#   n_cultivated                     how many of its records are of cultivated plants, e.g. captive ones on iNaturalist
#   n_set_aside, record_decisions    records which a curator has rejected, counted nowhere else; and every decision on a single record
#   confidence, regionally_confirmed, to_review   Emma Menchions' score of the evidence for each name, whether the BC CDC lists it for the
#                                    province, and whether it is still to be reviewed - see ../../notes/curatorial-rules.md
#   is_doubtful, is_persisting_or_waif, review_status   as the reviewers flag them: complete, or remaining if undecided
#   decision                         accepted, rejected, not established, held at species, above species or undecided
#   goes_to                          checklist, excluded, under review - or records only, for a name which is no taxon of its own
#   reason, decided_by, decided_on, question, Notes     from the key
#
# A name reported only to species is held at species if the checklist has more than one of its infrataxa: its records are kept,
# but it is never listed beside them. If the checklist has only one, its records are counted with that infrataxon.
#
# The reporting status and the first and last reports of a taxon are never kept by hand, but found afresh from the records which now
# have its name. So a record since identified as something else no longer counts for the taxon under which it was first reported.
# Left out are records which a curator has set aside, and those of planted or cultivated plants.
#   Reporting.Status   confirmed if reported both before and since recentYear of ../../bioreportr.yaml, reported if only before, new and
#                      the year if only since, or no record. An undated record counts as before, but for one of iNaturalist, which counts
#                      as neither. An infrataxon whose species was reported before is not new, since that may have been the same plant
#   Collected.Reported..y.m.d. ... Accession.Number   the earliest record of any source but iNaturalist. An undated one comes
#                                                  before those since recentYear
#   First.Observed, Observer, iNaturalist.Link     the earliest observation on iNaturalist
#   Last.Reported ... Last.Record                  the latest record of all
# With Rscript, run from this script's directory.

if (rstudioapi::isAvailable()) setwd(dirname(rstudioapi::getActiveDocumentContext()$path))

suppressMessages({ library(dplyr); library(stringr) })
source("../../scripts/review_key.R")
source("../../scripts/curatorial_rules.R")

read_text <- function(path) {
  x <- as.data.frame(readr::read_csv(path, col_types = readr::cols(.default = "c"), show_col_types = FALSE, name_repair = "minimal"))
  x[] <- lapply(x, function(v) ifelse(is.na(v), "", str_squish(v)))
  x
}
first_of <- function(v) c(v[v != ""], "")[1]
listed <- function(v, sep = "; ") paste(unique(v[v != ""]), collapse = sep)

vascular.dir <- ".."
key <- read_text(file.path(vascular.dir, "keys/common_review_key.csv"))
summaries <- sort(list.files("../summaries/archive", "^Tracheophyta_summary_\\d{4}-\\d{2}-\\d{2}\\.csv$", full.names = TRUE))
checklist <- read_text("../summaries/Tracheophyta_summary.csv")
# The last description of each taxon in the older summaries, for one taken off the checklist since which has no records to describe it
earlier <- bind_rows(lapply(rev(summaries), function(file) {
  x <- read_text(file)
  names(x) <- make.names(names(x), unique = TRUE)
  x[c("Taxon", "ID", "Common.Name", "Family")]
})) %>% distinct(Taxon, .keep_all = TRUE)
records <- bind_rows(lapply(c("consolidated", "not_on_summary"), function(part)
  read_text(file.path(vascular.dir, "synthesized", paste0("Galiano_Island_vascular_plant_records_", part, ".csv")))))
iNat <- read_text(tail(sort(list.files("../../big_data", "^Galiano_Union_Catalogue_.*-assigned\\.csv$", full.names = TRUE)), 1))

# The decision on each name, for every source: the reviewers' answer, or else an acceptance, or else any other. Those in question
# hold until they are answered, but for a swap to a name which is not accepted, which leaves the name undecided

decisions <- key %>% filter(action != "note", source == "", recordID == "", status != "superseded")
accepted <- unique(decisions$name[decisions$action == "accept"])
decisions <- decisions %>%
  mutate(name = ifelse(name %in% accepted, name, str_remove(name, " sp\\.$")),
         rank = case_when(step == "review sheet" ~ 1, action == "accept" ~ 2, status == "standing" & action != "undecided" ~ 3, TRUE ~ 4)) %>%
  arrange(name, rank, desc(date))
questions <- decisions %>% filter(question != "") %>% group_by(name) %>% summarise(question = listed(question), .groups = "drop")
decisions <- decisions %>% distinct(name, .keep_all = TRUE)

is.infrataxon <- str_detect(accepted, " (ssp|var)\\. ")
infrataxa <- split(accepted[is.infrataxon], word(accepted[is.infrataxon], 1, 2))
infrataxa <- infrataxa[!names(infrataxa) %in% accepted]
single <- unlist(infrataxa[lengths(infrataxa) == 1])

# Follow the swaps of the key to the name which each now has, for as long as one leads to another
current_name <- function(name) {
  for (i in 1:5) {
    at <- match(name, decisions$name)
    swap <- !name %in% accepted & !is.na(at) & decisions$action[at] == "rename"
    name <- ifelse(swap, decisions$newName[at], name)
  }
  held <- decisions$name[decisions$action == "hold at species"]
  ifelse(name %in% names(single) & !name %in% held, unname(single[name]), name)
}

# Each record is counted under one name. One rejected by the curator, for its source or for every source, stays under its own
# name, since what it was is not known; any other is counted under the current name, if that is decided

records <- records %>%
  # An iNaturalist observation goes by its number here, rather than its address
  mutate(occurrenceID = str_remove(occurrenceID, "^https?://www\\.inaturalist\\.org/observations/"),
         rejected = str_detect(identificationRemarks, "taxon key: |curator's decision for this source: ") & !scientificName %in% accepted,
         set.aside = str_detect(identificationRemarks, "curator's decision for this record: DELETE"),
         renamed = str_detect(identificationRemarks, "curator's decision for this record: rename"),
         current = current_name(scientificName),
         decided = current %in% c(accepted, names(infrataxa), decisions$name[decisions$action != "undecided"]),
         Taxon = ifelse(rejected | !decided, scientificName, current),
         day = ifelse(str_detect(eventDate, "^\\d{4}"), str_extract(eventDate, "^\\d{4}(-\\d{2}(-\\d{2})?)?"), ""),
         graded = datasetName == "iNaturalist" & occurrenceID %in% iNat$id[iNat$quality_grade == "research"],
         origin = case_when(datasetName == "iNaturalist" ~ "iNaturalist", datasetName != "" ~ datasetName, TRUE ~ institutionCode))

counted <- records %>% mutate(day = ifelse(set.aside, "", day)) %>% group_by(Taxon) %>% summarise(
  taxon_rank = first_of(taxonRank), record_family = first_of(family), record_ID = first_of(taxonID[scientificName == Taxon]),
  n_total = sum(!set.aside), n_research_grade = sum(graded & !set.aside), n_need_id = sum(datasetName == "iNaturalist" & !graded & !set.aside), n_specimens = sum(basisOfRecord == "PreservedSpecimen" & !set.aside),
  n_sources = n_distinct(origin[!set.aside]), n_cultivated = sum(degreeOfEstablishment == "cultivated" & !set.aside), n_set_aside = sum(set.aside),
  first_record_date = { d <- day[day != ""]; if (length(d) > 0) min(d) else "" }, last_record_date = { d <- day[day != ""]; if (length(d) > 0) max(d) else "" },
  all_rejected = all(rejected | set.aside), remarks = listed(str_remove(identificationRemarks[rejected | set.aside], "^.*(taxon key|curator's decision for this (source|record)): (DELETE: )?")),
  reported_as = listed(c(str_replace_all(verbatimIdentification[!renamed], ";", ","), scientificName)), .groups = "drop")

# The name under which a single record was reported before a curator renamed it is not one by which its new taxon is known, or
# other records of that name would follow it. It is listed there only if it is found nowhere else, so that none is lost
elsewhere <- unlist(str_split(c(counted$reported_as, counted$Taxon, key$name), "; "))
former <- records %>% filter(renamed) %>% mutate(name = str_replace_all(verbatimIdentification, ";", ",")) %>%
  filter(!name %in% elsewhere) %>% group_by(Taxon) %>% summarise(former = listed(name), .groups = "drop")
counted <- counted %>% left_join(former, by = "Taxon") %>%
  mutate(reported_as = ifelse(is.na(former), reported_as, paste(reported_as, former, sep = "; "))) %>% select(-former)

# The reporting status and the first and last reports of each taxon, from the records which now have its name

recent.year <- yaml::read_yaml("../../bioreportr.yaml")$settings$recentYear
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
  mutate(before = Taxon %in% reported.before | (str_detect(Taxon, " (ssp|var)\\. ") & word(Taxon, 1, 2) %in% intersect(reported.before, names(infrataxa))),
         since = coalesce(since, FALSE),
         Reporting.Status = case_when(before & since ~ "confirmed", since ~ paste("new", first.year), before ~ "reported", TRUE ~ "no record")) %>%
  select(Taxon, Reporting.Status) %>%
  left_join(first.reports, by = "Taxon") %>% left_join(first.observations, by = "Taxon") %>% left_join(last.reports, by = "Taxon") %>%
  mutate(across(everything(), ~ coalesce(.x, "")))

# Every name with a record, an acceptance or a decision to exclude it

excluding <- c("reject", "not established", "planted")
names.all <- union(counted$Taxon, c(accepted, decisions$name[decisions$action %in% excluding]))
known.as <- key %>% filter(action == "rename", source == "", recordID == "", status != "superseded") %>%
  mutate(Taxon = current_name(newName)) %>% group_by(Taxon) %>% summarise(known_as = listed(name), .groups = "drop")
notes <- key %>% filter(action == "note", status != "superseded") %>% group_by(Taxon = name) %>% summarise(Notes = listed(reason, " | "), .groups = "drop")
on.records <- key %>% filter(recordID != "", action != "note", !status %in% c("superseded", "open")) %>% group_by(Taxon = current_name(name)) %>%
  summarise(record_decisions = listed(str_replace(str_squish(paste0(recordID, " ", action, " ", newName, ": ", reason)), " : ", ": "), " | "), .groups = "drop")
above <- c("genus", "subgenus", "section", "subsection", "family", "subfamily", "tribe", "subtribe", "order", "class", "subphylum", "phylum")

working <- data.frame(Taxon = names.all) %>%
  left_join(counted, by = "Taxon") %>% left_join(known.as, by = "Taxon") %>% left_join(notes, by = "Taxon") %>% left_join(on.records, by = "Taxon") %>%
  left_join(decisions %>% select(Taxon = name, action, decisionID, key_reason = reason, decided_by = decidedBy, decided_on = date), by = "Taxon") %>%
  left_join(questions, by = c("Taxon" = "name")) %>%
  mutate(across(c(n_total, n_research_grade, n_need_id, n_specimens, n_sources, n_cultivated, n_set_aside), ~ coalesce(.x, 0L)), all_rejected = coalesce(all_rejected, FALSE),
         across(where(is.character), ~ coalesce(.x, "")),
         decision = case_when(
           action == "accept" ~ "accepted",
           action == "reject" ~ "rejected",
           action %in% c("not established", "planted") ~ "not established",
           action == "hold at species" | Taxon %in% names(infrataxa) ~ "held at species",
           action == "hold at genus" | taxon_rank %in% above | !str_detect(Taxon, " ") ~ "above species",
           all_rejected ~ "rejected",
           TRUE ~ "undecided"),
         goes_to = recode(decision, accepted = "checklist", rejected = "excluded", `not established` = "excluded", undecided = "under review", .default = "records only"),
         reason = case_when(decision %in% c("rejected", "not established") ~ ifelse(key_reason != "", key_reason, remarks),
                            decision == "held at species" & Taxon %in% names(infrataxa)[lengths(infrataxa) > 1] ~ "the checklist has more than one of its infrataxa",
                            TRUE ~ key_reason),
         question = ifelse(decision == "accepted" & n_total == 0 & n_set_aside > 0, str_remove(paste0(question, "; every record of it is set aside: still accepted?"), "^; "), question),
         question = ifelse(decision == "accepted" & n_total == 0 & n_set_aside == 0, str_remove(paste0(question, "; no record now has this name: still accepted?"), "^; "), question),
         question = ifelse(decision == "accepted" & n_total > 0 & n_cultivated == n_total, str_remove(paste0(question, "; every record of it is of a cultivated plant: still accepted?"), "^; "), question))

row <- match(working$Taxon, checklist$Taxon)
from_checklist <- function(column) coalesce(checklist[[column]][row], "")
before <- match(working$Taxon, earlier$Taxon)
or_earlier <- function(value, column) coalesce(na_if(coalesce(value, ""), ""), na_if(earlier[[column]][before], "NA"), "")
common <- iNat$common_name[match(working$Taxon, iNat$scientific_name)]
working <- working %>% mutate(
  ID = ifelse(is.na(row), or_earlier(record_ID, "ID"), from_checklist("ID")),
  common_name = ifelse(is.na(row), or_earlier(common, "Common.Name"), from_checklist("Common.Name")),
  family = ifelse(is.na(row), or_earlier(record_family, "Family"), from_checklist("Family")),
  introduction_status = ifelse(from_checklist("Origin") %in% c("native", "exotic"), from_checklist("Origin"), ""),
  is_doubtful = ifelse(decision == "rejected", "yes", ""), is_persisting_or_waif = ifelse(decision == "not established" & action != "planted", "yes", ""),
  is_planted = ifelse(action == "planted", "yes", ""), review_status = ifelse(decision == "undecided", "remaining", "complete"),
  verbatim_taxon_name = mapply(function(a, b, own) listed(setdiff(c(str_split_1(a, "; "), str_split_1(b, "; ")), own)), reported_as, known_as, Taxon)) %>%
  weigh_evidence(read_bc_ranks(file.path("../../big_data", yaml::read_yaml("../../bioreportr-prep.yaml")$data$conservationRanks)), .$n_need_id,
                 held = with(read_text("../../scripts/taxon_questions.csv"), name[held == "name, origin and status"])) %>%
  select(all_of(working_list_columns)) %>%
  arrange(match(goes_to, c("checklist", "under review", "excluded", "records only")), Taxon)

# Filter the lists from it

new <- setdiff(working$Taxon[working$goes_to == "checklist"], checklist$Taxon)
gone <- setdiff(checklist$Taxon, working$Taxon[working$goes_to == "checklist"])
described <- working %>% filter(Taxon %in% new) %>% transmute(Taxon, Common.Name = common_name, Kingdom = "Plantae", Phylum = "Tracheophyta", Family = family, ID)
filtered <- list(
  checklist = bind_rows(checklist %>% filter(!Taxon %in% gone), described) %>% left_join(reports, by = "Taxon") %>%
    relocate(Notes, ID, .after = last_col()) %>% arrange(Taxon),
  excluded_taxa = working %>% filter(goes_to == "excluded"),
  under_review = working %>% filter(goes_to == "under review") %>% arrange(match(to_review, c("yes", "maybe")), desc(n_total), Taxon))

# Every record is counted once, every name has one row, and no species is listed beside its infrataxa

stopifnot(sum(working$n_total) + sum(working$n_set_aside) == nrow(records), !duplicated(working$Taxon), setequal(filtered$checklist$Taxon, working$Taxon[working$goes_to == "checklist"]),
          !word(filtered$checklist$Taxon[str_detect(filtered$checklist$Taxon, " (ssp|var)\\. ")], 1, 2) %in% filtered$checklist$Taxon)

# What has changed in the reports since the last run, e.g. as observations are identified anew

last.file <- "../working_list/Galiano_Tracheophyta_checklist.csv"
if (file.exists(last.file)) {
  last <- read_text(last.file)
  for (column in intersect(names(reports)[-1], names(last))) {
    was <- last[[column]][match(filtered$checklist$Taxon, last$Taxon)]
    now <- filtered$checklist[[column]]
    i <- which(!is.na(was) & was != now)
    if (length(i) > 0) message(column, " changed for ", length(i), ": ", paste0(filtered$checklist$Taxon[i], " (", was[i], " -> ", now[i], ")", collapse = ", "))
  }
}

write_list <- function(x, name) write.csv(x, file.path("../working_list", paste0("Galiano_Tracheophyta_", name, ".csv")), row.names = FALSE, na = "")
write_list(working, "working_list")
for (name in names(filtered)) write_list(filtered[[name]], name)

message(nrow(working), " names, ", nrow(records), " records")
print(working %>% group_by(goes_to, decision) %>% summarise(names = n(), records = sum(n_total), .groups = "drop") %>% as.data.frame(), row.names = FALSE)
unsupported <- working$Taxon[working$goes_to == "checklist" & str_detect(working$question, "still accepted")]
if (length(unsupported) > 0) message("On the checklist without a record of a wild plant: ", paste(unsupported, collapse = ", "))
if (length(new) > 0) message("New to the checklist, to be described: ", paste(new, collapse = ", "))
if (length(gone) > 0) message("No longer on the checklist: ", paste(gone, collapse = ", "))
