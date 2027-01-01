# Write one Darwin Core file for each source of the island's plant records, by the rules of ../../scripts/take_sources.R, which is shared between the projects.
# Here are only this island's sources: the older versions in ../records/digitized/archive/DarwinCore, those digitized by digitize_*.R, and what is fetched from
# iNaturalist and GBIF into ../../big_data.
# - Where a source came in several exports, or as plots and vegetation, these are joined first.
# - A record belongs to the source which holds it. Those which another source merely republishes are left out of it: UBC and
#   RBCM specimens in the exports of CPNWH and the BC CDC.
# - A species list compiled from its author's observations, collections and the records of others, e.g. Janszen's of 2003, is a source like the rest,
#   even if an entry may repeat what another source holds, since what each was based on cannot be known. Such an entry has no date or position of its own.
# - Records keep the numbers they have in the consolidated file, e.g. SIMON2021:12.
# Run from this script's directory. It first runs the digitize_*.R scripts of the sources which came in several exports.

source("digitize_RBCM_vascular_plants.R")
source("digitize_Lomer_collections.R")
source("digitize_CPNWH_vascular_plants.R")
source("digitize_CMN_records.R")
source("digitize_Zich_2016_Mount_Sutil_survey.R")
source("digitize_BioBlitz_2017.R")
source("digitize_BC_CDC_occurrences.R")
source("digitize_PMLS_vascular_plants.R")
source("digitize_Laughlin_Lake_East_End_list.R")
source("../../scripts/take_sources.R")

read_dwc <- function(file) {
  x <- read_text_csv(file.path(archive.dir, file))
  names(x)[names(x) == ""] <- "row"
  x[] <- lapply(x, function(v) ifelse(blank(v) == "NA", "", blank(v)))
  x
}

given_names <- function(x) str_replace_all(blank(x), ",\\s*(?=[A-Z])", "; ")

# Put the records of vascular plants first, and give the kingdom and phylum of the source's own groups
by_group <- function(x, group, vascular, others) {
  known <- others[match(group, others$group), ]
  is.vascular <- group %in% vascular
  x$kingdom <- ifelse(is.vascular, "Plantae", blank(known$kingdom)); x$phylum <- ifelse(is.vascular, "Tracheophyta", blank(known$phylum))
  x[order(!is.vascular), ]
}

# ---- Herbaria and collectors, digitized by digitize_*.R ----

both.collectors <- function(x) { x$recordedBy <- joined(x$recordedBy, given_names(x$associatedCollectors)); x }

take("RBCM", RBCM.dwc, "RBCM_vascular_plants_all_exports.csv", read = 264,
  leftOut = "Mayne Island record", replaces = "RBCM_vascular_plant_records_georeferencing_corrected_2021-12-05_DwC.csv")

lomer <- both.collectors(Lomer.dwc)
gossip <- lomer$island == "Gossip Island"
lomer$catalogNumber <- ""
lomer$catalogNumber[gossip] <- paste0("LOMER2022:", seq_len(sum(gossip)))
lomer$georeferenceProtocol <- ifelse(gossip, "Coordinates generalized based on locality information", "coordinates mapped using Garmin GPS")
lomer$georeferencedBy <- ifelse(gossip, "Andrew Simon", "Frank Lomer")
lomer$georeferenceRemarks <- ifelse(gossip, "Plants reported for Gossip Island; georeferencing imprecise", "")
collections.2022 <- lomer$datasetName == "Lomer 2022 collections"
lomer$coordinateUncertaintyInMeters[collections.2022] <- "3"
lomer$georeferenceProtocol[lomer$datasetName == "Lomer 2023 BioBlitz collections"] <- ""
take("Lomer", lomer, "Lomer_Galiano_collections_and_lists.csv",
  replaces = c("Lomer_2022_Galiano_collections_DwC.csv", "Lomer_Gossip_Island_plant_list_2022-06-13.csv"))

