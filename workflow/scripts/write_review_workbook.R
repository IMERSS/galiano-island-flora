# Write the review list: one row for each name in question, in the format of Emma Menchions' review worksheet, for reviewers to fill in
# in Excel or Google Sheets. It is the last step of the workflow, so always holds what is open after the latest run, with what has been
# reviewed below it. collect_review_answers.R reads it back in at the start of the next. This script sends the list nowhere.
#
# It is a review of the list alone: each name has its first and last record, as in Emma's worksheet, but its records are not listed. A
# decision on a single record is made apart from it, in ../keys/record_decisions.csv.
#
# Input:  ../keys/review_sheet.csv, review_sheet_answered.csv, common_review_key.csv
#         ../synthesized/Galiano_Island_vascular_plant_records_consolidated.csv and _not_on_summary.csv, to describe each name
#         ../records/digitized/DarwinCore/      for the source of each record
#         ../../big_data                       for the grade of each iNaturalist observation
#         ../working_list/                     for the names already described there
# Output: ../keys/Galiano_Tracheophyta_review_list.xlsx, with the worksheet and, after it, a guide to filling it in
#
# Emma's score of confidence, whether the BC CDC confirms a name for the region, and whether it is to be reviewed are those of the working
# list, by the rules of ../../notes/curatorial-rules.md. The names to be reviewed come first.
# Columns for which Galiano has nothing are kept, but blank: those of the comparison with FPNW, and the annotation of Harvey Janszen's
# manuscript, which is of Saanich.
# Run from this script's directory.

source("review_workbook_functions.R")
source("../../scripts/curatorial_rules.R")
library(openxlsx)

# The list is about to be written afresh, so first keep whatever has been filled in since the workflow began. Should any of it not be
# valid, or the list be open in Excel, it is left as it is
if (system2(file.path(R.home("bin"), "Rscript"), "collect_review_answers.R") != 0) stop("the review list was not written, so as to lose nothing filled in", call. = FALSE)

all.questions <- questions()
answers <- read_answers()
key <- read_blank("../keys/common_review_key.csv")
rows <- asked(all.questions) %>% filter(decisionID %in% key$decisionID)

# Describe each name by its records: those which have it now, those reported under it, and those of the names given to it

sources <- read_text_csv(file.path(dig.dir, "DarwinCore_sources.csv"))
ID_of <- function(x) case_when(x$occurrenceID != "" ~ str_remove(x$occurrenceID, "^https?://www\\.inaturalist\\.org/observations/"), x$catalogNumber != "" ~ x$catalogNumber, TRUE ~ x$recordNumber)
source.of <- bind_rows(lapply(seq_len(nrow(sources)), function(i) {
  x <- read_text_csv(file.path(dwc.dir, sources$file[i]))
  for (field in setdiff(c("occurrenceID", "catalogNumber", "recordNumber"), names(x))) x[[field]] <- ""
  x[] <- lapply(x, function(v) ifelse(is.na(v), "", v))
  data.frame(recordID = ID_of(x), source = str_replace_all(sources$source[i], "_", " "))
}))
iNat <- read_text_csv(tail(sort(list.files("../../big_data", "^Galiano_Union_Catalogue_.*-assigned\\.csv$", full.names = TRUE)), 1))
records <- bind_rows(lapply(c("consolidated", "not_on_summary"), function(part) read_blank(paste0("../synthesized/Galiano_Island_vascular_plant_records_", part, ".csv"))))
records <- records %>% mutate(recordID = ID_of(records), source = source.of$source[match(recordID, source.of$recordID)],
  grade = ifelse(source == "iNaturalist", coalesce(iNat$quality_grade[match(recordID, iNat$id)], ""), ""),
  place = ifelse(locality != "", locality, str_remove(paste(decimalLatitude, decimalLongitude, sep = ", "), "^, $")),
  day = ifelse(str_detect(eventDate, "^\\d{4}"), str_extract(eventDate, "^\\d{4}(-\\d{2}(-\\d{2})?)?"), ""))
