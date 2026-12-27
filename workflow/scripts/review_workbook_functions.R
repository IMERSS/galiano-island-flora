# What write_review_workbook.R and collect_review_answers.R share: the review list's columns and rows, and what a row says once a
# reviewer has filled it in.
#
# The review list is keys/Galiano_Tracheophyta_review_list.xlsx, in the format of the review worksheet of Emma Menchions'
# checklist-catalogue-alignment-workflow, so that reviewers of either region work in the same way: the same columns in the same order,
# one row for each name. link_name is the name in question, as reported, and taxon_name the name which it is to have. A row says:
#
#   review_status   flags                                    taxon_name                    decision
#   complete        none                                     as given                      accept - or keep, for a swap of the taxon key
#   complete        none                                     another name                  rename - or accept, if it is link_name again
#   complete        none                                     a genus alone                 hold at genus
#   complete        is_doubtful                              any                           reject
#   complete        is_persisting_or_waif, is_planted        any                           not established, planted
#   in progress     any                                      any                           none yet: it stays open, with all that is filled in

source("source_file_functions.R")

workbook.file <- "../keys/Galiano_Tracheophyta_review_list.xlsx"
answers.file <- "../keys/review_sheet_answered.csv"
read_blank <- function(path) { x <- read_text_csv(path); x[] <- lapply(x, blank); x }

list.columns <- c("review_status", "TO_REVIEW", "taxon_name", "is_doubtful", "is_persisting_or_waif", "is_planted", "critical_comments", "reviewed_by",
  "original_comment", "HJ_comment", "FPNW_comment", "revised_comment", "link_name", "confidence", "provenance_status", "n_total", "n_research_grade",
  "n_preserved_specimen", "n_human_observation", "n_unspecified", "per_needs_id", "regionally_confirmed", "introduction_status",
  "first_record_date", "first_record_observer", "first_record_source", "first_record_id", "first_record_location",
  "last_record_date", "last_record_observer", "last_record_source", "last_record_id", "last_record_location",
  "provincial_conservation_status", "national_conservation_status", "global_conservation_status", "verbatim_taxon_name", "found_in_cat",
  "found_in_cat_research_grade", "common_name", "family", "taxon_rank", "link_taxon_id", "annotation_status", "hj_additions_deletions",
  "proposed_categorical_abundance_2026", "trend_1970_to_2026")
flags <- c("is_doubtful", "is_persisting_or_waif", "is_planted")
statuses <- c("remaining", "in progress", "complete")

# Reviewers' notes are kept one to a line in critical_comments, each closed by its reviewer's initials. Those closed by this are the
# workflow's own, and say what is in question. In the csv files, which have no lines within a field, they are parted by ' | '
automatic <- "(Automatic)"
to_lines <- function(x) str_replace_all(x, fixed(" | "), "\n")
own_notes <- function(x) sapply(str_split(x, "\r?\n"), function(lines) paste(str_squish(lines[!str_ends(str_squish(lines), fixed(automatic)) & str_squish(lines) != ""]), collapse = " | "))

# The answers so far, one row for each name
read_answers <- function() if (file.exists(answers.file)) read_blank(answers.file) else
  data.frame(decisionID = character(), name = character(), action = character(), newName = character(), reason = character(), question = character(), step = character(),
             source = character(), answer = character(), answerNewName = character(), is_doubtful = character(), is_persisting_or_waif = character(), is_planted = character(),
             answerReason = character(), reviewer = character(), answeredOn = character())

# The rows of the list: every open question on a name, and every one already answered. Decisions which differ on a name are one
# question. So are names which the taxon key gives to one missing from the checklist: only that one is asked of. An old note of the
# checklist is a question on the note rather than on the name, so has no place in this format, and is left in review_sheet.csv
questions <- function() {
  x <- bind_rows(read_blank("../keys/review_sheet.csv"), read_answers()) %>% distinct(decisionID, .keep_all = TRUE)
  x$Kind <- case_when(x$step == "website" ~ "community", x$action == "undecided" ~ "new", x$action == "note" ~ "old note", str_detect(x$question, "decisions differ") ~ "differ", TRUE ~ "check")
  given <- x$Kind == "check" & str_detect(x$question, "^the summary has neither") & x$newName %in% x$name[x$Kind == "new"]
  x$given.to <- ifelse(given, x$newName, "")
  x$proposed <- ifelse(x$action == "rename", x$newName, x$name)     # taxon_name, until a reviewer changes it
  x
}
asked <- function(x) x %>% filter(given.to == "", Kind != "old note", source == "") %>% distinct(name, .keep_all = TRUE)