cpnwh <- mutate(CPNWH.dwc, recordedBy = joined(recordedBy, associatedCollectors))
take("CPNWH", cpnwh[cpnwh$alsoInSourceFile == "", ], "CPNWH_vascular_plants_all_exports.csv", read = 371,
  leftOut = "specimens of UBC and RBCM, in the files of those sources; Mayne Island records")

zich <- Zich.dwc
take("Zich_2016", zich, "Zich_2016_Mount_Sutil_vascular_plants.csv", prefix = "ZICH2016:")

take("BioBlitz_2017", BioBlitz.dwc, "BioBlitz_2017_vascular_plants.csv", read = nrow(bioblitz), prefix = "BIOBLITZ2017:",
  leftOut = "birds, insects, fungi, slime molds, lichens, bryophytes and a sea lion")

take("PMLS", PMLS.dwc, "PMLS_vascular_plants.csv", read = nrow(pmls), prefix = "PMLS2021:", leftOut = "marine animals and algae")

take("CMN", mutate(CMN.dwc, occurrenceRemarks = joined(occurrenceRemarks, labelled("Sex", sex)), sex = ""), "CMN_Galiano_Island_all_exports.csv", read = 70, leftOut = "Mayne Island record")

# ---- UBC, with the georeferences of 2026-11-14 for specimens without coordinates, and corrections to those with ----

ubc <- read_dwc("UBC_Galiano_Island_vascular_plants_2022-10-31_DwC.csv")
georeferences <- read_text_csv(file.path(dig.dir, "UBC_Galiano_Island_vascular_plants_georeferences_2026-11-14.csv"))
corrections <- read_text_csv(file.path(dig.dir, "UBC_Galiano_Island_vascular_plants_georeference_corrections.csv")) %>% mutate(across(everything(), blank))

ubc_date <- function(x) {
  p <- str_match(x, "^(\\d{4})(?:\\s+([A-Za-z]{3})[a-z]*)?(?:\\s+(\\d{1,2}))?$")
  month <- match(str_to_title(p[, 3]), month.abb)
  case_when(is.na(p[, 2]) ~ x, is.na(month) ~ p[, 2], is.na(p[, 4]) ~ sprintf("%s-%02d", p[, 2], month),
            TRUE ~ sprintf("%s-%02d-%02d", p[, 2], month, as.integer(p[, 4])))
}
ubc <- ubc %>% mutate(institutionCode = "UBC", basisOfRecord = "PreservedSpecimen", verbatimEventDate = eventDate, eventDate = ubc_date(eventDate),
  recordedBy = joined(recordedBy, given_names(Other.Collectors)), geodeticDatum = Geo_Datum, coordinateUncertaintyInMeters = Geo_CoordinateUncertainty,
  georeferencedDate = Geo_Date, georeferenceRemarks = Georeference.Notes, georeferenceSources = "", georeferenceVerificationStatus = "",
  family = Family_Genus.list..Family,
  identificationQualifier = Qualifier, previousIdentifications = Originally.identified.as,
  identificationRemarks = joined(Annotation.1, Annotation.2, Annotation.3, More.annotations))

at <- match(ubc$catalogNumber, georeferences$catalogNumber)
use <- which(!is.na(at) & ubc$decimalLatitude == "")
for (f in setdiff(names(georeferences), "catalogNumber")) ubc[[f]][use] <- blank(georeferences[[f]][at[use]])

