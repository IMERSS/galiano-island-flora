# Bring the Royal BC Museum's vascular plant specimens from Galiano Island together, from the several exports of its
# catalogue, into one file with a row for each specimen, matched by catalogue number.
#
# Input:  ../records/raw/RBCM_vascular_plants_2017-09.xlsx                         the museum's own export, 2017
#         ../records/raw/RBCM_GBIF_vascular_plants_catalogue_2019-10-08.csv        its records on GBIF, 2019
#         ../records/digitized/RBCM_vascular_plant_records_georeferencing_corrected_2021-12-05.csv  A. Simon's corrections
#         ../records/digitized/RBCM_misreported_records_removed_from_Galiano_Island_dataset_2021-12-03.csv
# Output: ../records/digitized/RBCM_vascular_plants_all_exports.csv
#         RBCM.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# The corrected file is preferred, then the museum's own export, then GBIF, whose dates often have their day and month
# exchanged. Every specimen is kept, whether or not its name is on the checklist; the one found not to be from Galiano is
# kept in the digitized file, with the reason, and left out of the Darwin Core file.
# Run from this script's directory.

source("source_file_functions.R")

fields <- c("CatalogueNumber", "ScientificName", "Family", "Genus", "Species", "SpeciesAuthority", "Subspecies", "Variety",
            "Identifier", "IDDate", "IDNotes", "Collector", "CollectorsFieldNumber", "CollectionDate", "Prov_State",
            "LocationName", "LocationDescription", "Latitude", "Longitude", "Elevation", "HabitatRemarks", "SpecimenNotes")

museum <- as.data.frame(read_excel(file.path(raw.dir, "RBCM_vascular_plants_2017-09.xlsx"), col_types = "text")) %>%
  filter(!is.na(CatalogueNumber)) %>% select(all_of(fields)) %>% mutate(Geo_Ref = "")

corrected <- read_text_csv(file.path(dig.dir, "RBCM_vascular_plant_records_georeferencing_corrected_2021-12-05.csv")) %>%
  transmute(CatalogueNumber = CatalogueN, ScientificName = Scientific, Family, Genus, Species, SpeciesAuthority = SpeciesAut,
            Subspecies, Variety, Identifier, IDDate, IDNotes, Collector, CollectorsFieldNumber = Collectors,
            CollectionDate = Collecti_1, Prov_State, LocationName = LocationNa, LocationDescription = LocationDe, Latitude,
            Longitude, Elevation, HabitatRemarks = HabitatRem, SpecimenNotes = SpecimenNo, Geo_Ref)

gbif <- read_text_csv(file.path(raw.dir, "RBCM_GBIF_vascular_plants_catalogue_2019-10-08.csv")) %>%
  transmute(CatalogueNumber = catalogNumber, ScientificName = verbatimScientificName, Family = family,
            Genus = word(verbatimScientificName, 1), Species = ifelse(taxonRank == "GENUS", "", word(verbatimScientificName, 2)),
            SpeciesAuthority = verbatimScientificNameAuthorship, Subspecies = "", Variety = "", Identifier = identifiedBy,
            IDDate = "", IDNotes = "", Collector = recordedBy, CollectorsFieldNumber = recordNumber,
            CollectionDate = substr(eventDate, 1, 10), Prov_State = stateProvince, LocationName = locality,
            LocationDescription = "", Latitude = decimalLatitude, Longitude = decimalLongitude, Elevation = elevation,
            HabitatRemarks = "", SpecimenNotes = "", Geo_Ref = "")

# Specimens in none of the exports, with the localities and positions given them in A. Simon's target list of the 2020
# plant surveys, Target_list_v.2.0_AS_2020_02_25.csv, and target_plant_records_2024.csv
target <- tribble(
  ~CatalogueNumber, ~ScientificName, ~Family, ~Genus, ~Species, ~Collector, ~CollectorsFieldNumber, ~CollectionDate, ~LocationName, ~LocationDescription, ~Latitude, ~Longitude, ~HabitatRemarks, ~Geo_Ref,
  "V129552", "Crassula connata", "Crassulaceae", "Crassula", "connata", "Harvey Janszen", "", "1983-03-27", "Galiano Island; Bellhouse Provincial Park", "", "48.8713", "-123.311", "Thin soil on rock outcrops.", "coordinates retained; plausible location; validated by collector (2020 target list)",
  "V107366", "Meconella oregana", "Papaveraceae", "Meconella", "oregana", "Harvey Janszen", "1572", "1980-04-11", "Galiano Island; Mount Sutil", "South end of Galiano Island.", "48.8715", "-123.383", "Open bluffs, grass/moss under Quercus", "position as given in target_plant_records_2024.csv, that of the species' 2014 record on Mount Sutil; not given in the 2020 target list",
  "V113443", "Trifolium dichotomum", "Fabaceae", "Trifolium", "dichotomum", "Harvey Janszen", "", "1981-05-11", "Galiano Island; Mount Sutil", "", "48.869929", "-123.380576", "open south-facing bluffs", "coordinates retained; plausible location; validated by collector (2020 target list)"
) %>% mutate(Prov_State = "British Columbia")