stopifnot(!is.na(records$source))
plain <- function(x) str_squish(str_to_lower(str_remove_all(str_replace_all(x, "_", " "), "\\b(ssp|subsp|var)\\.")))
reported <- plain(records$verbatimIdentification)
# The conservation status of a taxon is the summary's
summary <- read_blank("../summaries/Tracheophyta_summary.csv")
status_of <- function(x, column) first_of(coalesce(summary[[column]][match(x$scientificName, summary$Taxon)], ""))
working <- read_blank("../working_list/Galiano_Tracheophyta_working_list.csv")
percent <- function(n, of) if (of == 0) "0" else as.character(round(100 * n / of, 2))
first_of <- function(v) c(v[v != ""], "")[1]
describe <- function(name) {
  names <- c(name, all.questions$name[all.questions$given.to == name])
  x <- records[records$scientificName %in% names | reported %in% plain(names), ] %>% arrange(day == "", day)
  dated <- x[x$day != "", ]
  end <- function(which, row) setNames(if (nrow(dated) == 0) as.list(rep("", 5)) else as.list(dated[row, c("day", "recordedBy", "source", "recordID", "place")]),
                                       paste0(which, "_record_", c("date", "observer", "source", "id", "location")))
  specimens <- sum(x$basisOfRecord == "PreservedSpecimen")
  seen <- sum(x$basisOfRecord == "HumanObservation")
  known <- working[match(name, working$Taxon), ]
  Janszen <- x$occurrenceRemarks[x$source == "Janszen 2003"]
  as.data.frame(c(list(provenance_status = paste(c("voucher", "no_voucher")[c(specimens > 0, specimens < nrow(x))], collapse = "; "),
    cultivated = sum(x$degreeOfEstablishment == "cultivated"), n_total = nrow(x), n_research_grade = sum(x$grade == "research"), n_preserved_specimen = specimens, n_human_observation = seen, n_unspecified = nrow(x) - specimens - seen,
    per_needs_id = percent(sum(x$source == "iNaturalist" & x$grade != "research"), nrow(x)),
    introduction_status = coalesce(known$introduction_status, ""),
    HJ_comment = paste(unique(na.omit(str_extract(Janszen, "(?<=as listed: ).*$"))), collapse = "; "),
    provincial_conservation_status = status_of(x, "Provincial.Status"), national_conservation_status = status_of(x, "National.Status"),
    verbatim_taxon_name = paste(unique(c(str_replace_all(x$verbatimIdentification, "_", " "), setdiff(names, name))), collapse = "; "),
    found_in_cat = ifelse(nrow(x) > 0, "yes", "no"), found_in_cat_research_grade = ifelse(any(x$grade == "research"), "yes", "no"),
    common_name = coalesce(known$common_name, ""), family = first_of(c(coalesce(known$family, ""), x$family)), taxon_rank = first_of(x$taxonRank),
    link_taxon_id = first_of(x$taxonID[x$scientificName == name])), end("first", 1), end("last", nrow(dated))))
}

# What is in question, in plain words, as the workflow's own line of critical_comments. The names already decided on have the notes
# given then

where.decided <- c(consolidation = "the taxon key", review = "the review rules", checklist = "the checklist")
sentence <- function(x) ifelse(x == "", "", paste0(str_to_upper(str_sub(x, 1, 1)), str_sub(x, 2), ifelse(str_detect(x, "[.?!]$"), "", ".")))
of <- function(x, by, names) coalesce(x[match(names, by)], "")
differing <- all.questions %>% filter(Kind == "differ") %>% group_by(name) %>%
  summarise(all = paste(unique(paste0(where.decided[step], ifelse(step == "review", " have it as ", " has it as "), ifelse(action == "rename", newName, recode(action, accept = "accepted", reject = "rejected")))), collapse = ", but "), .groups = "drop")
named <- key %>% filter(action == "rename", source == "", recordID == "", !status %in% c("superseded", "against rule")) %>%
  group_by(newName) %>% summarise(others = paste(unique(name), collapse = ", "), .groups = "drop")
also <- all.questions %>% filter(given.to != "", str_detect(question, "; ")) %>% group_by(given.to) %>% summarise(what = paste(sentence(str_remove(question, "^[^;]*; ")), collapse = " "), .groups = "drop")
notes <- key %>% filter(action == "note", step == "checklist", recordID == "", status != "superseded") %>% group_by(name) %>% summarise(note = paste(unique(reason), collapse = "\n"), .groups = "drop")
others <- of(named$others, named$newName, rows$name)
in.question <- with(rows, case_when(
  Kind == "new" ~ paste0("Not on the checklist.", ifelse(others == "", "", paste0(" The taxon key gives this name to ", others, ".")), " ", of(also$what, also$given.to, name),
                         ifelse(str_detect(question, "Perhaps: "), paste0(" Perhaps: ", str_remove(question, "^.*Perhaps: "), "."), "")),
  Kind == "differ" ~ paste0("Decisions differ: ", of(differing$all, differing$name, name), "."),
  str_detect(question, "its own note asks") ~ paste0("The taxon key reads ", name, " as this, but asks for that to be verified: ", sentence(reason)),
  action == "hold at species" ~ "Held at species, though the checklist has only one of its subspecies or varieties.",
  Kind == "community" ~ paste0("From the community: ", reason),
  action == "accept" ~ "On the checklist.",
  TRUE ~ paste0("The taxon key reads ", name, " as this. ", sentence(question))))

