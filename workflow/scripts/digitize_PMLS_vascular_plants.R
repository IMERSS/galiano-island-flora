# Take the vascular plants, eelgrasses and glasswort, from the records of Andy Lamb and Donna Gibbs' Pacific Marine Life Surveys
# around Galiano Island.
#
# Input:  ../records/raw/PMLS_Records_Galiano_2021-07-27.csv
# Output: ../records/digitized/PMLS_vascular_plants.csv, its columns as they are
#         PMLS.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# The surveys' eelgrasses are of 'Zostera marina / Z. japonica', so are held at the genus. A position is that of the dive site.
# Run from this script's directory.

source("source_file_functions.R")

pmls <- read_text_csv(file.path(raw.dir, "PMLS_Records_Galiano_2021-07-27.csv"))
pmls.plants <- pmls[blank(pmls$`Phylum/Division`) == "Tracheophyta", ]
write_source(pmls.plants, file.path(dig.dir, "PMLS_vascular_plants.csv"))

pmls.plants[] <- lapply(pmls.plants, blank)
PMLS.dwc <- pmls.plants %>% transmute(
  scientificName = recode(`Scientific name`, "Zostera marina / Z. japonica" = "Zostera sp."), verbatimIdentification = `Scientific name`, vernacularName = `Common name`,
  kingdom = "Plantae", phylum = "Tracheophyta", datasetName = "Pacific Marine Life Surveys", basisOfRecord = "HumanObservation",
  bibliographicCitation = "Lamb A, Gibbs D (2021) Pacific Marine Life Surveys: records for Galiano Island. Unpublished data.",
  recordedBy = `Observer name`, eventDate = str_sub(`Date observed`, 1, 10), verbatimEventDate = `Date observed`, samplingProtocol = "SCUBA dive survey",
  locality = `Place name`, decimalLatitude = Latitude, decimalLongitude = Longitude, georeferenceProtocol = "position of the dive site",
  georeferenceVerificationStatus = "requires verification",
  occurrenceRemarks = str_remove(paste0(Description, ifelse(Tags == "", "", paste0("; Abundance: ", Tags))), "^; "))
