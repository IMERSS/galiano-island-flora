# Pool the curators' decisions and notes on the island's vascular plants, kept in a file for each step of the workflow, into
# one common review key with one row for each decision or note. None of the files it is made from is changed. The working list,
# Tracheophyta_working_list.R, takes every decision from this key.
#
# Input:  ../keys/vascular_plant_taxon_key_2024.csv      synonyms and rejected names, for every source
#         ../keys/source_name_decisions.csv              what one source meant by a name
#         ../keys/taxon_key_to_decide_2026-12-24.csv     rows of the taxon key still in question
#         ../keys/Galiano_Tracheophyta_taxon_rule_log.csv   the rules of the review cycles
#         ../summaries/Tracheophyta_summary.csv                    the taxa accepted, and their Notes; those in archive/ give the dates
#         ../keys/record_decisions_applied.csv           decisions on single records, as the consolidation applied them: they are
#                                                        made in ../keys/record_decisions.csv
#         ../../static/curation/taxa.csv, observations.csv   the community's notes, from the website
#         ../synthesized/Galiano_Island_vascular_plant_records_not_on_summary.csv   for the names reported but not yet decided
#         ../keys/names_to_review.csv                    what iNaturalist makes of those names
#         ../keys/BC_non_established_plants.csv          E-Flora BC's list of plants not established in the province: any of them on the
#                                                        checklist is a candidate for removal, so is asked of, but stays until a
#                                                        curator decides. One to keep has the reason in Kept.On.Checklist
#         ../keys/review_sheet_answered.csv              the reviewers' answers, collected from the review list, once there are any
# Output: ../keys/common_review_key.csv            every decision and note
#         ../keys/review_sheet.csv                 the open questions on names, from which write_review_workbook.R makes the list
#                                                  which the reviewers fill in
#
# The review is of names alone. A question on a single record is open in the key, but is never put in the review sheet: it is closed
# by any decision on that record in ../keys/record_decisions.csv, a note included.
#
# Columns of the key:
#   name, taxonID     what it is about; source or recordID, if it holds for one source or one record alone
#   action            what is done: accept, rename, reject, not established, planted, hold at genus, hold at species - undecided, for a
#                     name reported at species or below on which there is no decision yet - or note, if nothing is done
#                     On a single record: rename, reject, planted, not planted, move, redate, questionable or note
#   newName           the name given by a rename - or to a single record, its new position or date
#   reason            the curator's own words, unchanged - the reason for the action, or the note itself
#   topic, goesTo     what a note is about, suggested from its words, and so the step of the workflow it bears on
#   decidedBy, date   as signed. A checklist note has the date of the first summary which holds it
#   step              where it was made: consolidation, review, checklist, record, website or review sheet
#   status            standing, open (question says why), superseded, or
#                     against rule: it gives an infrataxon to a name reported only to species, where the checklist has more than one
# A reviewer's answer is one of these actions, or: keep, for the decision as it stands; or in progress, which leaves the question open.
# A note from the website is always open: it is for a curator to act on, and changes nothing itself.
# Run from this script's directory.

source("source_file_functions.R")

site.dir <- "../.."
read_blank <- function(path) { x <- read_text_csv(path); x[] <- lapply(x, blank); x }
read_if <- function(path) if (file.exists(path)) read_blank(path) else data.frame()
binomial <- function(x) str_detect(x, "^\\S+ [a-zë-]+$")

key <- read_blank("../keys/vascular_plant_taxon_key_2024.csv")
by.source <- read_blank("../keys/source_name_decisions.csv")
to.decide <- read_blank("../keys/taxon_key_to_decide_2026-12-24.csv")
rules <- read_blank("../keys/Galiano_Tracheophyta_taxon_rule_log.csv")
summary.file <- "../summaries/Tracheophyta_summary.csv"
summaries <- sort(list.files("../summaries/archive", "^Tracheophyta_summary_\\d{4}-\\d{2}-\\d{2}\\.csv$", full.names = TRUE))
checklist <- read_blank(summary.file)