# A correction is of one specimen, by its catalogNumber, or else of all those of a collector at the position in error. Every field of
# the new georeference replaces that of the old, also if empty. UBC's own position is kept, in verbatimLatitude and verbatimLongitude.
# It is applied only while UBC still gives the position in error. If a new export of UBC gives another, that is kept, and reported
stopifnot(!duplicated(ubc$catalogNumber))
for (i in seq_len(nrow(corrections))) {
  this <- corrections[i, ]
  use <- ubc$decimalLatitude == this$verbatimLatitude & ubc$decimalLongitude == this$verbatimLongitude &
    (if (this$catalogNumber != "") ubc$catalogNumber == this$catalogNumber else str_detect(ubc$recordedBy, fixed(this$recordedBy)))
  if (!any(use)) warning("UBC no longer gives ", this$verbatimLatitude, ", ", this$verbatimLongitude, " for ", if (this$catalogNumber != "") this$catalogNumber else this$recordedBy,
    ": correction not applied. Check it in UBC_Galiano_Island_vascular_plants_georeference_corrections.csv")
  for (f in setdiff(names(corrections), c("catalogNumber", "recordedBy"))) ubc[[f]][use] <- this[[f]]
}
ubc$georeferenceVerificationStatus <- case_when(ubc$georeferenceVerificationStatus != "" ~ ubc$georeferenceVerificationStatus,
  ubc$decimalLatitude == "" ~ "unable to georeference", TRUE ~ "requires verification")

# Determined by Frank Lomer, 20 November 2024
claytonia <- ubc$catalogNumber == "V156682"
ubc$previousIdentifications[claytonia] <- joined(ubc$previousIdentifications[claytonia], ubc$scientificName[claytonia])
ubc$verbatimIdentification <- ubc$scientificName
ubc$scientificName[claytonia] <- "Claytonia perfoliata"
ubc$identificationRemarks[claytonia] <- joined(ubc$identificationRemarks[claytonia], "Claytonia perfoliata, F. Lomer 2024-11-20")
take("UBC", ubc, c("UBC_Galiano_Island_vascular_plants_2022-10-31_DwC.csv", "UBC_Galiano_Island_vascular_plants_georeferences_2026-11-14.csv",
  "UBC_Galiano_Island_vascular_plants_georeference_corrections.csv"))

# ---- BC Conservation Data Centre, only its own observations ----

# Its list of records, then the observations which only its publicly available occurrences report

cdc <- read_dwc("BC_Conservation_Data_Centre_Galiano_Island_SAR_2019-10-24_DwC.csv")
n <- nrow(cdc)
cdc <- cdc %>% filter(institutionCode == "CDC") %>%
  mutate(kingdom = "Plantae", phylum = "Tracheophyta", eventRemarks = basisOfRecord, basisOfRecord = "HumanObservation", datasetName = "BC Conservation Data Centre 2019",
         occurrenceRemarks = joined(occurrenceRemarks, labelled("BC CDC element", ElementSubnationalID)))
reintroduced <- cdc$scientificName == "Meconella oregana" & str_detect(cdc$recordedBy, "Chalifour")
cdc$establishmentMeans <- ifelse(reintroduced, "nativeReintroduced", "")
cdc$occurrenceRemarks[reintroduced] <- paste0("One plant, likely the result of seed re-introduction in 2013 (Erickson 2022). ", cdc$occurrenceRemarks[reintroduced])
take("BC_CDC", bind_rows(cdc, CDC.dwc), c("BC_Conservation_Data_Centre_Galiano_Island_SAR_2019-10-24_DwC.csv", "BC_CDC_publicly_available_occurrences.csv"),
  read = n + nrow(cdc.occurrences), prefix = "BCCDC2019:",
  leftOut = "specimens of UBC and RBCM, in the files of those sources; visits which found no plants; observations in both of its lists",
  replaces = "Erickson_2022_DL21_DL22_BC_CDC_rare_element_occurrences_DwC.csv (a query of the BC CDC's occurrences, not a survey)")

# ---- iNaturalist, from the current download alone ----

take_inaturalist(replaces = "iNaturalist_vascular_plant_observations_2022-10-16_DwC.csv")

# ---- Unpublished lists and surveys whose Darwin Core files hold only their own columns ----