# Specimens known only from the BC Conservation Data Centre's citations of them, in its records of 2019
cdc <- tribble(
  ~CatalogueNumber, ~ScientificName, ~Family, ~Genus, ~Species, ~Collector, ~CollectorsFieldNumber, ~CollectionDate, ~LocationName, ~Latitude, ~Longitude, ~HabitatRemarks, ~Identifier, ~Geo_Ref,
  "V119987", "Nuttallanthus texanus", "Plantaginaceae", "Nuttallanthus", "texanus", "Harvey Janszen", "2212", "1982-05-10", "Galiano Island; Bodega Hill", "48.957075", "-123.529959", "very dry ledges on cliffs", "Harvey Janszen", "position as given by the BC CDC, 2019",
  "V113770", "Pyrola aphylla", "Ericaceae", "Pyrola", "aphylla", "Harvey Janszen", "", "1981-07-07", "Galiano Island; Stockade Hill", "48.885884", "-123.36668", "", "H. Roemer; R. Batten", "position as given by the BC CDC, 2019"
) %>% mutate(Prov_State = "British Columbia")

sources <- list("corrected 2021" = corrected, "RBCM 2017" = museum, "GBIF 2019" = gbif, "target list 2020" = target, "BC CDC 2019" = cdc)
stopifnot(!any(sapply(sources, function(x) any(duplicated(x$CatalogueNumber)))))

specimens <- bind_rows(sources, .id = "takenFrom") %>% distinct(CatalogueNumber, .keep_all = TRUE)
specimens[] <- lapply(specimens, blank)
specimens$foundIn <- sapply(specimens$CatalogueNumber, function(id)
  paste(names(sources)[sapply(sources, function(x) id %in% x$CatalogueNumber)], collapse = "; "))

# Fields which the preferred row leaves blank are filled from the museum's export
fill <- match(specimens$CatalogueNumber, museum$CatalogueNumber)
for (f in setdiff(fields, c("CatalogueNumber", "Latitude", "Longitude"))) {
  specimens[[f]] <- ifelse(specimens[[f]] == "", blank(museum[[f]][fill]), specimens[[f]])
}

# The one correction of a position outside the exports, from the 2020 target list
acmispon <- specimens$CatalogueNumber == "V097714"
specimens$Latitude[acmispon] <- "48.883766"; specimens$Longitude[acmispon] <- "-123.369115"
specimens$LocationName[acmispon] <- "Galiano Island; Montague Road"
specimens$Geo_Ref[acmispon] <- "original coordinates incorrect; adjusted from the locality (2020 target list)"

# A hybrid the museum's export leaves unnamed, as named by CPNWH's export of the same specimen
hybrid <- specimens$CatalogueNumber == "V097712A"
specimens$ScientificName[hybrid] <- "Aster chilensis × Aster subspicatus"; specimens$Genus[hybrid] <- "Aster"
specimens$Species[hybrid] <- "chilensis × subspicatus"

# Positions without the rounding error of the spreadsheet they passed through
tidy <- function (x) ifelse(x == "", "", as.character(round(suppressWarnings(as.numeric(x)), 6)))
specimens$Latitude <- tidy(specimens$Latitude); specimens$Longitude <- tidy(specimens$Longitude)

# Dates of which only the year is known are entered by the museum as 1 January, as CPNWH's export of the same specimens shows
year.only <- c("V052988", "V113848", "V146504A", "V147384")
specimens$CollectionDate <- ifelse(specimens$CatalogueNumber %in% year.only, substr(specimens$CollectionDate, 1, 4), specimens$CollectionDate)
# and one of which only the month is known as the first of it
month.only <- specimens$CatalogueNumber == "V170227"
specimens$CollectionDate[month.only] <- substr(specimens$CollectionDate[month.only], 1, 7)