listing <- coalesce(str_extract(rows$question, "E-Flora BC lists it.*?as not established in BC"), "")
in.question <- paste0(in.question, ifelse(listing == "", "", paste0(" ", listing, ".")))

described <- bind_rows(lapply(rows$name, describe))
ranks <- read_bc_ranks(file.path("../../big_data", yaml::read_yaml("../../bioreportr-prep.yaml")$data$conservationRanks))
described <- described %>% mutate(regionally_confirmed = regionally_confirmed(ranks, rows$name, link_taxon_id),
  confidence = evidence_score(n_total, n_preserved_specimen, as.numeric(per_needs_id) / 100 * n_total, regionally_confirmed, new = !rows$name %in% summary$Taxon),
  TO_REVIEW = review_priority(rep(TRUE, nrow(rows)), confidence, listing))
in.question <- paste0(str_squish(in.question), ifelse(described$cultivated == 0, "", paste0(" ", described$cultivated, " of its ", described$n_total, " records ", ifelse(described$cultivated == 1, "is of a cultivated plant.", "are of cultivated plants."))))

state <- answers[match(rows$decisionID, answers$decisionID), ]
state[is.na(state)] <- ""
review <- bind_cols(rows %>% transmute(review_status = case_when(state$answer == "" ~ "remaining", state$answer == "in progress" ~ "in progress", TRUE ~ "complete"),
    taxon_name = case_when(state$answerNewName != "" ~ state$answerNewName, state$answer == "accept" ~ name, state$answer == "hold at genus" ~ word(name, 1), TRUE ~ proposed),
    critical_comments = paste0(str_squish(in.question), " ", automatic, ifelse(state$answerReason == "", "", paste0("\n", to_lines(state$answerReason)))),
    reviewed_by = state$reviewer, original_comment = of(notes$note, notes$name, name), link_name = name, annotation_status = "complete"),
  state[flags], described %>% select(-cultivated))
for (column in setdiff(list.columns, names(review))) review[[column]] <- ""
review <- review %>% arrange(match(review_status, c("in progress", "remaining", "complete")), match(TO_REVIEW, c("yes", "maybe")), taxon_name) %>% select(all_of(list.columns))
review[] <- lapply(review, function(v) if (is.character(v)) na_if(v, "") else v)
stopifnot(!duplicated(review$link_name))

# Write it as Emma's worksheet is styled by its script: the headers of the columns to fill in yellow, the others grey, the choices of
# those with a choice, and the colour of each status. TO_REVIEW follows review_status, as it does there, being "maybe" for a name still
# to be reviewed on good evidence

wb <- createWorkbook()
modifyBaseFont(wb, fontSize = 10, fontName = "Arial")
list.sheet <- "Galiano_Tracheophyta_List"
addWorksheet(wb, list.sheet)
writeData(wb, list.sheet, review)
last <- nrow(review) + 1
to.review <- review$TO_REVIEW
at <- function(column) match(column, list.columns)
cells <- function(..., fontSize = 10) createStyle(fontName = "Arial", fontSize = fontSize, ...)
to.fill <- c(flags, "critical_comments", "reviewed_by")
wrapped <- c("taxon_name", "critical_comments", "original_comment", "HJ_comment", "link_name", "verbatim_taxon_name")
addStyle(wb, list.sheet, cells(textDecoration = "bold", fgFill = "#E6E6E6", valign = "center"), 1, seq_along(list.columns))
addStyle(wb, list.sheet, cells(textDecoration = "bold", fgFill = "#FFE599", valign = "center"), 1, at(to.fill))
addStyle(wb, list.sheet, cells(valign = "top"), 2:last, seq_along(list.columns), gridExpand = TRUE)
addStyle(wb, list.sheet, cells(valign = "top", wrapText = TRUE), 2:last, at(wrapped), gridExpand = TRUE)
writeFormula(wb, list.sheet, paste0("IF(A", 2:last, "=\"complete\",\"no\",\"", to.review, "\")"), startCol = at("TO_REVIEW"), startRow = 2)
for (end in c("first_record_id", "last_record_id")) for (i in which(!is.na(review[[end]]) & review[[sub("id$", "source", end)]] == "iNaturalist")) {
  address <- setNames(paste0("https://www.inaturalist.org/observations/", review[[end]][i]), review[[end]][i])
  class(address) <- "hyperlink"
  writeData(wb, list.sheet, address, startCol = at(end), startRow = i + 1)
  addStyle(wb, list.sheet, cells(valign = "top", fontColour = "#0563C1", textDecoration = "underline"), i + 1, at(end))
}
widths <- c(review_status = 14, TO_REVIEW = 12, taxon_name = 30, is_doubtful = 12, is_persisting_or_waif = 21, is_planted = 11, critical_comments = 60, reviewed_by = 14,
            original_comment = 34, HJ_comment = 22, link_name = 30, verbatim_taxon_name = 34)
