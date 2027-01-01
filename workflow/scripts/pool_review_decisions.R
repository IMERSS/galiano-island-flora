# Gather the decisions and notes on the island's vascular plants, kept in Galiano's own keys, into its common review key, one row for each - see
# scripts/review_key.R for its columns. None of the files it is made from is changed: change a decision in the file which keptIn names. The
# working list takes every decision from this key.
#
# Input, all of this project alone but for the last:
#   workflow/keys/vascular_plant_taxon_key_2024.csv      synonyms and rejected names, for every source
#   workflow/keys/source_name_decisions.csv              what one source meant by a name
#   workflow/keys/taxon_key_to_decide_2026-12-24.csv     rows of the taxon key still in question
#   workflow/keys/Galiano_Tracheophyta_taxon_rule_log.csv   the rules of the review cycles
#   workflow/summaries/Tracheophyta_summary.csv          the taxa accepted, and their Notes; those in archive/ give the dates
#   workflow/keys/record_decisions_applied.csv           the decisions on single records of workflow/keys/record_decisions.csv, as applied
#   static/curation                                      the community's notes, from the website
#   workflow/synthesized                                 the records not on the checklist, for the names reported but not yet decided
#   workflow/keys/names_to_review.csv                    what iNaturalist makes of those names
#   workflow/keys/BC_non_established_plants.csv          E-Flora BC's list of plants not established in the province: any on the checklist is a
#                                                        question, but stays until a curator decides. One to keep has the reason in Kept.On.Checklist
#   workflow/keys/review_sheet_answered.csv              the reviewers' answers, collected from the review list, once there are any. Each stands
#                                                        in place of any decision above on its name
#   scripts/taxon_names.csv, taxon_id_corrections.csv    the decisions on names which every project follows
# Output: workflow/keys/common_review_key.csv
#
# A question on a single record is open in the key, but never in the review list, which is of names alone: it is closed by any decision on that record
# in workflow/keys/record_decisions.csv, a note included.
# Run from the project's root, by workflow/run_workflow.R

suppressMessages({ library(dplyr); library(stringr) })
source("scripts/review_list.R")
source("scripts/curatorial_rules.R")

read_blank <- function(path) { x <- read_text(path); x[] <- lapply(x, function(v) str_squish(blank_text(v))); x }
binomial <- function(x) str_detect(x, "^\\S+ [a-zë-]+$")

key <- read_blank("workflow/keys/vascular_plant_taxon_key_2024.csv")
by.source <- read_blank("workflow/keys/source_name_decisions.csv")
to.decide <- read_blank("workflow/keys/taxon_key_to_decide_2026-12-24.csv")
rules <- read_blank("workflow/keys/Galiano_Tracheophyta_taxon_rule_log.csv")
summary.file <- "workflow/summaries/Tracheophyta_summary.csv"
summaries <- sort(list.files("workflow/summaries/archive", "^Tracheophyta_summary_\\d{4}-\\d{2}-\\d{2}\\.csv$", full.names = TRUE))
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

on.records <- record_decision_rows()

# Every taxon of the checklist is an acceptance, dated by the first archived summary which holds it, if any does
accepted.since <- bind_rows(lapply(summaries, function(f) data.frame(name = read_blank(f)$Taxon, date = str_extract(basename(f), "\\d{4}-\\d{2}-\\d{2}")))) %>%
  group_by(name) %>% summarise(date = min(date), .groups = "drop")
from.acceptances <- accepted_rows(checklist$Taxon, checklist$ID, basename(summary.file)) %>% left_join(accepted.since, by = "name")

# Every name reported at species or below on which no step has decided is a question, with what is known to help: the taxon of the
# checklist whose notes say that it was reported so, which iNaturalist has it under, or whose spelling is a letter away
decided.names <- str_remove(c(from.key$name, from.rules$name, checklist$Taxon), " sp\\.$")
undecided <- undecided_rows("workflow/synthesized/Galiano_Island_vascular_plant_records_not_on_summary.csv", decided.names)
named.in.notes <- function(n) checklist$Taxon[str_detect(str_replace_all(checklist$Notes, "(ssp|var)\\. ?", "\\1. "), paste0("(?i)(reported (as|syn\\.?)|syn\\.) ?(syn\\. ?)?", str_escape(n), "(?! (ssp|var)\\.|[a-z])"))]
iNaturalist <- read_blank("workflow/keys/names_to_review.csv")
spelled <- unique(c(checklist$Taxon, word(checklist$Taxon, 1, 2)))
hint <- function(n) {
  other <- setdiff(iNaturalist$iNaturalistName[iNaturalist$name == n], c("", n))
  noted <- named.in.notes(n)
  close <- spelled[adist(n, spelled)[1, ] == 1]
  paste(c(if (length(noted) > 0) paste0("the notes of ", paste(noted, collapse = " and "), " say that it was reported so"),
          if (length(other) > 0) paste0("iNaturalist has it as ", paste(other, collapse = " or "), ifelse(any(other %in% checklist$Taxon), ", on the checklist", "")),
          if (length(close) > 0) paste0("a misspelling of ", paste(close, collapse = " or "))), collapse = "; ")
}
# So is a name which the taxon key gives to others, but on which nothing has been decided itself
given <- from.key %>% filter(action == "rename", str_detect(newName, " "), !str_remove(newName, " sp\\.$") %in% c(decided.names, undecided$name)) %>% distinct(name = newName)
undecided <- bind_rows(undecided, given %>% mutate(action = "undecided", step = "consolidation", status = "open", keptIn = "vascular_plant_taxon_key_2024.csv",
  listed = not_established_in_bc("workflow/keys/BC_non_established_plants.csv", name),
  question = paste0("not yet decided (only given by the taxon key): accept, exclude, or another name?", ifelse(listed == "", "", paste0(" ", listed, ".")))) %>% select(-listed))
