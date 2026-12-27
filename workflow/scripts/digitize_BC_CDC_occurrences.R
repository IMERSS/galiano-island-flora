# Digitize the observations reported by the BC Conservation Data Centre's publicly available occurrences of Galiano Island's
# vascular plants at risk, which its list of records of the same week, already digitized, does not have.
#
# Input:  ../records/raw/BC_CDC_publicly_available_occurrences_2019-10-24.csv         13 occurrences, 12 of vascular plants
#         ../records/raw/BC_CDC_publicly_available_occurrences_2019-10-21_shapes.zip  the same, as mapped by the BC CDC
#         ../records/raw/BC_CDC_Galiano_SAR_2019-10-24.xlsx                           its list of records, not read here: it is
#         digitized as ../records/digitized/archive/DarwinCore/BC_Conservation_Data_Centre_Galiano_Island_SAR_2019-10-24_DwC.csv
# Output: ../records/digitized/BC_CDC_publicly_available_occurrences.csv, one row for each observation or specimen reported
#         CDC.dwc, the Darwin Core form of those used, written by write_one_DwC_file_per_source.R
#
# An occurrence is an account of one place, which may report several visits. Each is a row here, transcribed from the account, with
# inFile giving the source whose file already has it. Visits which found no plants are given as absent, and are not used.
# The two specimens cited which no export of the RBCM has are used, as material citations.
# Run from this script's directory.

source("source_file_functions.R")

cdc.accounts <- read_text_csv(file.path(raw.dir, "BC_CDC_publicly_available_occurrences_2019-10-24.csv"))
cdc.visits <- tribble(
  ~occurrence, ~eventDate, ~recordedBy, ~individualCount, ~basisOfRecord, ~status, ~inFile, ~locality, ~remarks,
  "1316", "1981-09-30", "Harvey Janszen", "", "MaterialCitation", "present", "", "south of Stockade Hill, Section L20", "Shallow water lake. Specimen of H. Janszen at the Royal British Columbia Museum",
  "1144", "1980-04-11", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Mount Sutil", "",
  "1144", "2004-03-24", "", "", "HumanObservation", "absent", "", "Mount Sutil", "Not found during surveys for the COSEWIC status report",
  "1144", "2014-03", "L. Chalifour", "1", "HumanObservation", "present", "BC_CDC", "Mount Sutil", "",
  "10731", "2012-09-05", "T. Chatwin", "150", "HumanObservation", "present", "BC_CDC", "0.75 km east of Spotlight Cove", "",
  "4783", "1993-04-26", "Hans Roemer", "1", "HumanObservation", "present", "", "Dionisio Point Provincial Park, on little island connected to the mainland at low tide", "One plant only in coastal oak meadow with Erythronium oregonum, Fritillaria lanceolata, introduced grasses and a rich diversity of herbs (Roemer 1993)",
  "2867", "1976-07-13", "Harvey Janszen", "", "MaterialCitation", "present", "", "Mount Sutil", "On conglomerate rock outcrop with Sedum, moss, etc. Specimen V087223, H. Janszen 899, at the Royal British Columbia Museum",
  "2867", "1996-05-31", "A. Hawryzki", "3000", "HumanObservation", "present", "BC_CDC", "Mount Sutil", "",
  "6514", "1980-04-11", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Mount Sutil", "",
  "6514", "2004", "", "", "HumanObservation", "absent", "", "Mount Sutil", "Not seen",
  "6514", "2011-05-20", "Parks Canada Agency", "", "HumanObservation", "absent", "", "Mount Sutil", "No plants observed",
  "13833", "2015-06-05", "Andrew Simon", "3", "HumanObservation", "present", "BC_CDC", "southwest of Quadra Hill", "",
  "11986", "1993-04-26", "Hans Roemer", "", "HumanObservation", "present", "BC_CDC", "Dionisio Point", "",
  "5090", "1982-07-23", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Trincomali Channel", "",
  "5090", "1984-06-02", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Trincomali Channel", "",
  "5090", "1996-05-21", "J. L. Penny", "300", "PreservedSpecimen", "present", "RBCM", "Trincomali Channel", "",
  "5090", "2002-06-26/2002-07-14", "Harvey Janszen", "1650", "HumanObservation", "present", "", "Trincomali Channel, south of cove off Porlier Pass Road", "1,650 plants along approximately 1,380 m of shoreline cliffs, with a small gap where there are breaks in the cliffs",
  "5090", "2010-05-30", "C. Maslovat", "1738", "HumanObservation", "present", "BC_CDC", "Trincomali Channel", "",
  "5090", "2018-03-28", "K. Emmings", "", "HumanObservation", "present", "", "Trincomali Channel, south of cove off Porlier Pass Road", "Robust population of flowering plants on shoreline cliff ledges, observed from kayak",
  "461", "1983-03-27", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Bellhouse Provincial Park", "",
  "6708", "2003-04/2003-05", "Frank Lomer", "150", "PreservedSpecimen", "present", "UBC", "Matthews Point", "",
  "6708", "2003-06", "Harvey Janszen", "", "HumanObservation", "present", "", "Matthews Point", "670+ plants on dry mid to upper slopes",
  "6708", "2003-06", "Harvey Janszen", "", "HumanObservation", "present", "", "Bluffs Park, downslope from the trail", "390+ plants over 512 square m on dry mid-slopes of an open Pseudotsuga menziesii - Acer macrophyllum - Quercus garryana woodland",
  "6708", "2004-05-13", "G. Douglas", "", "HumanObservation", "present", "BC_CDC", "Matthews Point", "",
  "6708", "2018-05-24", "Andrew Simon", "75", "HumanObservation", "present", "", "Bluffs Park", "A total of 75 plants. There is a fair bit of broom in the area, and it's possible that plants extend further downslope",
  "6559", "1982-05-10", "Harvey Janszen", "", "PreservedSpecimen", "present", "RBCM", "Bodega Ridge", "",
  "6559", "1998-04-10", "Frank Lomer", "", "PreservedSpecimen", "present", "UBC", "Bodega Ridge", "",
  "6559", "2004-05-13", "S. Smith", "", "HumanObservation", "absent", "", "Bodega Ridge", "No plants found",
  "6559", "2011-05-11", "Parks Canada Agency", "", "HumanObservation", "absent", "", "Bodega Ridge", "No plants found",
  "6559", "2014-05-12", "Frank Lomer", "", "HumanObservation", "absent", "", "Bodega Ridge", "No plants found")