# A date known only from GBIF may have its day and month exchanged
gbif.only <- specimens$takenFrom == "GBIF 2019"

# Uncertainty: the whole island, for a record placed at its middle since its locality is no more than 'Galiano Island'. The
# others which A. Simon georeferenced have the 50 m which the consolidation script gave them. The rest have no radius recorded
only.island <- str_detect(specimens$LocationName, "^(Gulf Islands; )?Galiano Island$") & specimens$LocationDescription == ""
lat <- as.numeric(specimens$Latitude); lon <- as.numeric(specimens$Longitude)
at.middle <- !is.na(lat) & abs(lat - 48.9333) < 0.02 & abs(lon + 123.45) < 0.02
vague <- str_detect(specimens$Geo_Ref, "generalized to mid Galiano Island") | (specimens$Geo_Ref == "" & only.island & at.middle)
specimens$uncertainty <- ifelse(specimens$takenFrom == "corrected 2021" & specimens$Latitude != "", "50", "")
specimens$uncertainty[vague] <- island_uncertainty(specimens$Latitude[vague], specimens$Longitude[vague])

offshore <- distance_from_island(specimens$Latitude, specimens$Longitude)
specimens$verification <- case_when(
  specimens$Latitude == "" ~ "unable to georeference",
  specimens$takenFrom %in% c("corrected 2021", "target list 2020") | acmispon ~ "verified by data custodian",
  TRUE ~ "requires verification")
specimens$review <- case_when(
  specimens$CatalogueNumber == "V155611" ~ "position and locality (Saltery Bay) are on the mainland, not Galiano",
  specimens$takenFrom != "corrected 2021" & !is.na(offshore) & offshore > 2000 ~ paste0("position is ", round(offshore / 1000, 1), " km from Galiano Island"),
  gbif.only & specimens$LocationName == "" ~ "no locality given on GBIF: placed on Galiano only by its position",
  gbif.only ~ "date from GBIF, whose day and month may be exchanged",
  TRUE ~ "")

misreported <- read_text_csv(file.path(dig.dir, "RBCM_misreported_records_removed_from_Galiano_Island_dataset_2021-12-03.csv"))
specimens$excluded <- ifelse(specimens$CatalogueNumber %in% misreported$CatalogueN, "Mayne Island record, removed by A. Simon 2021-12-03", "")

specimens <- specimens %>% arrange(CatalogueNumber)
write_source(specimens %>% select(all_of(fields), Geo_Ref, coordinateUncertaintyInMeters = uncertainty, foundIn, takenFrom, review, excluded),
             file.path(dig.dir, "RBCM_vascular_plants_all_exports.csv"))

RBCM.dwc <- specimens %>% filter(excluded == "") %>% transmute(
  scientificName = ifelse(Genus == "", ScientificName, join_name(Genus, Species, Subspecies, Variety)), verbatimScientificName = ScientificName,
  kingdom = "Plantae", phylum = "Tracheophyta", family = Family, genus = Genus, specificEpithet = Species, subspecies = Subspecies, variety = Variety,
  institutionCode = "V", catalogNumber = CatalogueNumber, recordedBy = Collector, recordNumber = CollectorsFieldNumber,
  eventDate = CollectionDate, basisOfRecord = "PreservedSpecimen", locality = LocationName, locationRemarks = LocationDescription,
  island = ifelse(str_detect(LocationName, "Parker Island"), "Parker Island", "Galiano Island"), stateProvince = "British Columbia", country = "Canada", countryCode = "CA",
  decimalLatitude = Latitude, decimalLongitude = Longitude, coordinateUncertaintyInMeters = uncertainty,
  georeferenceProtocol = ifelse(takenFrom == "corrected 2021" & Latitude != "", "Coordinates generalized based on mapped locality information", ""),
  georeferenceVerificationStatus = verification, georeferenceRemarks = str_squish(str_replace(paste(Geo_Ref, review, sep = "; "), "^; |; $", "")),
  habitat = HabitatRemarks, verbatimElevation = Elevation, occurrenceRemarks = SpecimenNotes, identifiedBy = Identifier, identificationRemarks = IDNotes)