open <- undecided$status == "open"
hints <- sapply(undecided$name[open], hint)
undecided$question[open] <- paste0(undecided$question[open], ifelse(hints == "", "", paste0(" Perhaps: ", hints)))

pooled <- bind_rows(from.acceptances, from.key, from.sources, from.rules, undecided, from.checklist, on.records,
  community_notes(decided_records = on.records$recordID), decided_names(checklist$Taxon, checklist$ID))
for (column in setdiff(c("taxonID", "source", "recordID", "decidedBy", "status", "question"), names(pooled))) pooled[[column]] <- ""
pooled[] <- lapply(pooled, blank_text)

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
given <- if ("topic" %in% names(pooled)) pooled[c("topic", "goesTo")] else NULL
about <- sapply(topics, function(p) str_detect(pooled$reason, p))
is.note <- pooled$action == "note"
goes <- c(name = "taxon key", identification = "review", establishment = "checklist", place = "records", record = "records")
pooled$topic <- ifelse(is.note, apply(about, 1, function(a) paste(names(topics)[a], collapse = "; ")), "")
pooled$topic[is.note & pooled$topic == ""] <- "other"
pooled$goesTo <- ifelse(is.note, sapply(str_split(pooled$topic, "; "), function(t) paste(unique(na.omit(goes[t])), collapse = "; ")), "")

# A note which came with its topic keeps that
if (!is.null(given)) pooled[given$topic != "", c("topic", "goesTo")] <- given[given$topic != "", ]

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
answers.file <- "workflow/keys/review_sheet_answered.csv"
decided.on <- read_review_decisions(answers.file)$name
ask(pooled$keptIn == "vascular_plant_taxon_key_2024.csv" & !is.na(asked) & !(str_detect(coalesce(to.decide$question[asked], ""), "^the summary has neither") & pooled$newName %in% decided.on),
    to.decide$question[asked])
differ <- pooled[for.all, ] %>% mutate(name = str_remove(name, " sp\\.$"), what = ifelse(action == "rename", newName, action)) %>%
  filter(what != paste(name, "sp.")) %>% distinct(name, what, step) %>% group_by(name) %>% filter(n_distinct(what) > 1) %>% summarise(what = paste0(step, ": ", what, collapse = " / "), .groups = "drop")
at <- match(str_remove(pooled$name, " sp\\.$"), differ$name)
ask(for.all & !is.na(at), paste0("decisions differ - ", differ$what[at]))
single <- infrataxa[!infrataxa %in% several]
# A curator has settled those signed, but for the reason which the key gives every one alike, since its cleaning of 24 December 2026
decided.holds <- from.key$name[from.key$action == "hold at species" & str_detect(from.key$reason, "\\(A\\. Simon, ") & !str_detect(from.key$reason, "^infrataxon not given")]
ask(for.all & pooled$action == "hold at species" & pooled$name %in% setdiff(single, decided.holds), all.rows("the checklist has only one of its infrataxa: hold it at species still?"))
pooled$taxonID <- ifelse(pooled$taxonID != "", pooled$taxonID, blank_text(checklist$ID[match(pooled$name, checklist$Taxon)]))

pooled <- pooled %>% apply_review_answers(answers.file) %>% finish_review_key()
write.csv(pooled, "workflow/keys/common_review_key.csv", row.names = FALSE)
on.one <- pooled %>% filter(recordID != "", status == "open")
if (nrow(on.one) > 0) message(nrow(on.one), " questions on single records, to be settled in record_decisions.csv, apart from the review of names: ", paste(on.one$recordID, on.one$name, collapse = "; "))
print(table(pooled$step, pooled$status))