brothers <- read_dwc("Brothers_2020_Galiano_Records_DwC.csv")
n <- nrow(brothers)
brothers$group <- case_when(brothers$Phylum != "Streptophyta" ~ "other", brothers$Subclass == "Bryidae" ~ "Bryophyta", brothers$Subclass == "Marchantiidae" ~ "Marchantiophyta", TRUE ~ "Tracheophyta")
brothers <- brothers %>% arrange(group != "Tracheophyta") %>%
  mutate(datasetName = ifelse(blank(datasetName) == "", "Brothers 2020 Galiano records", datasetName), scientificNameAuthorship = Author, vernacularName = `Common Name`, eventDate = str_replace(eventDate, "^(\\d{4})(\\d{2})(\\d{2})$", "\\1-\\2-\\3"),
         basisOfRecord = ifelse(institutionCode == "UBC", "PreservedSpecimen", "HumanObservation"), georeferenceVerificationStatus = "unable to georeference",
         kingdom = Kingdom, phylum = ifelse(group == "other", Phylum, group), class = ifelse(group == "other", Class, ""), order = Order, family = Family)
take("Brothers_2020", brothers, "Brothers_2020_Galiano_Records_DwC.csv", read = n, prefix = "BROTHERS2020:")

survey <- function(x, reference, ...) mutate(x, basisOfRecord = "HumanObservation", bibliographicCitation = reference, associatedReferences = reference, ...)

dl63 <- read_dwc("DL63_veg_list_2001-2002_DwC.csv")
n <- nrow(dl63)
moss <- function(group) data.frame(group, kingdom = "Plantae", phylum = "Bryophyta")
dl63 <- dl63 %>% filter(scientificName != "") %>% { by_group(., .$Group, "vascular", moss("bryophyte")) } %>% survey(
  "Gaylor N, Scholz O, Erickson K (2002) Restoration Plan for District Lot 63 of the Pebble Beach Nature Reserve, Galiano Island, BC. Unpublished report. Available online: https://www.for.gov.bc.ca/hfd/library/fia/2002/FIA2002MR003.pdf",
  datasetName = "DL63 veg list 2001-2002", recordedBy = "Nathan Gaylor; Odin Scholz; Keith Erickson", eventDate = "2001/2002", vernacularName = Common,
  locality = "District Lot 63, Pebble Beach Reserve", decimalLatitude = "48.946327", decimalLongitude = "-123.493078", coordinateUncertaintyInMeters = "380",
  georeferencedBy = "Andrew Simon", georeferenceVerificationStatus = "requires verification",
  georeferenceProtocol = "coordinates generalized based on locality information: centroid of District Lot 63; positional accuracy defining a circle that encompasses the property",
  occurrenceRemarks = joined(labelled("Total species cover", `Total Spp. Cover`), labelled("Relative presence (%)", `Relative Presence (%)`)))
take("Gaylor_et_al_2002_DL63", dl63, "DL63_veg_list_2001-2002_DwC.csv", read = n, prefix = "GCA2002:", leftOut = "row without a name")

bog <- read_dwc("Galiano_Bog_Plant_List_Roemer_2000_DwC.csv")
n <- nrow(bog)
bog <- bog %>% { by_group(., .$Group, "vascular plants", tribble(~group, ~kingdom, ~phylum, "bryophytes", "Plantae", "Bryophyta",
  "charophytes", "Plantae", "Charophyta", "lichens", "Fungi", "Ascomycota")) } %>% survey("Roemer H (2000) Galiano Bog Plant List. Unpublished species list.",
  datasetName = "Galiano Bog Plant List", locality = "Ecological Reserve 128", decimalLatitude = "48.983313", decimalLongitude = "-123.55665",
  coordinateUncertaintyInMeters = "80", georeferencedBy = "Andrew Simon", georeferenceProtocol = "coordinates generalized based on locality information",
  georeferenceVerificationStatus = "verified by data custodian", occurrenceRemarks = joined(labelled("Abundance", Abundance.Notes), Notes))