action_of <- function(target, note) case_when(
  str_detect(note, "genus") & target == "" ~ "hold at genus",
  str_detect(note, "(?i)^hold at species|unresolved infrataxon") ~ "hold at species",
  str_detect(note, "(?i)non-established; planted\\b") ~ "planted",
  str_detect(note, "(?i)non-established") ~ "not established",
  target == "" ~ "reject",
  TRUE ~ "rename")

from.key <- key %>% transmute(name = Taxon, action = action_of(Matched.Taxon, Critical.Note),
  newName = ifelse(action == "hold at species" & Taxon == Matched.Taxon, "", Matched.Taxon), reason = str_remove(Critical.Note, "^(DELETE|hold at species):\\s*"), step = "consolidation", keptIn = "vascular_plant_taxon_key_2024.csv")
from.sources <- by.source %>% transmute(name = Taxon, source, action = action_of(Matched.Taxon, Critical.Note), newName = Matched.Taxon,
  reason = str_remove(Critical.Note, "^DELETE:\\s*"), step = "consolidation", keptIn = "source_name_decisions.csv")
from.rules <- rules %>% mutate(target = ifelse(Curator.Decision == "SYNONYM", str_remove(Curator.Notes, "^Syn\\.\\s*"), "")) %>%
  transmute(name = Taxon, action = action_of(target, Curator.Notes), newName = target, reason = ifelse(target == "", Curator.Notes, ""),
            step = "review", keptIn = "Galiano_Tracheophyta_taxon_rule_log.csv")

# The notes of the summary, each with the date of the first archived summary which holds it, whatever its spacing, if any does. A note is removed
# by deleting it from the Notes of the summary: the archived summaries give only the dates
squash <- function(x) str_to_lower(str_remove_all(x, "[^[:alnum:]?]"))
notes <- bind_rows(lapply(summaries, function(f) read_blank(f)[c("Taxon", "Notes")] %>%
  transmute(name = Taxon, reason = Notes, date = str_extract(basename(f), "\\d{4}-\\d{2}-\\d{2}")))) %>%
  filter(!reason %in% c("", "NA")) %>% mutate(text = squash(reason))
first.seen <- notes %>% group_by(text) %>% summarise(date = min(date), .groups = "drop")
current <- checklist %>% filter(!Notes %in% c("", "NA")) %>%
  transmute(name = Taxon, reason = Notes, text = squash(Notes), step = "checklist", keptIn = basename(summary.file))
from.checklist <- current %>% left_join(first.seen, by = "text") %>% select(-text) %>% mutate(action = "note")

# Decisions on records, already applied by the consolidation. One which could not be is a question
on.records <- read_blank("../keys/record_decisions_applied.csv")
from.records <- on.records %>% transmute(name, source, recordID, action, newName = newValue, reason, decidedBy, date,
  step = "record", status = ifelse(applied == "no", "open", "standing"), question = ifelse(applied == "no", paste0("not applied: ", problem, ". Which record is meant?"), ""), keptIn = "record_decisions.csv")

# Every taxon of the checklist is an acceptance, dated by the first archived summary which holds it, if any does
accepted.since <- bind_rows(lapply(summaries, function(f) data.frame(name = read_blank(f)$Taxon, date = str_extract(basename(f), "\\d{4}-\\d{2}-\\d{2}")))) %>%
  group_by(name) %>% summarise(date = min(date), .groups = "drop")
from.acceptances <- checklist %>% transmute(name = Taxon, taxonID = ID, action = "accept", step = "checklist", keptIn = basename(summary.file)) %>%
  left_join(accepted.since, by = "name")

