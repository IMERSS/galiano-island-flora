# Join the species lists submitted by the participants in the Galiano BioBlitz of 26 and 27 May 2017 into one list, and filter
# it to the vascular plants.
#
# Input:  ../records/raw/BioBlitz_2017_*, the nine lists as submitted: tables in Numbers, which are read here, and two pages
#         of text and one PDF, transcribed here
# Output: ../records/digitized/BioBlitz_2017_all_species.csv      every entry of every list, of all groups, as it was written
#         ../records/digitized/BioBlitz_2017_vascular_plants.csv  those of vascular plants, with their names read
#         BioBlitz.dwc, its Darwin Core form, written by write_one_DwC_file_per_source.R
#
# - Each entry of a list is a row, so that a plant which four people listed is there four times.
# - nameAsListed is exactly as the list has it. In scientificName, 'cf.' stands for the '~' and '?' with which Alex Wright
#   marked an identification as uncertain. Where he was undecided between two species, or was unsure of one which nobody
#   else had reported by then, it is the genus, and what he thought it might be is in identificationQualifier.
# - Misspelled names are corrected with those of the other sources, by ../records/digitized/source_name_corrections.csv.
# - Harvey Janszen's, Alex Wright's and the Miskellys' lists have no date. They are given that of the event, 27 May 2017, as the
#   summary's citations of the BioBlitz had it, and eventRemarks says so. By the BioBlitz's own compiled list, some of Alex
#   Wright's plants were seen on other days from 26 to 29 May.
# - No list of plants gives positions. Its place is in locality, in the words of the list.
# - Olivia Lee's mosses were collected on visits before the event, on 22 April and 13 May 2017.
# Run from this script's directory.

source("source_file_functions.R")

# The table on each sheet of a Numbers '09 file: a matrix of text for each. Cells are written in turn along rows of 256, and
# ct is how far each is from the one before it
read_numbers <- function(file) {
  folder <- tempfile("numbers"); dir.create(folder)
  on.exit(unlink(folder, recursive = TRUE))
  unzip(file, files = "index.xml", exdir = folder)
  x <- xml2::read_xml(file.path(folder, "index.xml"), options = "HUGE")
  tables <- xml2::xml_find_all(x, "//sf:tabular-model[@sf:name='Table 1']")
  lapply(tables, function(t) {
    grid <- xml2::xml_find_first(t, "./sf:grid")
    cells <- xml2::xml_children(xml2::xml_find_first(grid, "./sf:datasource"))
    step <- as.integer(xml2::xml_attr(cells, "ct")); step[is.na(step)] <- 1L
    at <- cumsum(step)
    content <- xml2::xml_find_first(cells, "./sf:ct")
    text <- coalesce(xml2::xml_attr(content, "s"), xml2::xml_text(content), xml2::xml_attr(cells, "v"), xml2::xml_attr(cells, "cell-date"), "")
    out <- matrix("", as.integer(xml2::xml_attr(grid, "numrows")), as.integer(xml2::xml_attr(grid, "numcols")))
    filled <- blank(text) != ""
    out[cbind(at[filled] %/% 256 + 1, at[filled] %% 256 + 1)] <- blank(text[filled])
    out
  })
}
submitted <- function(name) file.path(raw.dir, paste0("BioBlitz_2017_", name))
# A column of a table, below its heading if it has one
entries <- function(names, list, recordedBy, eventDate, group, locality = "", remarks = "") {
  data.frame(list, recordedBy, eventDate, locality, nameAsListed = names, group, remarks) %>% filter(nameAsListed != "")
}

# ---- Lists of plants ----

not.vascular <- c(Bryophytes = "Atrichum|Calliergonella|Dichelyma|Dicranum|Hylocomium|Isothecium|Kindbergia|Leucolepis|Niphotrichum|Orthotrichum|Pellia|Plagiomnium|Plagiothecium|Polytrichum|Porella|Rhizomnium|Rhytidiadelphus|Riccia|Ricciocarpus|Triquetrella",
  Lichens = "Evernia|Peltigera")