take("Roemer_2000_Galiano_Bog", bog, "Galiano_Bog_Plant_List_Roemer_2000_DwC.csv", read = n, prefix = "ROEMER2000:")

hunterston <- read_dwc("Hunterston_Farms_Bioblitz_2010_sorted_2022-10-16_DwC.csv")
n <- nrow(hunterston)
animals <- c(Amphibians = "Chordata", Annelids = "Annelida", Arachnid = "Arthropoda", Birds = "Chordata", Cnidarians = "Cnidaria", Crustaceans = "Arthropoda",
  Ctenophores = "Ctenophora", Echinoderms = "Echinodermata", Fish = "Chordata", Insects = "Arthropoda", Mammals = "Chordata", `Marine molluscs` = "Mollusca",
  Reptiles = "Chordata", Springtails = "Arthropoda", `Terrestrial molluscs` = "Mollusca")
hunterston.groups <- bind_rows(data.frame(group = names(animals), kingdom = "Animalia", phylum = unname(animals)),
  tribble(~group, ~kingdom, ~phylum, "Mosses", "Plantae", "Bryophyta", "Lichens", "Fungi", "Ascomycota", "Fungi", "Fungi", ""))
hunterston <- hunterston %>% { by_group(., .$Group, "Plants", hunterston.groups) } %>%
  mutate(kingdom = ifelse(scientificName == "Leathesia marina", "Chromista", kingdom),  # a brown alga, listed among the echinoderms
         phylum = ifelse(scientificName == "Leathesia marina", "Ochrophyta", phylum)) %>% survey(
  "Hunterston Farms (2010) Hunterston Farm Stewardship Report: A Review of the 2010 BioBlitz. Unpublished species list.",
  locality = "Hunterston Farms", coordinateUncertaintyInMeters = "50", georeferencedBy = "Andrew Simon", fieldNumber = labelled("Zone", Zone),
  georeferenceProtocol = "coordinates generalized based on locality information", georeferenceVerificationStatus = "verified by data custodian")
take("Hunterston_2010", hunterston, "Hunterston_Farms_Bioblitz_2010_sorted_2022-10-16_DwC.csv", read = n, prefix = "HUNTERSTON2010:")

# The checklist abbreviates a genus to its initial after its first species, and sometimes where no species of it precedes
janszen <- read_dwc("Janszen_2003_Outer_Gulf_Islands_Vascular_Plant_Checklist_DwC.csv")
janszen$verbatimIdentification <- janszen$scientificName
janszen$scientificName <- str_replace(janszen$scientificName, "^Carex\\. ", "Carex ")
first.of.genus <- c("G. palustre" = "Gnaphalium", "G. squarrosa" = "Grindelia", "L. purpureum" = "Lamium", "L. nudicaulis" = "Leontodon", "L. uniflorus" = "Lycopus",
  "P. monticola" = "Pinus", "P. tenellus" = "Plagiobothrys", "P. amphibium" = "Polygonum", "P. brectholdii" = "Potamogeton", "P. norvegica" = "Potentilla",
  "R. islandica" = "Rorippa", "R. laciniatus" = "Rubus", "S. decumbens ssp. occidentalis" = "Sagina", "S. lucida" = "Salix", "S. crassicaulis" = "Sanicula",
  "S. album" = "Sedum", "S. cooleyae" = "Stachys", "T. vulgare" = "Tanacetum", "U. vulgaris" = "Utricularia", "V. pallens" = "Viola")