# Whether E-Flora BC lists a name as not established in the province, by its own name for it or the one adopted for that. An infrataxon
# goes with its species
unmarked <- function(x) str_squish(str_replace_all(str_remove_all(x, "\\b(ssp|subsp|var|f)\\."), " x ", " × "))
not.established <- read_blank("../keys/BC_non_established_plants.csv")
listed.as <- function(names) sapply(names, function(name) {
  n <- unmarked(name)
  at <- which(unmarked(not.established$Taxon) == n | unmarked(not.established$Name.Adopted) == n)
  if (length(at) == 0 && str_detect(name, " (ssp|var)\\. ")) at <- which(unmarked(not.established$Taxon) == word(n, 1, 2) | unmarked(not.established$Name.Adopted) == word(n, 1, 2))
  if (length(at) == 0 || any(not.established$Kept.On.Checklist[at] != "")) return("")
  as <- not.established$Taxon[at]
  if (n %in% unmarked(as)) "E-Flora BC lists it as not established in BC" else paste0("E-Flora BC lists it, as ", paste(as, collapse = " and "), ", as not established in BC")
}, USE.NAMES = FALSE)
from.acceptances <- from.acceptances %>% mutate(listed = listed.as(name), status = ifelse(listed == "", "", "open"),
  question = ifelse(listed == "", "", paste0(listed, ": keep it on the checklist, or exclude it?"))) %>% select(-listed)

# Every name reported at species or below on which no step has decided is a question, with what is known to help: the taxon of the
# checklist whose notes say that it was reported so, which iNaturalist has it under, or whose spelling is a letter away
decided.names <- str_remove(c(from.key$name, from.rules$name, checklist$Taxon), " sp\\.$")
# A name of which every record is of a cultivated plant is decided by its records: it is planted, until any step decides otherwise
others <- read_blank("../synthesized/Galiano_Island_vascular_plant_records_not_on_summary.csv") %>%
  mutate(rejected = str_detect(identificationRemarks, "taxon key: |curator's decision for this source: |curator's decision for this record: DELETE")) %>%
  filter(!rejected, str_detect(scientificName, " "), taxonRank %in% c("species", "subspecies", "variety", "hybrid", "complex"),
         !scientificName %in% decided.names) %>%
  group_by(scientificName) %>% summarise(records = n(), cultivated = all(degreeOfEstablishment == "cultivated"), .groups = "drop")
from.cultivated <- others %>% filter(cultivated) %>% transmute(name = scientificName, action = "planted", step = "consolidation", status = "standing",
  reason = "known only from plants marked as captive or cultivated on iNaturalist", keptIn = "Galiano_Island_vascular_plant_records_not_on_summary.csv")
others <- others %>% filter(!cultivated)
named.in.notes <- function(n) checklist$Taxon[str_detect(str_replace_all(checklist$Notes, "(ssp|var)\\. ?", "\\1. "), paste0("(?i)(reported (as|syn\\.?)|syn\\.) ?(syn\\. ?)?", str_escape(n), "(?! (ssp|var)\\.|[a-z])"))]
iNaturalist <- read_blank("../keys/names_to_review.csv")
spelled <- unique(c(checklist$Taxon, word(checklist$Taxon, 1, 2)))
hint <- function(n) {
  other <- setdiff(iNaturalist$iNaturalistName[iNaturalist$name == n], c("", n))
  noted <- named.in.notes(n)
  close <- spelled[adist(n, spelled)[1, ] == 1]
  paste(c(if (length(noted) > 0) paste0("the notes of ", paste(noted, collapse = " and "), " say that it was reported so"),
          if (length(other) > 0) paste0("iNaturalist has it as ", paste(other, collapse = " or "), ifelse(any(other %in% checklist$Taxon), ", on the checklist", "")),
          if (length(close) > 0) paste0("a misspelling of ", paste(close, collapse = " or "))), collapse = "; ")
}
undecided <- others %>% transmute(name = scientificName, action = "undecided", step = "consolidation", status = "open",
  question = paste0("not yet decided (", records, ifelse(records == 1, " record", " records"), "): accept, exclude, or another name?"),
  keptIn = "Galiano_Island_vascular_plant_records_not_on_summary.csv")
