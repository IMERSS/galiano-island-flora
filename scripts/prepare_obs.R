library(dplyr)
library(stringr)
library(sf)

source("scripts/utils.R")
source("scripts/project.R")
source("scripts/source_files.R")

# Reduce columns in obs data for visualisation

rawObs <- timedFread(file.path("big_data", config$ultimateCatalogue))

# Every position is the true one, except of the few observations for which iNaturalist gives none but that which it has
# moved, and the plants of a survey which gives none, whose records were all put at one point of its site. These are left
# unmapped
moved <- str_detect(coalesce(rawObs$georeferenceRemarks, ""), "^(position obscured by iNaturalist|site-level georeference)")
filtered <- rawObs %>% select(-georeferenceRemarks)
filtered$decimalLatitude[moved] <- NA
filtered$decimalLongitude[moved] <- NA

# Positions far from Galiano Island are errors in the source - e.g. latitude 8.87 for 48.87, or longitude -122.38 for
# -123.38 - which would stretch any fit of the map to the records across the continent. They are withheld, leaving the
# record unmapped, and listed in tabular_data/Galiano_Tracheophyta_bad-coordinates.csv to be corrected at the source
outside <- !is.na(filtered$decimalLatitude) &
  (filtered$decimalLatitude < 48.80 | filtered$decimalLatitude > 49.08 |
   filtered$decimalLongitude < -123.70 | filtered$decimalLongitude > -123.20)
timedWrite(filtered[outside, ] %>% select(scientificName, eventDate, recordedBy, occurrenceID, catalogNumber, decimalLatitude,
                                          decimalLongitude), "tabular_data/Galiano_Tracheophyta_bad-coordinates.csv")
filtered$decimalLatitude[outside] <- NA
filtered$decimalLongitude[outside] <- NA

# Positions more than 100 m from any shore of Galiano Island or its islets, from spatial_data/vectors/Land.geojson, clipped
# from the Salish Sea islands layer of janszen-legacy-storymap - whether in the water or on a neighbouring island - are
# noise, e.g. a generalised or mistyped position, and are likewise withheld, leaving the record unmapped, and listed in
# tabular_data/Galiano_Tracheophyta_offshore-coordinates.csv. Positions within 100 m of a shore are kept, since the
# shoreline is drawn coarsely and plants of the beaches and bluffs are recorded at its edge
sf::sf_use_s2(FALSE)
neighbours <- c("Mayne Island", "Saltspring Island", "Vancouver Island", "North America", "Valdes Island", "North Pender Island", "Prevost Island",
                "Saturna Island", "Samuel Island", "Curlew Island", "Georgeson Island", "Thetis Island", "Penelakut Island", "Tent Island", "Reid Island",
                "Hall Island", "Norway Island", "Mowgli Island", "Secretary Islands", "Wallace Island", "Pylades Island", "De Courcy Island",
                "De Courcy Group", "Ruxton Island", "Whaleboat Island")
land <- st_read("spatial_data/vectors/Land.geojson", quiet = TRUE) %>% filter(!Name %in% neighbours) %>% st_transform(3005) %>% st_union()
located <- which(!is.na(filtered$decimalLatitude))
points <- st_transform(st_as_sf(filtered[located, ], coords = c("decimalLongitude", "decimalLatitude"), crs = 4326), 3005)
offshore <- located[as.numeric(st_distance(points, land)) > 100]
wg("Withholding the positions of {length(offshore)} records more than 100 m from a shore of Galiano or its islets")
timedWrite(filtered[offshore, ] %>% select(scientificName, eventDate, recordedBy, occurrenceID, catalogNumber, decimalLatitude,
                                           decimalLongitude), "tabular_data/Galiano_Tracheophyta_offshore-coordinates.csv")
filtered$decimalLatitude[offshore] <- NA
filtered$decimalLongitude[offshore] <- NA

rawAssigned <- timedFread(file.path("tabular_data", config$summaryAssigned))

# The species held in the tree of taxa above their infrataxa, whose records are shown though they aren't on the checklist -
# see scripts/prepare_provisional_taxa.R
heldSpecies <- timedFread(file.path("tabular_data", config$summaryAssignedTaxa)) %>%
  filter(rank == "species", !id %in% rawAssigned$iNaturalistTaxonId) %>%
  transmute(scientificName = iNaturalistTaxonName, iNaturalistTaxonId = id)

assigned <- bind_rows(rawAssigned %>% select(c(scientificName, iNaturalistTaxonId)), heldSpecies) %>%
  mutate(iNaturalistTaxonId = as.character(iNaturalistTaxonId), checklist = "listed")
# The taxa kept off the checklist, whose records are shown only once the Checklist status filter chooses them
assigned <- bind_rows(assigned, set_aside_taxa() %>% filter(!scientificName %in% assigned$scientificName))

withId <- merge(filtered, assigned, by = "scientificName")

withId <- withId %>% filter(!is.na(iNaturalistTaxonId) & iNaturalistTaxonId != 0)

timedWrite(withId, file.path("tabular_data", config$catalogue))