stopifnot(setequal(cdc.visits$occurrence, cdc.accounts$`Occurrence ID`[cdc.accounts$`Element Type` == "Vascular Plant"]))

# The position of an occurrence is a point within the area mapped for it, its centre where that falls within, and its uncertainty the
# distance from there to the furthest edge
shapes.dir <- tempfile(); unzip(file.path(raw.dir, "BC_CDC_publicly_available_occurrences_2019-10-21_shapes.zip"), exdir = shapes.dir)
cdc.areas <- st_transform(st_read(list.files(shapes.dir, "\\.shp$", full.names = TRUE), quiet = TRUE), 32610)
cdc.places <- bind_rows(lapply(seq_len(nrow(cdc.areas)), function(i) {
  area <- st_geometry(cdc.areas)[i]
  point <- st_centroid(area)
  if (!st_within(point, area, sparse = FALSE)[1, 1]) point <- suppressWarnings(st_point_on_surface(area))
  at <- st_coordinates(st_transform(point, 4326))
  data.frame(occurrence = as.character(cdc.areas$OCCR_ID[i]), number = as.character(cdc.areas$EO_NUM[i]), element = as.character(cdc.areas$ELEMENT_SU[i]),
    latitude = sprintf("%.5f", at[, 2]), longitude = sprintf("%.5f", at[, 1]),
    uncertainty = as.character(ceiling(max(st_distance(point, st_cast(st_convex_hull(area), "POINT"))))))
}))

cdc.occurrences <- cdc.visits %>%
  left_join(transmute(cdc.accounts, occurrence = `Occurrence ID`, scientificName = `Scientific Name`, vernacularName = `English Name`, habitat = `General Description`), by = "occurrence") %>%
  left_join(cdc.places, by = "occurrence") %>% mutate(habitat = str_remove_all(habitat, "<[^>]+>")) %>%
  select(occurrence, element, number, scientificName, vernacularName, everything())
stopifnot(!is.na(cdc.occurrences$latitude), !is.na(cdc.occurrences$scientificName))
write_source(cdc.occurrences, file.path(dig.dir, "BC_CDC_publicly_available_occurrences.csv"))

CDC.dwc <- cdc.occurrences %>% filter(status == "present", inFile == "") %>% transmute(
  scientificName, vernacularName, kingdom = "Plantae", phylum = "Tracheophyta", institutionCode = "CDC", datasetName = "BC Conservation Data Centre 2019", basisOfRecord,
  recordedBy, individualCount, eventDate, locality, habitat, eventRemarks = paste0("Observation, EO", number),
  occurrenceRemarks = paste0(remarks, "; BC CDC element: ", element, "; BC CDC occurrence: ", occurrence),
  decimalLatitude = latitude, decimalLongitude = longitude, geodeticDatum = "WGS84", coordinateUncertaintyInMeters = uncertainty,
  georeferencedBy = "BC Conservation Data Centre", georeferenceSources = "BC CDC Species and Ecosystems at Risk, publicly available occurrences, 2019-10-21",
  georeferenceProtocol = "a point within the area mapped for the occurrence; the uncertainty is the distance to its furthest edge",
  georeferenceVerificationStatus = "requires verification")
