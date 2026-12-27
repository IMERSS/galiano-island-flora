# Transcribe the vascular plants of Rene Zich's 2016 species survey of Mount Sutil from its scanned pages. Its birds,
# insects and mushrooms are not transcribed here.
#
# Input:  Zich_2016_Mt_Sutil_species_survey.pdf, 4 pages, held with the project's occurrence records. It is not archived in
#         ../records/raw since it gives its author's telephone number and address.
# Output: ../records/digitized/Zich_2016_Mount_Sutil_vascular_plants.csv
#         Zich.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# The survey gives a Latin name only where a species first appears: nameSource marks those carried down from there.
# Run from this script's directory.

source("source_file_functions.R")

zich <- tribble(
  ~page, ~eventDate, ~vernacularName, ~scientificName, ~nameSource, ~habitat, ~remarks,
  1, "2016-04-19", "Small-flowered Lupine", "Lupinus polycarpus", "as given", "Garry Oak natural meadows", "",
  1, "2016-04-19", "Field Chickweed", "Cerastium arvense", "as given", "Garry Oak natural meadows", "",
  2, "2016-05-17", "Death Camas", "Zygadenus venenosus", "as given", "Garry Oak natural meadows", "",
  2, "2016-05-17", "Hooker's Onion", "Allium acuminatum", "as given", "Garry Oak natural meadows", "",
  2, "2016-05-17", "Field Chickweed", "Cerastium arvense", "from 2016-04-19", "Garry Oak natural meadows", "",
  2, "2016-05-17", "Oregon Stonecrop", "Sedum oreganum", "as given", "rocky outcrops", "",
  2, "2016-05-17", "Spotted Coralroot", "Corallorhiza maculata", "as given", "woods", "",
  3, "2016-06-02", "Harvest Lily", "Brodiaea coronaria", "as given", "", "",
  3, "2016-06-02", "Foxgloves", "Digitalis purpurea", "as given", "", "",
  3, "2016-06-02", "Oxeye Daisy", "Leucanthemum vulgare", "as given", "", "",
  3, "2016-06-02", "Spotted Coralroot", "Corallorhiza maculata", "from 2016-05-17", "", "",
  4, "2016-06-15", "Broom", "Cytisus scoparius", "as given", "manmade openings", "by this time in full bloom",
  4, "2016-06-15", "Fairyslipper", "Calypso bulbosa", "as given", "woods", "",
  4, "2016-06-15", "Yellow Monkey Flower", "Mimulus guttatus", "as given", "", "")
write_source(mutate(zich, recordedBy = "Rene Zich"), file.path(dig.dir, "Zich_2016_Mount_Sutil_vascular_plants.csv"))

Zich.dwc <- zich %>% transmute(
  scientificName, verbatimScientificName = ifelse(nameSource == "as given", scientificName, ""), vernacularName,
  kingdom = "Plantae", phylum = "Tracheophyta", datasetName = "Zich 2016 Mount Sutil species survey", recordedBy = "Rene Zich", eventDate,
  basisOfRecord = "HumanObservation", locality = "Mount Sutil", island = "Galiano Island", stateProvince = "British Columbia",
  country = "Canada", countryCode = "CA", decimalLatitude = "", decimalLongitude = "",
  georeferenceVerificationStatus = "requires georeference", georeferenceRemarks = "no position given; the locality is from the survey's title",
  habitat, occurrenceRemarks = remarks)
