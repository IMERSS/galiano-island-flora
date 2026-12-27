# Bring the two exports of vascular plants from the Consortium of Pacific Northwest Herbaria together into one file, with a
# row for each specimen, matched by the consortium's OccurrenceID or, where that has changed, the herbarium's own number.
#
# Input:  ../records/raw/CPNWH_vascular_plants_2019-10-11.csv
#         ../records/raw/CPNWH_vascular_plants_2016_03_04.xlsx   only for specimens which the 2019 export lacks
# Output: ../records/digitized/CPNWH_vascular_plants_all_exports.csv
#         CPNWH.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# The consortium republishes the records of UBC and the Royal BC Museum (V). They stay in this file, as its own export has
# them, with alsoInSourceFile naming the file which holds the same specimen, for it to be counted once when consolidated.
# Run from this script's directory, after digitize_RBCM_vascular_plants.R.

source("source_file_functions.R")

latest <- read_cpnwh(file.path(raw.dir, "CPNWH_vascular_plants_2019-10-11.csv"))
earlier <- as.data.frame(read_excel(file.path(raw.dir, "CPNWH_vascular_plants_2016_03_04.xlsx"), col_types = "text", skip = 1, .name_repair = "minimal"))
earlier <- earlier[, names(earlier) %in% names(latest)]
earlier[] <- lapply(earlier, blank)

number_of <- function(x) {
  number <- ifelse(x$Accession != "", x$Accession, x$Catalog)
  # BABY's numbers gained a digit between the exports
  str_replace(number, "^BABY-(\\d{4})$", "BABY-0\\1")
}
latest$number <- number_of(latest); earlier$number <- number_of(earlier)
stopifnot(!any(duplicated(latest$OccurrenceID)))

extra <- earlier %>% filter(!OccurrenceID %in% latest$OccurrenceID,
                            !(number != "" & paste(Herbarium, number) %in% paste(latest$Herbarium, latest$number)),
                            `Scientific Name` != "Tortula princeps")  # a moss, WS 297568, among the vascular plants
cpnwh <- bind_rows("CPNWH 2019" = latest, "CPNWH 2016" = extra, .id = "takenFrom")
cpnwh[] <- lapply(cpnwh, blank)

rbcm <- read_text_csv(file.path(dig.dir, "RBCM_vascular_plants_all_exports.csv"))
ubc <- read_text_csv(file.path(archive.dir, "UBC_Galiano_Island_vascular_plants_2022-10-31_DwC.csv"))
cpnwh$alsoInSourceFile <- case_when(
  cpnwh$Herbarium == "V" & cpnwh$number %in% rbcm$CatalogueNumber ~ "RBCM_vascular_plants_all_exports",
  cpnwh$Herbarium == "UBC" & cpnwh$number %in% ubc$catalogNumber ~ "UBC_Galiano_Island_vascular_plants_2022-10-31",
  TRUE ~ "")

pad <- function(x) str_pad(x, 2, pad = "0")
cpnwh$eventDate <- with(cpnwh, case_when(
  `Year Collected` == "" ~ "", `Month Collected` == "" ~ `Year Collected`, `Day Collected` == "" ~ paste(`Year Collected`, pad(`Month Collected`), sep = "-"),
  TRUE ~ paste(`Year Collected`, pad(`Month Collected`), pad(`Day Collected`), sep = "-")))

excluded.ids <- cpnwh$number %in% rbcm$CatalogueNumber[!is.na(rbcm$excluded)] | str_detect(cpnwh$Locality, "^Mayne Island")
cpnwh$excluded <- ifelse(excluded.ids, "Mayne Island record", "")
offshore <- distance_from_island(cpnwh$`Decimal Latitude`, cpnwh$`Decimal Longitude`)
cpnwh$review <- ifelse(!is.na(offshore) & offshore > 2000, paste0("position is ", round(offshore / 1000, 1), " km from Galiano Island"), "")

cpnwh <- cpnwh %>% arrange(Herbarium, number)
used <- names(cpnwh)[sapply(cpnwh, function(v) any(v != ""))]
write_source(cpnwh[, used], file.path(dig.dir, "CPNWH_vascular_plants_all_exports.csv"))

CPNWH.dwc <- cpnwh %>% filter(excluded == "") %>% transmute(
  scientificName = `Scientific Name`, verbatimScientificName = `Scientific Name`, kingdom = "Plantae", phylum = "Tracheophyta", family = Family, genus = Genus,
  specificEpithet = `Specific Epithet`, infraspecificEpithet = `Infraspecific Epithet`, institutionCode = Herbarium, catalogNumber = number,
  occurrenceID = OccurrenceID, recordedBy = Collector, associatedCollectors = `Other Collectors`, recordNumber = `Collector Number`, eventDate,
  basisOfRecord = `Basis of Record`, locality = Locality, island = "Galiano Island", stateProvince = "British Columbia", country = "Canada", countryCode = "CA",
  decimalLatitude = `Decimal Latitude`, decimalLongitude = `Decimal Longitude`, coordinateUncertaintyInMeters = `Coordinate Uncertainty in Meters`,
  georeferencedBy = `Georeferenced By`, georeferenceVerificationStatus = ifelse(`Decimal Latitude` == "", "unable to georeference", "requires verification"),
  georeferenceRemarks = str_squish(paste(`Georeference Remarks`, review)), habitat = `Site Description`, verbatimElevation = `Verbatim Elevation`,
  occurrenceRemarks = `Specimen Notes`, informationWithheld = `Information Withheld`, alsoInSourceFile)
