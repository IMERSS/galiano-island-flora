# For the Saanich Peninsula, this script reduced the "ultimate list" of checklist-catalogue-alignment-workflow to the
# summary read by assignBNames.js. For Galiano Island, scripts/prepare_sources.R writes that reduced summary,
# tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv, directly from the outputs of the workflow in workflow/.
#
# The steps are listed, in order, in update in scripts/project.R, and Rscript scripts/update_records.R no-fetch runs them, after
# workflow/run_workflow.R, from whose working list the first takes the checklist and the names of the records, and builds the site.
# Only when a plant joins the checklist or changes its name there, run between prepare_sources.R and prepare_summary_final.R:
#   node node_modules/imerss-bioinfo/src/assignBNames.js tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv --DwCA --swaps tabular_data/taxon-swaps.csv
#     (until that can be run, Rscript scripts/prepare_provisional_taxa.R writes provisional files of the same shape)
