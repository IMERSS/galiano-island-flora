# Bring Frank Lomer's Galiano collections and lists together into one file: his 2022 collections, his 2022 list of Gossip
# Island, and his collections for the 2023 Galiano BioBlitz.
#
# Input:  ../records/digitized/Lomer_2022_Galiano_collections.csv
#         ../records/digitized/Lomer_Gossip_Island_plant_list_2022-06-13.csv
#         ../records/raw/Lomer_2023_Galiano_Bioblitz_collections.xls   (sheet Vascular; its Algae sheet holds only
#                                                                             the template's examples)
# Output: ../records/digitized/Lomer_Galiano_collections_and_lists.csv
#         Lomer.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
# Run from this script's directory.

source("source_file_functions.R")

iso_date <- function(x) format(as.Date(x, format = "%Y %b %d"))

c2022 <- read_text_csv(file.path(dig.dir, "Lomer_2022_Galiano_collections.csv")) %>%
  transmute(sourceFile = "Lomer 2022 collections", Herbarium, Family, Genus, Species, SpeciesAuthor = Species.Author, Subspecies, Variety,
            Hybrid, TaxonAsListed = Taxon, Locality = Location, Latitude = Degrees.Lat., Longitude = Degrees.Long, Habitat, Altitude,
            Date = iso_date(Date), Collector, OtherCollectors = Other.Collectors, Number, Notes)

c2023 <- as.data.frame(read_excel(file.path(raw.dir, "Lomer_2023_Galiano_Bioblitz_collections.xls"), sheet = "Vascular", col_types = "text")) %>%
  transmute(sourceFile = "Lomer 2023 BioBlitz collections", Herbarium, Family, Genus, Species, SpeciesAuthor = `Species Author`, Subspecies = "",
            Variety, Hybrid = "", TaxonAsListed = "", Locality = Location, Latitude = as.character(round(as.numeric(`Decimal Latitude`), 6)),
            Longitude = as.character(round(as.numeric(`Decimal Longitude`), 6)), Habitat, Altitude, Date = iso_date(Date), Collector,
            OtherCollectors = `Other Collectors`, Number, Notes)

gossip <- read_text_csv(file.path(dig.dir, "Lomer_Gossip_Island_plant_list_2022-06-13.csv")) %>%
  transmute(sourceFile = "Lomer 2022 Gossip Island list", TaxonAsListed = scientificName, Genus = word(scientificName, 1), Locality = island,
            Latitude = decimalLatitude, Longitude = decimalLongitude, Uncertainty = coordinateUncertaintyInMeters, Date = eventDate, Collector = recordedBy)

lomer <- bind_rows(c2022, c2023, gossip)
lomer[] <- lapply(lomer, blank)
lomer$verbatimScientificName <- ifelse(lomer$TaxonAsListed != "", lomer$TaxonAsListed,
                                       str_replace(join_name(lomer$Genus, lomer$Species, lomer$Subspecies, lomer$Variety), " x ", " × "))
stopifnot(!any(duplicated(lomer$Number[lomer$Number != ""])), !any(duplicated(gossip$TaxonAsListed)), all(!is.na(lomer$Date) & lomer$Date != ""))
write_source(lomer, file.path(dig.dir, "Lomer_Galiano_collections_and_lists.csv"))

list.record <- lomer$sourceFile == "Lomer 2022 Gossip Island list"
Lomer.dwc <- lomer %>% transmute(
  scientificName = verbatimScientificName, verbatimScientificName, kingdom = "Plantae", phylum = "Tracheophyta", family = Family, genus = Genus,
  specificEpithet = Species, subspecies = Subspecies, variety = Variety, institutionCode = Herbarium, datasetName = sourceFile,
  recordedBy = Collector, associatedCollectors = OtherCollectors, recordNumber = Number, eventDate = Date,
  basisOfRecord = ifelse(list.record, "HumanObservation", "PreservedSpecimen"), locality = Locality,
  island = ifelse(list.record, "Gossip Island", "Galiano Island"), stateProvince = "British Columbia", country = "Canada", countryCode = "CA",
  decimalLatitude = Latitude, decimalLongitude = Longitude, coordinateUncertaintyInMeters = Uncertainty,
  georeferenceVerificationStatus = "verified by contributor", habitat = Habitat, verbatimElevation = Altitude, occurrenceRemarks = Notes)