plant_group <- function(names) {
  case_when(str_detect(names, paste0("^(", not.vascular["Bryophytes"], ")\\b")) ~ "Bryophytes",
            str_detect(names, paste0("^(", not.vascular["Lichens"], ")\\b")) ~ "Lichens", TRUE ~ "Vascular Plants")
}

# Alex Wright's second column has places, but for these
wright <- read_numbers(submitted("Wright.numbers"))[[1]]
comments <- c("Two possible, one at Bowie's and one around CDO", "Includes tiny glandular things at Bellhouse", "T. officinalis-like",
  "Includes highly-dissected one tentatively referred to O. depauperata")
places <- recode(wright[, 2], "Bluffs (C a caurina possible on Sutil)" = "Bluffs", "Small thing on Sutil" = "Sutil", "Bluffs &c" = "Bluffs")
remarks <- ifelse(wright[, 2] %in% comments | places != wright[, 2], wright[, 2], "")
wright <- entries(wright[, 1], "Wright", "Alex Wright", "2017-05-27", plant_group(wright[, 1]), ifelse(wright[, 2] %in% comments, "", places), remarks)

miskelly <- read_numbers(submitted("Miskelly.numbers"))
bog <- miskelly[[2]]
miskelly <- bind_rows(
  entries(miskelly[[1]][, 1], "Miskelly", "Kristen Miskelly; James Miskelly", "2017-05-27", "", "Mt. Sutil", miskelly[[1]][, 2]),
  entries(bog[-1, 1], "Miskelly", "Kristen Miskelly; James Miskelly", "2017-05-27", "", "Bog and forest edge along bog: forest and roadsides around wetland"),
  entries(bog[-1, 6], "Miskelly", "Kristen Miskelly; James Miskelly", "2017-05-27", "", "Bog and forest edge along bog: wetland")) %>%
  filter(!str_detect(nameAsListed, "^plus one non-vascular")) %>% mutate(group = plant_group(nameAsListed))

harvey <- read_numbers(submitted("Harvey_Janszen.numbers"))[[1]][, 1]
harvey <- entries(harvey, "Harvey Janszen", "Harvey Janszen", "2017-05-27", plant_group(harvey))

# Each of the tables is headed by its place. A note on Carex viridula has 'Synonym Carex oederi'
innes <- bind_rows(lapply(read_numbers(submitted("Innes.numbers")), function(t)
  entries(t[-1, 1], "Innes", "Tyler Innes", "2017-05-27", plant_group(t[-1, 1]), t[1, 1]))) %>%
  filter(nameAsListed != "Bryophytes") %>% mutate(remarks = ifelse(nameAsListed == "Carex viridula", "Synonym Carex oederi", remarks))

# ---- Lists of other groups ----

lee <- read_numbers(submitted("Lee_bryophytes.numbers"))[[1]]
lee <- lee[-1, ]; lee <- lee[lee[, 3] != "", ]
lee <- entries(blank(paste(lee[, 3], lee[, 13], lee[, 5])), "Lee", blank(ifelse(lee[, 30] == "", lee[, 29], paste0(lee[, 29], "; ", str_replace_all(lee[, 30], ",| &", ";")))),
  as.character(as.Date(lee[, 28], "%Y %b %d")), "Bryophytes", lee[, 16], blank(paste0(lee[, 26], "; UBC ", lee[, 2])))

# Its dates are in seconds from the start of 2001
gibson <- read_numbers(submitted("Gibson_insects.numbers"))[[1]]
gibson <- entries(gibson[, 1], "Gibson", gibson[, 6], as.character(as.Date("2001-01-01") + as.numeric(gibson[, 7]) / 86400), "Insects", "",
  paste0(gibson[, 4], ": ", gibson[, 5], "; ", gibson[, 8]))