genus <- ""
for (i in seq_len(nrow(janszen))) {
  name <- janszen$scientificName[i]
  if (!str_detect(name, "^[A-Z]\\. ")) genus <- word(name, 1) else {
    if (name %in% names(first.of.genus)) genus <- first.of.genus[[name]]
    stopifnot(substr(genus, 1, 1) == substr(name, 1, 1))
    janszen$scientificName[i] <- str_replace(name, "^[A-Z]\\.", genus)
  }
}
# His own sheet for all the islands has the sources of each entry, e.g. 'S,M,G Roemer'
master <- as.data.frame(suppressMessages(read_excel(file.path(raw.dir, "Harvey_Janszen_SGI_Plant_List-2001-08-26.xls"), sheet = "OuterGulfIslands", col_types = "text", col_names = FALSE)))
master[[1]] <- str_replace(master[[1]], "^Carex\\. ", "Carex ")
parsed <- parse_names(janszen$scientificName)
at <- match(parsed$name, parse_names(blank(master[[1]]))$name)
# He has some at the species in one and an infrataxon in the other: match those whose species is in the master sheet once
master.species <- word(parse_names(blank(master[[1]]))$name, 1, 2)
once <- !master.species %in% master.species[duplicated(master.species)]
at <- coalesce(at, ifelse(once, seq_along(master.species), NA)[match(word(parsed$name, 1, 2), ifelse(once, master.species, NA), incomparables = NA)])
take("Janszen_2003", janszen %>% transmute(verbatimIdentification, scientificName, basisOfRecord = "MaterialCitation", recordedBy = "Harvey Janszen",
    datasetName = "Outer Gulf Islands Vascular Plant Checklist",
    bibliographicCitation = "Janszen H (2003) Outer Gulf Islands Vascular Plant Checklist, August 10, 2003. Unpublished species list.",
    associatedReferences = bibliographicCitation, georeferenceVerificationStatus = "unable to georeference",
    occurrenceRemarks = joined("entry of a species list compiled from its author's observations and collections and the records of others",
      labelled("islands and sources as listed", ifelse(is.na(at), "", master[[9]][at])))),
  c("Janszen_2003_Outer_Gulf_Islands_Vascular_Plant_Checklist_DwC.csv", "raw/Harvey_Janszen_SGI_Plant_List-2001-08-26.xls"), prefix = "JANSZEN2003:")

laughlin <- read_dwc("Laughlin_Vegetation_Data_2002-08-20_DwC.csv") %>% survey(
  "Erickson K, Gates S (2002) Laughlin Lake Vegetation Community Mapping. Unpublished species list.",
  datasetName = "Laughlin Lake Vegetation Community Mapping", recordedBy = "Keith Erickson; Steven Gates", eventDate = "2002-08-20", vernacularName = `Common name`,
  locality = "Laughlin Lake", decimalLatitude = "48.949777", decimalLongitude = "-123.505732", coordinateUncertaintyInMeters = "360",
  georeferenceProtocol = "coordinates generalized based on locality information", georeferenceVerificationStatus = "verified by data custodian",
  fieldNumber = labelled("Polygon #", `Polygon #`),
  occurrenceRemarks = joined(labelled("Dominance", Dominance), labelled("Percent cover", recode(`% cover`, P = "present but less than 1%", n = "not estimated"))))
take("Erickson_Gates_2002_Laughlin_Lake", laughlin, "Laughlin_Vegetation_Data_2002-08-20_DwC.csv", prefix = "GCA2002-2:")

take("GCA_Laughlin_Lake_East_End", EastEnd.dwc, "GCA_Laughlin_Lake_East_End.csv", prefix = "GCALAUGHLIN:")