# So is a name which the taxon key gives to others, but on which nothing has been decided itself
given <- from.key %>% filter(action == "rename", str_detect(newName, " "), !str_remove(newName, " sp\\.$") %in% c(decided.names, undecided$name, from.cultivated$name)) %>% distinct(newName)
undecided <- bind_rows(undecided, given %>% transmute(name = newName, action = "undecided", step = "consolidation", status = "open",
  question = "not yet decided (only given by the taxon key): accept, exclude, or another name?", keptIn = "vascular_plant_taxon_key_2024.csv"))
hints <- sapply(undecided$name, hint)
listings <- listed.as(undecided$name)
undecided$question <- paste0(undecided$question, ifelse(listings == "", "", paste0(" ", listings, ".")), ifelse(hints == "", "", paste0(" Perhaps: ", hints)))

community <- function(file, reason_of) {
  x <- read_if(file.path(site.dir, "static/curation", file))
  if (nrow(x) == 0) return(data.frame())
  x %>% transmute(name = taxonName, taxonID = taxonId, recordID = if ("recordId" %in% names(x)) str_remove(recordId, "^https?://www\\.inaturalist\\.org/observations/") else "", action = "note",
    reason = reason_of(x), decidedBy = author, date = str_sub(submitted, 1, 10), step = "website", status = "open",
    question = paste0("from the community: is there anything to act on?", ifelse(str_detect(recordID, "^#"), " The record has no ID on the website: which one is meant?", "")), keptIn = file)
}
votes <- function(x) str_squish(paste(ifelse(x$type == "taxonomy", "", paste0("present: ", x$present, ", planted: ", x$planted, ", waif: ", x$waif, ".")), x$comment))
moved <- function(x) str_squish(paste(ifelse(x$lat == "", "", paste0("position corrected to ", x$lat, ", ", x$long, ".")), x$comment))

on.website <- bind_rows(community("taxa.csv", votes), community("observations.csv", moved))
if (nrow(on.website) > 0) {
  closed <- on.website$recordID != "" & on.website$recordID %in% on.records$recordID
  on.website$status[closed] <- "superseded"
  on.website$question[closed] <- ""
}
pooled <- bind_rows(from.acceptances, from.key, from.sources, from.rules, from.cultivated, undecided, from.checklist, from.records, on.website)
for (column in setdiff(c("taxonID", "source", "recordID", "decidedBy", "status", "question"), names(pooled))) pooled[[column]] <- ""
pooled[] <- lapply(pooled, blank)

# The curators' signatures, in the notes and in the reasons
initials <- c(QC = "Quentin Cronk", HJ = "Harvey Janszen", AS = "Andrew Simon")
signed <- str_extract_all(pooled$reason, "(?<=[–—-] ?|\\(|[?!.\"”] )(QC|HJ|AS)(, ?(QC|HJ|AS))*(?=\\)|;|\\.|\\s*$)")
signers <- sapply(signed, function(s) paste(unique(initials[unlist(str_split(s, ", ?"))]), collapse = " | "))
decided <- str_match(pooled$reason, "\\(A\\. Simon, (\\d{4}-\\d{2}-\\d{2})\\)")[, 2]
pooled$decidedBy <- case_when(pooled$decidedBy != "" ~ pooled$decidedBy, !is.na(decided) ~ "Andrew Simon", TRUE ~ signers)
pooled$date <- ifelse(is.na(decided), pooled$date, decided)

# What a note is about, by its words, and the step it bears on: a suggestion, for a curator to correct
topics <- list(
  name = "(?i)reported as|reports? (syn|[A-Z])|\\bsyn\\b|synonym|misappl|misreport|annotated|sometimes called|recogni[sz]e|treatment|segregate|lists |sensu|collapse|\\b(var|ssp)\\.",
  identification = "\\?|(?i)confirm|unclear|uncertain|indeterminate|unresolved|in question|be checked|study needed|doubtful|problematic|likely mis|incorrectly|hybrid|if smaller",
  establishment = "(?i)adventive|waif|planted|garden|escape|persist|naturali[sz]|cultivat|introduced|extinct|extirpat|\\bremove\\b|weed|anthropogenic|not established|non-established|accidental",
  place = "Cove|Road|\\bRd|\\bBay\\b|\\bMt\\b|Mount |Ridge|Montague|Bellhouse|Stockade|Coon|Dionisio|Peninsula|Sticks|°|Lat:|DL-|L-?\\d\\d|(?i)\\bfield|marsh|\\bbog|shore|slope|\\blake\\b|meadow|roadside|\\bfen|beach|ruderal|ground|north end|pastures|open bluffs|moist|coastal|mountains",
  record = "V\\d{6}|(?i)voucher|specimen|collect|accession|GBIF|iNat|photo")