pam <- tribble(~nameAsListed, ~locality, ~group,
  "Amanita pantherina", "In the woods near the Mt. Sutil house", "Fungi",
  "Entolomataceae sp – probably a Nolanea.", "The Bog Ecological Reserve", "Fungi",
  "Scutellinia scutellata Group", "The Bog Ecological Reserve", "Fungi",
  "Arcyria incarnata", "The Bog Ecological Reserve", "Slime Molds",
  "Metatrichia floriformis", "The Bog Ecological Reserve", "Slime Molds",
  "Ceratiomyxa fruiticulosa", "The Bog Ecological Reserve", "Slime Molds",
  "Trametes", "The Bog Ecological Reserve", "Fungi",
  "Dasyscyphella sp.", "The Bog Ecological Reserve", "Fungi",
  "Mollisia sp (all grey, not M. cinerea)", "The Bog Ecological Reserve", "Fungi",
  "Badhamia foliicola (on and in Trametes pores)", "The Bog Ecological Reserve", "Slime Molds",
  "Panus conchatus", "Bowie's Alder Bottom", "Fungi",
  "Trametes versicolor", "Bowie's Alder Bottom", "Fungi",
  "Rhodocollybia butyracea", "Bowie's Alder Bottom", "Fungi",
  "Arcyria incarnata", "Bowie's Alder Bottom", "Slime Molds",
  "Physarum viride", "Bowie's Alder Bottom", "Slime Molds",
  "Ceratiomyxa fruticulosa", "Bowie's Alder Bottom", "Slime Molds",
  "Myxomycete – to be determined", "Bowie's Alder Bottom", "Slime Molds",
  "Stemonitis fusca", "Bowie's beach cabin area", "Slime Molds",
  "Fomitopsis pinicola", "", "Fungi") %>%
  mutate(list = "Pam Janszen", recordedBy = "Pam Janszen", eventDate = ifelse(nameAsListed == "Amanita pantherina", "2017-05-26", "2017-05-27"),
         remarks = recode(nameAsListed, "Metatrichia floriformis" = "I haven't verified this yet", "Fomitopsis pinicola" = "seen more than once that weekend, where and when not noted", .default = ""))

zich.2017 <- tribble(~nameAsListed, ~group,
  "Amanita pantherina", "Fungi", "Coprinopsis micaceus", "Fungi", "Inocybe sp.", "Fungi", "Nolanea verna", "Fungi", "Pleurotus ostreatus", "Fungi",
  "Scutellinia scutellata", "Fungi", "Trametes versicolor", "Fungi", "Tyromyces chioneus", "Fungi",
  "Ardea Herodias", "Birds", "Dendroica coronata", "Birds", "Pheucticus melanocephalus", "Birds", "Picoides villosus", "Birds",
  "Corallorhiza maculata", "Vascular Plants", "Verbascum Thapsus", "Vascular Plants",
  "Camponotus sp.", "Insects", "Enallagma carunculatum", "Insects", "Eumetopias jubatus", "Mammals") %>%
  mutate(list = "Zich", recordedBy = "Rene Zich", eventDate = "2017-05-27", locality = "", remarks = ifelse(nameAsListed %in% c("Inocybe sp.", "Nolanea verna"), "", "photographed"))

hoebel <- entries(c("Branta canadensis", "Anas platyrhynchos", "Lophodytes cucullatus", "Phalacrocorax pelagicus", "Phalacrocorax auritus", "Cathartes aura",
  "Haliaeetus leucocephalus", "Rallus limicola", "Larus glaucescens", "Patagioenas fasciata", "Selasphorus rufus", "Megaceryle alcyon", "Sphyrapicus ruber",
  "Colaptes auratus", "Dryocopus pileatus", "Contopus cooperi", "Empidonax traillii", "Empidonax difficilis", "Vireo gilvus", "Cyanocitta stelleri",
  "Corvus caurinus", "Corvus corax", "Tachycineta bicolor", "Tachycineta thalassina", "Hirundo rustica", "Poecile rufescens", "Psaltriparus minimus",
  "Sitta canadensis", "Certhia americana", "Troglodytes aedon", "Regulus satrapa", "Catharus ustulatus", "Turdus migratorius", "Bombycilla cedrorum",
  "Oreothlypis celata", "Geothlypis tolmiei", "Geothlypis trichas", "Setophaga coronata auduboni", "Setophaga townsendi", "Setophaga nigrescens/townsendi",
  "Junco hyemalis", "Zonotrichia leucophrys", "Melospiza melodia", "Pipilo maculatus", "Piranga ludoviciana", "Pheucticus melanocephalus",
  "Agelaius phoeniceus", "Haemorhous mexicanus", "Loxia curvirostra", "Spinus pinus"),
  "Hoebel", "Michael Hoebel", "2017-05-27", "Birds", "Pebble Beach Reserve", "eBird checklist S37273882")

