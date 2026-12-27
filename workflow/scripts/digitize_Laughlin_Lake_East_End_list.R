# Digitize the Galiano Conservancy Association's condensed list of the plants of the east end of Laughlin Lake. It gives neither its
# author nor its date. It isn't an extract of the vegetation mapping of 2002, Erickson_Gates_2002_Laughlin_Lake, as it has plants which
# that does not.
#
# Input:  ../records/raw/GCA_Laughlin_Lake_East_End_condensed_list.xls, a common name and a Latin one in each cell, under headings
# Output: ../records/digitized/GCA_Laughlin_Lake_East_End.csv
#         EastEnd.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# Run from this script's directory.

source("source_file_functions.R")

entries <- blank(suppressMessages(read_excel(file.path(raw.dir, "GCA_Laughlin_Lake_East_End_condensed_list.xls"), "Sheet1", col_names = FALSE))[[1]])
heading <- entries %in% c("TREES", "Shrubs", "HERBS", "GRASSES", "Rushes and Sedges")
group <- entries[heading][cumsum(heading)[cumsum(heading) > 0]]
plants <- data.frame(group = c(rep("", length(entries) - length(group)), group), entry = entries)[!heading & entries != "" & cumsum(heading) > 0, ]
# The Latin name is the last genus and epithet, with any infrataxon
plants <- plants %>% mutate(name = str_extract(entry, "[A-Za-z]+ [a-z-]+(?: ssp\\.? \\S+| spp\\.? \\S+)?$"), vernacularName = str_squish(str_remove(entry, fixed(name))),
                            name = str_replace(name, "^[a-z]", toupper))
stopifnot(!is.na(plants$name), plants$vernacularName != "")
write_source(plants, file.path(dig.dir, "GCA_Laughlin_Lake_East_End.csv"))

EastEnd.dwc <- plants %>% transmute(
  scientificName = name, vernacularName, kingdom = "Plantae", phylum = "Tracheophyta", datasetName = "Laughlin Lake East End condensed list", basisOfRecord = "HumanObservation",
  bibliographicCitation = "Galiano Conservancy Association (undated) Vegetation species list for Laughlin Lake East End. Unpublished species list.",
  associatedReferences = bibliographicCitation, locality = "Laughlin Lake, east end", decimalLatitude = "48.949777", decimalLongitude = "-123.505732",
  coordinateUncertaintyInMeters = "360", georeferenceProtocol = "coordinates generalized based on locality information: those of the vegetation mapping of Laughlin Lake of 2002",
  georeferenceVerificationStatus = "requires verification", eventRemarks = "entry of an undated species list")