about <- sapply(topics, function(p) str_detect(pooled$reason, p))
is.note <- pooled$action == "note"
goes <- c(name = "taxon key", identification = "review", establishment = "checklist", place = "records", record = "records")
pooled$topic <- ifelse(is.note, apply(about, 1, function(a) paste(names(topics)[a], collapse = "; ")), "")
pooled$topic[is.note & pooled$topic == ""] <- "other"
pooled$goesTo <- ifelse(is.note, sapply(str_split(pooled$topic, "; "), function(t) paste(unique(na.omit(goes[t])), collapse = "; ")), "")

# What is open: rows in question, and decisions which differ. A name reported only to species keeps the one infrataxon of the
# checklist which it is given, but is held at species where the checklist has more than one: any row which gives it one of them
# goes against that rule, so is marked as such rather than asked of the reviewers
infrataxa <- word(checklist$Taxon[str_detect(checklist$Taxon, " (ssp|var)\\. ")], 1, 2)
several <- unique(infrataxa[duplicated(infrataxa)])
ask <- function(which, why, status = "open") {
  which <- which & !is.na(which)
  pooled$question[which] <<- ifelse(pooled$question[which] == "", why[which], paste(pooled$question[which], why[which], sep = "; "))
  pooled$status[which] <<- status
}
all.rows <- function(x) rep(x, nrow(pooled))
for.all <- !is.note & pooled$source == "" & pooled$recordID == ""
asked <- match(paste(pooled$name, pooled$newName), paste(to.decide$Taxon, to.decide$Matched.Taxon))
ask(for.all & binomial(pooled$name) & str_detect(pooled$newName, "^\\S+ \\S+ (ssp|var)\\. ") & word(pooled$newName, 1, 2) == pooled$name & pooled$name %in% several,
    all.rows("reported only to species, but given an infrataxon: to be held at species"), "against rule")
# A swap to a name missing from the checklist is no longer in question once the reviewers have decided on that name
answers <- read_if("../keys/review_sheet_answered.csv")
decided.on <- if (nrow(answers) > 0) answers$name[answers$answer != "in progress"]
ask(pooled$keptIn == "vascular_plant_taxon_key_2024.csv" & !is.na(asked) & !(str_detect(coalesce(to.decide$question[asked], ""), "^the summary has neither") & pooled$newName %in% decided.on),
    to.decide$question[asked])
differ <- pooled[for.all, ] %>% mutate(name = str_remove(name, " sp\\.$"), what = ifelse(action == "rename", newName, action)) %>%
  filter(what != paste(name, "sp.")) %>% distinct(name, what, step) %>% group_by(name) %>% filter(n_distinct(what) > 1) %>% summarise(what = paste0(step, ": ", what, collapse = " / "), .groups = "drop")
at <- match(str_remove(pooled$name, " sp\\.$"), differ$name)
ask(for.all & !is.na(at), paste0("decisions differ - ", differ$what[at]))
single <- infrataxa[!infrataxa %in% several]
decided.holds <- from.key$name[from.key$action == "hold at species" & str_detect(from.key$reason, "by the curator's decision")]
ask(for.all & pooled$action == "hold at species" & pooled$name %in% setdiff(single, decided.holds), all.rows("the checklist has only one of its infrataxa: hold it at species still?"))
pooled$status[pooled$status == ""] <- "standing"