setColWidths(wb, list.sheet, seq_along(list.columns), ifelse(list.columns %in% names(widths), widths[list.columns], pmax(13, nchar(list.columns) + 3)))
freezePane(wb, list.sheet, firstActiveRow = 2, firstActiveCol = at("taxon_name") + 1)
addFilter(wb, list.sheet, 1, seq_along(list.columns))
colours <- c(complete = "#D4FFD3", remaining = "#FFB964", `in progress` = "#E4D6AC")
for (column in c("review_status", "annotation_status")) for (status in names(colours))
  conditionalFormatting(wb, list.sheet, at(column), 2:last, rule = paste0("$", int2col(at(column)), "2=\"", status, "\""), style = createStyle(bgFill = colours[[status]]))

# A guide, after the worksheet

guide <- "How to review"
addWorksheet(wb, guide, gridLines = FALSE)
heading <- cells(textDecoration = "bold", fgFill = "#E6E6E6")
write_part <- function(x, row) { writeData(wb, guide, x, startRow = row, headerStyle = heading); addStyle(wb, guide, cells(valign = "top", wrapText = TRUE), row + seq_len(nrow(x)), seq_along(x), gridExpand = TRUE) }
writeData(wb, guide, "Vascular plants of Galiano Island: names to review", startRow = 1); addStyle(wb, guide, cells(fontSize = 14, textDecoration = "bold"), 1, 1)
writeData(wb, guide, "Fill in the columns with yellow headers, and review_status. A row left as remaining stays an open question.", startRow = 2)
write_part(data.frame(check.names = FALSE, `If the name in link_name` = c("belongs on the checklist", "is another name", "can only be told to genus", "is wrong, e.g. a misidentification", "is a waif, or does not persist", "is planted", "needs more thought, or another reviewer"),
  `fill in` = c("nothing else", "taxon_name: change it to the right name", "taxon_name: change it to the genus alone", "is_doubtful: yes", "is_persisting_or_waif: yes", "is_planted: yes", "critical_comments, and anything else so far"),
  `and set review_status to` = c(rep("complete", 6), "in progress")), 4)
write_part(data.frame(check.names = FALSE, Column = c("taxon_name", "link_name", "critical_comments", "reviewed_by"),
  `What it holds` = c("The name to be listed. It is given as the workflow now has it.", "The name as reported. Please leave it as it is.",
    "What is in question, on the line which ends (Automatic). Add yours on a line below, closed by your initials.", "Your initials, needed on every row which is complete."),
  Example = c("Carex oederi var. oederi", "Carex viridula", "Grown in a farm field, not seen outside cultivation (AB)", "AB")), 13)
setColWidths(wb, guide, 1:3, c(40, 58, 48))
writeData(wb, "How to review", data.frame(status = statuses, flag = c("yes", "no", NA)), startCol = 27, startRow = 1, colNames = FALSE)     # the choices of the worksheet
setColWidths(wb, guide, 27:28, 8, hidden = TRUE)
dataValidation(wb, list.sheet, at("review_status"), 2:last, type = "list", value = paste0("'", guide, "'!$AA$1:$AA$3"))
for (flag in flags) dataValidation(wb, list.sheet, at(flag), 2:last, type = "list", value = paste0("'", guide, "'!$AB$1:$AB$2"))

wb$workbook$bookViews <- '<bookViews><workbookView xWindow="0" yWindow="500" windowWidth="28000" windowHeight="16000" firstSheet="0" activeTab="0"/></bookViews>'
saveWorkbook(wb, workbook.file, overwrite = TRUE)
message(basename(workbook.file), ": ", sum(review$review_status != "complete"), " names to review, ", sum(review$review_status == "complete"), " reviewed")
left <- all.questions %>% filter(Kind == "old note" | source != "", !decisionID %in% answers$decisionID)
if (nrow(left) > 0) message("Not in the list, as questions on a note or one source rather than a name: ", paste(left$name, collapse = ", "))
