# Bring the Canadian Museum of Nature's exports for Galiano Island together into one file, with a row for each specimen,
# matched by its ID_NUMBER. They are of every group, chiefly bryophytes, fishes and marine invertebrates: the museum's two
# exports of marine fauna repeat records of these, and its only vascular plant is from Mayne Island.
#
# Input:  ../records/raw/CMN_Galiano_Island_BC_2020_09_01.csv
#         ../records/raw/CMN_Galiano_Island_BC_2020_09_11.csv
# Output: ../records/digitized/CMN_Galiano_Island_all_exports.csv
#         CMN.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
# Run from this script's directory.

source("source_file_functions.R")

read_cmn <- function(file) {
  x <- read_text_csv(file.path(raw.dir, file))
  x <- x[, names(x) != "" & !duplicated(names(x))]
  names(x)[1] <- "ID_NUMBER"
  x[] <- lapply(x, blank)
  x[x$ID_NUMBER != "", ]
}
first <- read_cmn("CMN_Galiano_Island_BC_2020_09_01.csv")
second <- read_cmn("CMN_Galiano_Island_BC_2020_09_11.csv")
stopifnot(!any(duplicated(first$ID_NUMBER)), !any(duplicated(second$ID_NUMBER)))

# The export of 1 September is the base, since it holds one specimen more, and the later export has the columns of
# CANL 88711 displaced. The museum revised the names, identifier and collectors of three jellyfish between the two, which
# are taken from the later export, keeping the earlier name
cmn <- first
cmn$foundIn <- ifelse(cmn$ID_NUMBER %in% second$ID_NUMBER, "CMN 2020-09-01; CMN 2020-09-11", "CMN 2020-09-01")
added <- second[!second$ID_NUMBER %in% first$ID_NUMBER, ]
if (nrow(added) > 0) cmn <- bind_rows(cmn, mutate(added, foundIn = "CMN 2020-09-11"))
at <- match(cmn$ID_NUMBER, second$ID_NUMBER)
revised <- which(!is.na(at) & cmn$TAXON_LINK != second$TAXON_LINK[at])
cmn$earlierName <- ""
cmn$earlierName[revised] <- cmn$TAXON_LINK[revised]
for (f in c("LABEL_NAME", "TAXON_LINK", "IDENT", "HIGHER_TAXA", "COLLECTOR")) cmn[[f]][revised] <- second[[f]][at[revised]]
cmn[] <- lapply(cmn, blank)

cmn$excluded <- ifelse(str_detect(cmn$SITE_DESC, "^Mayne Island"), "Mayne Island record", "")
offshore <- distance_from_island(cmn$LAT_DD, cmn$LONG_DD)
cmn$review <- ifelse(cmn$excluded == "" & !is.na(offshore) & offshore > 5000, paste0("position is ", round(offshore / 1000), " km from Galiano Island"), "")
write_source(cmn, file.path(dig.dir, "CMN_Galiano_Island_all_exports.csv"))

rank <- str_split_fixed(cmn$HIGHER_TAXA, ";\\s*", 4)
CMN.dwc <- cmn %>% mutate(kingdom = str_replace(rank[, 1], "^Chitinous Fungi$", "Fungi"), phylum = ifelse(rank[, 2] == "Dikarya", rank[, 3], rank[, 2])) %>% filter(excluded == "") %>% transmute(
  scientificName = TAXON_LINK, verbatimScientificName = LABEL_NAME, kingdom, phylum, institutionCode = "CMN", catalogNumber = ID_NUMBER, recordedBy = COLLECTOR,
  recordNumber = COLL_NUM, eventDate = str_remove(DATE_COLLECTED, ";.*$"), eventRemarks = str_squish(ifelse(str_detect(DATE_COLLECTED, ";"), str_remove(DATE_COLLECTED, "^[^;]*;"), "")),
  basisOfRecord = "PreservedSpecimen", locality = SITE_DESC, locationRemarks = PLACE_COLLECTED, stateProvince = "British Columbia", country = "Canada", countryCode = "CA",
  decimalLatitude = LAT_DD, decimalLongitude = LONG_DD, coordinateUncertaintyInMeters = str_remove(COORD_UNCERTAINTY, "\\.00$"), georeferenceVerificationStatus = ifelse(LAT_DD == "", "unable to georeference", "requires verification"),
  georeferenceRemarks = review, verbatimElevation = ALTITUDE, individualCount = COUNT, sex = SEX, identifiedBy = IDENT, previousIdentifications = earlierName, occurrenceRemarks = DESCRIPTION)