pooled$taxonID <- ifelse(pooled$taxonID != "", pooled$taxonID, blank(checklist$ID[match(pooled$name, checklist$Taxon)]))
pooled$decisionID <- substr(sapply(with(pooled, paste(step, name, source, recordID, action, newName, reason, sep = "|")), rlang::hash), 1, 10)

columns <- c("decisionID", "name", "taxonID", "source", "recordID", "action", "newName", "reason", "topic", "goesTo", "decidedBy", "date",
             "step", "status", "question", "keptIn")
pooled <- pooled[columns]

# The reviewers' answers stand in place of the decisions which they answer, which are kept as superseded
if (nrow(answers) > 0) {
  answers <- answers %>% filter(answer != "in progress")
}
if (nrow(answers) > 0) {
  stopifnot(answers$answer %in% c("keep", "accept", "rename", "reject", "not established", "planted", "hold at genus"),
            answers$reviewer != "", answers$answer != "rename" | answers$answerNewName != "", !duplicated(answers$decisionID),
            !(answers$answer == "keep" & answers$action == "undecided"))
  gone <- setdiff(answers$decisionID, pooled$decisionID)
  if (length(gone) > 0) warning(length(gone), " answers are to rows no longer in the key")
  answers <- answers[answers$decisionID %in% pooled$decisionID, ]
  answered <- pooled[match(answers$decisionID, pooled$decisionID), ]
  kept <- answers$answer == "keep"
  # Reviewers sign with their initials
  signed <- sapply(str_split(answers$reviewer, ", ?"), function(s) paste(coalesce(unname(initials[s]), s), collapse = " | "))
  answered <- answered %>% mutate(action = ifelse(kept, action, answers$answer), newName = ifelse(kept, newName, answers$answerNewName),
    reason = ifelse(answers$answerReason == "", reason, answers$answerReason), decidedBy = signed, date = answers$answeredOn,
    step = "review sheet", status = "standing", question = "", keptIn = "review_sheet_answered.csv", decisionID = paste0(decisionID, "-a"))
  # An answer for every source also stands in place of any other decision on the name
  settled <- answered$name[answered$source == "" & answered$action != "note"]
  pooled$status[pooled$decisionID %in% answers$decisionID | (pooled$name %in% settled & pooled$source == "" & pooled$recordID == "" & pooled$action != "note")] <- "superseded"
  # A name reviewed goes on the checklist under the name it is given, if that is not there yet. A species given in place of it, of which
  # the checklist has subspecies or varieties, is never listed beside them
  new <- answered %>% filter(action == "rename", source == "", !str_remove(newName, " sp\\.$") %in% c(decided.names, infrataxa)) %>% distinct(newName, .keep_all = TRUE) %>%
    mutate(name = newName, action = "accept", newName = "", taxonID = "", decisionID = str_replace(decisionID, "-a$", "-n"))
  pooled <- bind_rows(pooled %>% mutate(status = ifelse(action == "undecided" & name %in% new$name, "superseded", status)), answered, new)
  # Answers given to two rows of one name must agree
  opposed <- answered %>% filter(source == "", action != "note") %>% mutate(what = ifelse(action == "rename", newName, action)) %>%
    group_by(name) %>% filter(n_distinct(what) > 1)
  if (nrow(opposed) > 0) warning("the reviewers' answers differ on: ", paste(unique(opposed$name), collapse = ", "))
}
stopifnot(!duplicated(pooled$decisionID))
pooled <- pooled %>% arrange(name, step)

write_source(pooled, "../keys/common_review_key.csv")
write_source(pooled %>% filter(status == "open", question != "", recordID == "") %>%
  select(decisionID, name, action, newName, reason, question, step, source),
  "../keys/review_sheet.csv")
on.one <- pooled %>% filter(recordID != "", status == "open")
if (nrow(on.one) > 0) message(nrow(on.one), " questions on single records, to be settled in record_decisions.csv, apart from the review of names: ", paste(on.one$recordID, on.one$name, collapse = "; "))
print(table(pooled$step, pooled$status))