plots <- read_dwc("Roemer_2004_Mt_Sutil_plot_metadata_DwC.csv")
roemer <- read_dwc("Roemer_2004_Mt_Sutil_vegetation_DwC.csv")
n <- nrow(roemer)
stopifnot(all(roemer$plot %in% plots$plot), !any(duplicated(plots$plot)))
mosses <- c("Racomitrium", "Dicranum", "Polytrichum", "Homalothecium")
roemer <- roemer %>% { by_group(., ifelse(.$layer == "moss/lichen", .$layer, "vascular"), "vascular", moss("none")) } %>%
  mutate(kingdom = ifelse(layer == "moss/lichen" & word(scientificName, 1) %in% mosses, "Plantae", kingdom), phylum = ifelse(layer == "moss/lichen" & word(scientificName, 1) %in% mosses, "Bryophyta", phylum)) %>% left_join(plots, by = "plot") %>% survey(
  "Roemer H (2004) Perennial Grass Communities on Mount Sutil. Unpublished species list.",
  datasetName = "Perennial Grass Communities on Mount Sutil", recordedBy = "Hans Roemer", eventDate = "2004-07", locality = "Mount Sutil",
  coordinateUncertaintyInMeters = "3", georeferenceProtocol = "Coordinates mapped by GPS", georeferenceVerificationStatus = "verified by data custodian",
  fieldNumber = labelled("Plot", plot), occurrenceRemarks = joined(labelled("Layer", layer), labelled("Abundance", abundance), note,
    labelled("Aspect (degrees)", aspect.degrees), labelled("Slope (percent)", slope.percent), labelled("Coarse fragment (percent)", est.percent.coarse.fragment),
    labelled("Open soil or rock (percent)", percent.open.soil.or.rock), labelled("Litter and dead wood (percent)", percent.litter.and.dead.wood)))
take("Roemer_2004_Mount_Sutil", roemer, c("Roemer_2004_Mt_Sutil_vegetation_DwC.csv", "Roemer_2004_Mt_Sutil_plot_metadata_DwC.csv"), read = n,
  prefix = "ROEMER2004:")

transects <- read_dwc("Simon_2018_transect_coordinates_DwC.csv")
names(transects) <- c("TID", "latitude", "longitude", "note")
transects <- distinct(transects)
stopifnot(!any(duplicated(transects$TID)))
simon <- read_dwc("Simon_2018_vegetation_data_DwC.csv")
n <- nrow(simon)
# Records of transects without coordinates come last, so that the others keep their numbers
simon <- simon %>% filter(scientificName != "") %>% left_join(transects, by = "TID") %>% arrange(is.na(latitude)) %>% survey(
  "Simon ADF, Marx HE, Starzomski BM (2021) Phylogenetic restriction of plant invasion in drought-stressed environments: Implications for insect-pollinated plant communities in water-limited ecosystems. Ecology and Evolution 11: 10042-10053. https://doi.org/10.1002/ece3.7776",
  datasetName = "Phylogenetic restriction of plant invasion in drought-stressed environments: Implications for insect-pollinated plant communities in water-limited ecosystems",
  recordedBy = "Andrew Simon", family = Family,
  decimalLatitude = latitude, decimalLongitude = longitude, georeferenceRemarks = note, fieldNumber = SID,
  coordinateUncertaintyInMeters = ifelse(is.na(latitude), "", "3"), georeferenceProtocol = ifelse(is.na(latitude), "", "Coordinates mapped by GPS"),
  georeferenceVerificationStatus = ifelse(is.na(latitude), "unable to georeference", "verified by data contributor"),
  samplingProtocol = "Counts of flowering shoots as observed along 15 m belt transects (2 m wide), recorded at one meter intervals and summed by transect",
  occurrenceRemarks = labelled("Count", Count))
take("Simon_2018", simon, c("Simon_2018_vegetation_data_DwC.csv", "Simon_2018_transect_coordinates_DwC.csv"), read = n, prefix = "SIMON2021:",
  leftOut = "rows without a name")

# ---- Lists and surveys already in full Darwin Core ----

