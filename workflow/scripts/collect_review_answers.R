# Collect what the reviewers have filled in in the review list, and keep it in the file from which the workflow takes it. It is the
# first thing run_workflow.R does, so to use the reviewers' answers it is enough to save the list and run the workflow.
#
# Input:  ../keys/Galiano_Tracheophyta_review_list.xlsx   as filled in - or a copy returned by a reviewer or downloaded from Google
#                                                         Sheets, given by its path: Rscript collect_review_answers.R path/to/copy.xlsx
# Output: ../keys/review_sheet_answered.csv               one row for each name reviewed, or in progress
#
# review_workbook_functions.R says how a row is read. A row changed since it was last collected takes the place of what it said, so a
# decision is revisited by changing its row. An untouched row whose question was settled elsewhere is passed over. Nothing
# is kept unless every row is valid: any which is not is named.
# Run from this script's directory.

source("review_workbook_functions.R")

path <- c(commandArgs(trailingOnly = TRUE), workbook.file)[1]
if (!file.exists(path)) {
  if (path != workbook.file) stop("there is no file ", path, call. = FALSE)
  message("no review list yet")
  quit(save = "no")
}
# Excel keeps a file beside a workbook for as long as it is open, and what is typed is not in the workbook until it is saved
if (file.exists(file.path(dirname(path), paste0("~$", basename(path))))) stop("the review list is open in Excel: save and close it, then run this again", call. = FALSE)

filled <- as.data.frame(suppressMessages(read_excel(path, 1, col_types = "text")))
missing <- setdiff(c("review_status", "taxon_name", flags, "critical_comments", "reviewed_by", "link_name"), names(filled))
if (length(missing) > 0) stop("the review list has no column ", paste(missing, collapse = ", "), call. = FALSE)
notes <- own_notes(ifelse(is.na(filled$critical_comments), "", filled$critical_comments))
filled[] <- lapply(filled, blank)
filled$where <- paste0("row ", seq_len(nrow(filled)) + 1)
filled$answerReason <- notes
filled[c("review_status", flags)] <- lapply(filled[c("review_status", flags)], str_to_lower)
filled <- filled[filled$link_name != "" | filled$review_status != "", ]

before <- read_answers()
known <- asked(questions())

# A question may be settled elsewhere since the list was written, e.g. by a change to the taxon key. Its row is then no longer in question,
# and leaves the list, unless something has been filled in there: that is never passed over
settled <- !filled$link_name %in% known$name & filled$review_status %in% c("remaining", "") & filled$answerReason == "" & filled$reviewed_by == "" &
  Reduce(`&`, lapply(flags, function(f) filled[[f]] == "")) & filled$link_name != ""
if (any(settled)) message("Settled since the list was written, so no longer in it: ", paste(filled$link_name[settled], collapse = ", "))
filled <- filled[!settled, ]

row <- match(filled$link_name, known$name)
earlier <- match(known$decisionID[row], before$decisionID)
flagged <- sapply(flags, function(f) filled[[f]] == "yes")
proposed <- known$proposed[row]
renamed <- filled$taxon_name != coalesce(proposed, "")

answers <- known[row, ] %>% select(any_of(setdiff(names(before), c("answer", "answerNewName", flags, "answerReason", "reviewer", "answeredOn")))) %>% mutate(
  answer = case_when(filled$review_status != "complete" ~ "in progress",
                     flagged[, "is_doubtful"] ~ "reject", flagged[, "is_persisting_or_waif"] ~ "not established", flagged[, "is_planted"] ~ "planted",
                     renamed & filled$taxon_name == filled$link_name ~ "accept",
                     renamed & str_detect(filled$taxon_name, "^\\S+( sp\\.)?$") ~ "hold at genus",
                     renamed ~ "rename",
                     known$Kind[row] == "new" | action == "accept" ~ "accept",
                     known$Kind[row] == "differ" ~ "rename",
                     TRUE ~ "keep"),
  answerNewName = ifelse(answer == "rename" | (answer == "in progress" & renamed), filled$taxon_name, ""),
  is_doubtful = filled$is_doubtful, is_persisting_or_waif = filled$is_persisting_or_waif, is_planted = filled$is_planted,
  answerReason = filled$answerReason, reviewer = filled$reviewed_by, where = filled$where, status = filled$review_status, link_name = filled$link_name, taxon_name = filled$taxon_name)

# What is new: a row filled in, and not as it was when last collected
said <- function(x) paste(x$answer, x$answerNewName, x$is_doubtful, x$is_persisting_or_waif, x$is_planted, x$answerReason, x$reviewer, sep = "|")
touched <- answers$status != "remaining" | renamed | rowSums(answers[flags] != "") > 0 | answers$answerReason != "" | answers$reviewer != "" | !is.na(earlier)
answers <- answers[touched & (is.na(earlier) | said(answers) != said(before[earlier, ])), ]

problems <- c()
check <- function(which, what) if (any(which)) problems <<- c(problems, paste0(answers$where[which], " (", answers$link_name[which], "): ", what))
check(is.na(answers$decisionID), "link_name is not that of a name in question: either it was changed, which it is not to be, or the name was settled elsewhere after this row was filled in")
check(!answers$status %in% statuses, paste("review_status is to be one of:", paste(statuses, collapse = ", ")))
check(Reduce(`|`, lapply(flags, function(f) !answers[[f]] %in% c("", "yes", "no"))), "a flag is to be yes, no or blank")
check(!str_detect(answers$taxon_name, "^[A-Z][a-zë-]+( |$)"), "taxon_name is missing, or does not begin with a genus")
check(answers$status == "complete" & answers$reviewer == "", "it is complete, but reviewed_by is blank")
checklist <- read_blank("../working_list/Galiano_Tracheophyta_checklist.csv")$Taxon
infrataxa <- checklist[str_detect(checklist, " (ssp|var)\\. ")]
to.list <- case_when(answers$answer == "accept" ~ answers$link_name, answers$answer == "rename" ~ answers$answerNewName, TRUE ~ "")
check(answers$answer == "accept" & to.list %in% word(infrataxa, 1, 2), "the checklist has its subspecies or varieties, and a species is never listed beside them: change taxon_name to one of those, or flag it")
check(str_detect(to.list, " (ssp|var)\\. ") & word(to.list, 1, 2) %in% checklist, "the checklist has its species, and is never to list it beside that: change taxon_name to the species, or flag it")
check(duplicated(answers$link_name) & !is.na(answers$decisionID), "the name has another row")
if (length(problems) > 0) stop("nothing was collected from the review list. To be put right:\n  ", paste(problems, collapse = "\n  "), call. = FALSE)

# A name found nowhere yet may be new to the island, or misspelled
unknown <- setdiff(answers$answerNewName, c("", read_blank("../keys/common_review_key.csv") %>% select(name, newName) %>% unlist()))
if (length(unknown) > 0) message("New names, to check for misspellings: ", paste(unknown, collapse = ", "))

if (nrow(answers) > 0) write_source(bind_rows(before[!before$decisionID %in% answers$decisionID, ], answers %>% mutate(answeredOn = as.character(Sys.Date())) %>% select(all_of(names(before)))) %>% arrange(name), answers.file)
message(sum(answers$answer != "in progress"), " reviewed and ", sum(answers$answer == "in progress"), " in progress collected from ", basename(path))
