# Run the workflow for Galiano Island's vascular plants, from the digitized sources to the checklist, the scripts in scripts/,
# each only if the one before it succeeded. Run it whenever a source, a decision or the reviewers' answers change.
#
#   1. Normalize      one Darwin Core file for each source, its names resolved by the taxon key
#   2. Consolidate    every source in one catalogue, and the records of names not on the checklist beside it, with the
#                     decisions on single records applied, from keys/record_decisions.csv
#   3. Pool           every decision and note in the common review key, and the open questions in the review sheet
#   4. Working list   every reported name with its decision, filtered into the checklist, the excluded and those under review
#   5. Review         the names in question in a list to fill in, in the format of Emma Menchions' review worksheet
#
# The review comes between one run and the next: the reviewers fill in keys/Galiano_Tracheophyta_review_list.xlsx, and every run
# begins by collecting their answers from it, before any step, into keys/review_sheet_answered.csv.
# So save and close the list, and run this again. To collect a copy returned by a reviewer, first run, from scripts/,
# Rscript collect_review_answers.R path/to/copy.xlsx. Decisions on single records are made in keys/record_decisions.csv.
# With Rscript, run from this script's directory. Give the number of a step to start from it, e.g. Rscript run_workflow.R 3

if (rstudioapi::isAvailable()) setwd(dirname(rstudioapi::getActiveDocumentContext()$path))

steps <- c("write_one_DwC_file_per_source.R",
           "Tracheophyta_consolidate_occurrence_records_DwC.R",
           "pool_review_decisions.R",
           "Tracheophyta_working_list.R",
           "write_review_workbook.R")
from <- as.integer(c(commandArgs(trailingOnly = TRUE), 1)[1])

here <- getwd()
run <- function(script, label = "") {
  message("\n", label, script)
  setwd(file.path(here, "scripts"))
  on.exit(setwd(here))
  if (system2(file.path(R.home("bin"), "Rscript"), shQuote(script)) != 0) stop(script, " failed: the steps after it were not run", call. = FALSE)
}
run("collect_review_answers.R")
for (i in seq(from, length(steps))) run(steps[i], paste0(i, ". "))