bioblitz <- bind_rows(wright, harvey, miskelly, innes, zich.2017, lee, pam, gibson, hoebel)
write_source(bioblitz, file.path(dig.dir, "BioBlitz_2017_all_species.csv"))
print(table(bioblitz$list, bioblitz$group))

# ---- The vascular plants ----

# Entries which are more than a name, or are undecided. The rest of those marked with '~' or '?' are read as 'cf.'
readings <- tribble(~nameAsListed, ~scientificName, ~identificationQualifier,
  "Achillea millefolium (native)", "Achillea millefolium", "",
  "Achlys triphylla/californica", "Achlys triphylla", "triphylla/californica",
  "Carex ?oederi ?macloviana", "Carex", "?oederi ?macloviana",
  "Cerastium sp. (weedy)", "Cerastium", "sp.",
  "Epilobium sp1 (foliosum)", "Epilobium foliosum", "",
  "Epilobium sp2 (minutum)", "Epilobium minutum", "",
  "Eriophyllum lanatum (undivided)", "Eriophyllum lanatum", "",
  "Hieracium sp. (house)", "Hieracium", "sp.",
  "Iris ?ensata", "Iris", "?ensata",
  "Juncus effusus (2 subspecies?)", "Juncus effusus", "",
  "Mentha ?suaveolens/canadensis", "Mentha", "?suaveolens/canadensis",
  "Silene ?dioica", "Silene", "?dioica",
  "Sarcocornia whatever", "Sarcocornia", "sp.",
  "Taraxacum sp2", "Taraxacum", "sp.",
  "Vulpia bromoides/myuros (Sutil)", "Vulpia", "bromoides/myuros",
  "Rumex obtusifolius?", "Rumex cf. obtusifolius", "",
  "Sparganium sp. (emersum?)", "Sparganium cf. emersum", "",
  "Stellaria borealis?", "Stellaria cf. borealis", "",
  "Torilis japonica (arvense?)", "Torilis japonica", "japonica (arvense?)",
  "Verbascum Thapsus", "Verbascum thapsus", "")

plants <- bioblitz %>% filter(group == "Vascular Plants") %>% left_join(readings, by = "nameAsListed") %>%
  mutate(identificationQualifier = blank(identificationQualifier), scientificName = coalesce(scientificName, nameAsListed),
         # an infrataxon alone is in doubt, or else the species
         identificationQualifier = ifelse(str_detect(scientificName, "^\\S+ \\S+ [~?]"), str_replace(scientificName, "^\\S+ \\S+ [~?](\\S+)$", "cf. \\1"), identificationQualifier),
         scientificName = str_remove(scientificName, "(?<=^\\S{1,40} \\S{1,40}) [~?]\\S+$"),
         scientificName = str_replace(scientificName, "^(\\S+) [~?](\\S+)", "\\1 cf. \\2")) %>%
  select(list, recordedBy, eventDate, locality, nameAsListed, scientificName, identificationQualifier, remarks)
write_source(plants, file.path(dig.dir, "BioBlitz_2017_vascular_plants.csv"))

BioBlitz.dwc <- plants %>% transmute(
  scientificName, verbatimScientificName = nameAsListed, identificationQualifier, kingdom = "Plantae", phylum = "Tracheophyta",
  datasetName = "Galiano BioBlitz 2017", recordedBy, eventDate, basisOfRecord = "HumanObservation", locality,
  island = "Galiano Island", stateProvince = "British Columbia", country = "Canada", countryCode = "CA", decimalLatitude = "", decimalLongitude = "",
  georeferenceVerificationStatus = "requires georeference",
  georeferenceRemarks = ifelse(locality == "", "neither position nor place given", "no position given; the locality is in the words of the list"),
  eventRemarks = ifelse(list %in% c("Wright", "Harvey Janszen", "Miskelly"), "the list is undated: this is the date of the BioBlitz", ""),
  occurrenceRemarks = remarks)