ready <- tribble(
  ~source, ~file, ~prefix,
  "Erickson_2016_DL21_DL22", "Erickson_2016_DL21_DL22_Mount_Sutil_baseline_plot_vegetation_DwC.csv", "ERICKSON2016:",
  "Fairbarns_2016", "Fairbarns_2016_Rock_Bluff_System_vascular_plant_survey_DwC.csv", "FAIRBARNS2016:",
  "Scholz_Janszen_2004", "Scholz_Janszen_2004_Mount_Sutil_REM_Lot_23_baseline_DwC.csv", "SCHOLZJANSZEN2004:",
  "Turner_et_al_1998_Pebble_Beach", "Turner_Erickson_Canfield_1998_Pebble_Beach_vegetation_inventory_DwC.csv", "TURNER1998:",
  "Huggins_2019_DL64", "Huggins_2019_DL64_Cable_Bay_preliminary_survey_DwC.csv", "HUGGINS2019:",
  "Taylor_2012", "Taylor_2012_Galiano_Island_vascular_plant_record_DwC.csv", "TAYLOR2012:",
  "GCA_2009_Master_List", "GCA_2009_Galiano_Species_Master_List_DwC.csv", "GCAMASTERLIST2009:",
  "DL57_Millard_Learning_Centre", "DL57_Millard_Learning_Centre_flora_inventory_2012-2015_DwC.csv", "DL57MLC:",
  "Huggins_Thompson_2023_Quadra_Hill", "Huggins_Thompson_2023_Quadra_Hill_baseline_survey_DwC.csv", "QUADRAHILL2023:",
  "Searle_2001_Trincomali", "Searle_2001_Trincomali_Nature_Sanctuary_plant_list_DwC.csv", "TRINCOMALI2001:",
  "Erickson_2009_Collins_Westbourne", "Collins_Westbourne_Covanent_Baseline Report_Consolidated_data_DwC.csv", "COLLINS2009:",
  "Erickson_2010_Crystal_Mountain", "Crystal_Mountain_Species_DwC.csv", "CRYSTALMTN2010:",
  "Thompson_2011_Retreat_Island", "Celeste_Thompson_2011_Plants_of_Retreat_Island_DwC.csv", "THOMPSON2011:")
# Fairbarns' survey of the open bluffs is Appendix 3 of Erickson's baseline report, whose complete species list, Appendix 2, repeats
# plants found in it. Those which the baseline's own plots and descriptions don't have are Fairbarns' finds alone
fairbarns.finds <- c("Achillea millefolium", "Bellis perrenis", "Brodiaea hyacinthina", "Cerastium arvense", "Crataegus monogyna", "Cynosurus echinatus",
  "Delphinium menziesii", "Fragaria vesca", "Lomatium utriculatum", "Mahonia aquifolium", "Mimulus alsinoides", "Sanicula graveolens",
  "Sedum spathulifolium", "Senecio jacobaea", "Sonchus oleraceus", "Verbascus thapsus")
for (i in seq_len(nrow(ready))) {
  x <- read_dwc(ready$file[i])
  x <- x[order(x$phylum != "Tracheophyta"), ]
  aside <- rep("", nrow(x))
  if (ready$source[i] == "Erickson_2016_DL21_DL22") {
    again <- str_detect(x$samplingProtocol, "^species list") & x$verbatimScientificName %in% fairbarns.finds
    stopifnot(sum(again) == length(fairbarns.finds))
    aside[again] <- "recorded in Fairbarns' survey"
  }
  if (ready$source[i] == "Fairbarns_2016") {
    x$eventDate <- "2016-04-18/2016-07-01"
    x$eventRemarks <- "surveyed April 18-19, May 18-19 and June 30-July 1, 2016"
  }
  take(ready$source[i], x, ready$file[i], prefix = ready$prefix[i], asideFor = aside)
}

# ---- GBIF, whose records go each to the source which holds it ----

take_gbif(own = "PMLS")

# Some of CMN's localities are at sea
for (s in setdiff(names(taken), "CMN")) taken[[s]]$x$island[taken[[s]]$x$island == ""] <- "Galiano Island"

write_sources(reinterpreted = data.frame(from = "Carex rostrata", to = "Carex utriculata",
  remark = "reported as Carex rostrata; reinterpreted as Carex utriculata by taxon key rule (coastal BC reports of C. rostrata refer to C. utriculata)"))
