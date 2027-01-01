library(dplyr)
library(stringr)

source("scripts/utils.R")
source("scripts/project.R")
source("scripts/inaturalist_taxonomy.R")

# PROVISIONAL stand-in for imerss-bioinfo's assignBNames.js, which assigns each taxon of the summary to iNaturalist's
# taxonomy, writing the summary's "-assigned.csv" and its tree of taxa "-assigned-taxa.csv", with each taxon's common
# name and image, from iNaturalist's API. Until that is run:
#
#   node node_modules/imerss-bioinfo/src/assignBNames.js tabular_data/Galiano_Tracheophyta_summary_2026-04-04-orig.csv --DwCA --swaps tabular_data/taxon-swaps.csv
#
# this script writes files of the same shape from the hierarchy held in the summary itself. Each
# species takes its iNaturalist taxon id from the summary's ID column, and each higher taxon that of iNaturalist's taxon of its
# name and rank, by scripts/inaturalist_taxonomy.R, or a negative id of its own if there is none. Each taxon with an iNaturalist
# id is given iNaturalist's default photo, and each higher one its common name, as assignBNames.js gives them, kept in a lookup
# named as taxonImages in bioreportr-prep.yaml - see below. Once assignBNames.js has run, its output
# overwrites both files and this script should not be run again.
#
# A species which the working list holds at species - of whose infrataxa the checklist has several, so that a record naming
# only the species can't be given to one of them - is put in the tree above its infrataxa. Its records are then shown, though
# it isn't on the checklist and is never counted beside its infrataxa.

working_list_dir <- "workflow/working_list"
summary_file <- file.path(working_list_dir, "Galiano_Tracheophyta_checklist.csv")

orig_file <- file.path("tabular_data", config$summaryOrig)
assigned_file <- file.path("tabular_data", config$summaryAssigned)
taxa_file <- file.path("tabular_data", config$summaryAssignedTaxa)

orig <- timedFread(orig_file)
summary <- timedFread(summary_file) %>% filter(Phylum == "Tracheophyta") %>% distinct(Taxon, .keep_all = TRUE)

held <- timedFread(file.path(working_list_dir, "Galiano_Tracheophyta_working_list.csv")) %>%
  filter(decision == "held at species") %>%
  transmute(name = scientificName, id = suppressWarnings(as.integer(taxonID)))

blankToNA <- function (x) ifelse(is.na(x) | x == "", NA, x)

hier <- summary %>% transmute(
  scientificName = Taxon,
  iNaturalistTaxonId = ID,
  commonName = Common.Name,
  subphylum = blankToNA(Subphylum),
  class = blankToNA(Class),
  subclass = blankToNA(Subclass),
  superorder = NA,
  order = blankToNA(Order),
  family = blankToNA(Family),
  subfamily = blankToNA(Subfamily),
  tribe = blankToNA(Tribe),
  genus = blankToNA(Genus),
  species = blankToNA(Species),
  subspecies = blankToNA(Subspecies),
  variety = blankToNA(Variety)
)

# The root of the tree, with iNaturalist's own ids
root <- data.frame(
  id = c(48460, 47126, 211194),
  parentId = c(NA, 48460, 47126),
  iNaturalistTaxonName = c("Life", "Plantae", "Tracheophyta"),
  commonName = c("life", "Plants", "Vascular Plants"),
  rank = c("stateofmatter", "kingdom", "phylum"),
  iNaturalistTaxonImage = NA
)

treeRanks <- c("subphylum", "class", "order", "family", "genus")

# The id of each distinct higher taxon on iNaturalist, by its rank and name. It has a negative one if iNaturalist doesn't have it, or if a
# plant of the checklist has that id, being known only to its genus, e.g. Azolla sp.
higher <- bind_rows(lapply(treeRanks, function (rank) {
  data.frame(rank = rank, name = sort(unique(na.omit(hier[[rank]]))))
}))
of_inat <- inaturalist_taxa(higher$name, higher$rank)
higher$inat <- ifelse(of_inat$exact & !duplicated(of_inat$id), suppressWarnings(as.integer(of_inat$id)), NA)
higher$id <- ifelse(is.na(higher$inat) | higher$inat %in% hier$iNaturalistTaxonId, -seq_len(nrow(higher)), higher$inat)
wg("Higher taxa given ids of their own: {paste(higher$name[higher$id < 0], collapse = ', ')}")

# A taxon whose iNaturalist id in the summary repeats that of an earlier one - e.g. Alchemilla arvensis, given the id
# of Alchemilla occidentalis - is given a negative id of its own, after those of the higher taxa, until assignBNames.js
# assigns it by name. So is a taxon which has no iNaturalist id in the summary, e.g. a hybrid unknown to iNaturalist, and an infrataxon given the id of its species, e.g. Circaea alpina ssp. alpina, if the species is held
repeated <- which(duplicated(hier$iNaturalistTaxonId) | hier$iNaturalistTaxonId %in% held$id | is.na(hier$iNaturalistTaxonId))
if (length(repeated) > 0) {
  wg("Warning: iNaturalist ids repeated in the summary or missing from it, given provisional ids: {paste(hier$scientificName[repeated], '(', hier$iNaturalistTaxonId[repeated], ')', collapse = ', ')}")
  hier$iNaturalistTaxonId[repeated] <- -(nrow(higher) + seq_along(repeated))
}
higherId <- function (rank, name) higher$id[match(paste(rank, name), paste(higher$rank, higher$name))]

# The parent of a taxon at a given rank is its nearest named ancestor
parentOf <- function (row, upTo) {
  ranks <- rev(treeRanks[seq_len(upTo - 1)])
  for (rank in ranks) {
    if (!is.na(row[[rank]])) {
      return(higherId(rank, row[[rank]]))
    }
  }
  211194
}

higherRows <- bind_rows(lapply(seq_len(nrow(higher)), function (i) {
  h <- higher[i, ]
  example <- hier[which(hier[[h$rank]] == h$name)[1], ]
  data.frame(id = h$id, parentId = parentOf(example, match(h$rank, treeRanks)), iNaturalistTaxonName = h$name,
             commonName = NA, rank = h$rank, iNaturalistTaxonImage = NA)
}))

leafRank <- function (row) {
  if (!is.na(row$variety)) "variety" else if (!is.na(row$subspecies)) "subspecies" else if (str_detect(row$scientificName, "×")) "hybrid" else "species"
}

leafRows <- bind_rows(lapply(seq_len(nrow(hier)), function (i) {
  row <- hier[i, ]
  data.frame(id = row$iNaturalistTaxonId, parentId = parentOf(row, length(treeRanks) + 1),
             iNaturalistTaxonName = row$scientificName, commonName = row$commonName, rank = leafRank(row),
             iNaturalistTaxonImage = NA)
})) %>% filter(!is.na(id)) %>% distinct(id, .keep_all = TRUE)

heldRows <- held %>% transmute(id = coalesce(id, -(nrow(higher) + length(repeated) + row_number())), parentId = higherId("genus", word(name, 1)),
                               iNaturalistTaxonName = name, commonName = NA, rank = "species", iNaturalistTaxonImage = NA)
species <- match(word(leafRows$iNaturalistTaxonName, 1, 2), held$name)
leafRows$parentId <- ifelse(is.na(species), leafRows$parentId, heldRows$id[species])

taxa <- bind_rows(root, higherRows, heldRows, leafRows)

# The image of each taxon with an iNaturalist id - the medium size of its default photo, as assignBNames.js takes it -
# looked up from iNaturalist's API in batches of 30, within its requested limit of about one request a second, and kept
# in a lookup, so that only taxa not already looked up are fetched on running again. Delete the lookup to refresh it. The common name is that
# of a higher taxon, or a species held at species: those of the checklist have the checklist's
images_file <- file.path("tabular_data", yaml::read_yaml("bioreportr-prep.yaml")$data$taxonImages)
images <- if (file.exists(images_file)) timedFread(images_file) %>% mutate(across(everything(), ~ coalesce(as.character(.x), ""))) else
  data.frame(id = character(), iNaturalistTaxonImage = character(), commonName = character())
if (is.null(images$commonName)) images$commonName <- ""
wanted <- setdiff(as.character(taxa$id[!is.na(taxa$id) & taxa$id > 0]), images$id)
for (batch in split(wanted, ceiling(seq_along(wanted) / 30))) {
  Sys.sleep(1)
  url <- paste0("https://api.inaturalist.org/v1/taxa/", paste(batch, collapse = ","), "?per_page=30")
  results <- tryCatch(jsonlite::fromJSON(url, simplifyVector = FALSE)$results, error = function (e) NULL)
  if (is.null(results)) {
    wg("Warning: images of {length(batch)} taxa could not be fetched from iNaturalist - they are left out until run again")
    next
  }
  found <- data.frame(id = vapply(results, function (r) as.character(r$id), character(1)),
                      iNaturalistTaxonImage = vapply(results, function (r) r$default_photo$medium_url %||% "", character(1)),
                      commonName = vapply(results, function (r) r$preferred_common_name %||% "", character(1)))
  # A taxon which iNaturalist doesn't return is recorded without an image, so that it isn't fetched again
  missing <- setdiff(batch, found$id)
  images <- bind_rows(images, found, data.frame(id = missing, iNaturalistTaxonImage = rep("", length(missing)), commonName = rep("", length(missing))))
}
images <- images %>% distinct(id, .keep_all = TRUE)
timedWrite(images, images_file)
looked_up <- match(as.character(taxa$id), images$id)
taxa$iNaturalistTaxonImage <- images$iNaturalistTaxonImage[looked_up]
named <- coalesce(higher$inat[match(taxa$id, higher$id)], taxa$id)
taxa$commonName <- coalesce(blankToNA(taxa$commonName), blankToNA(images$commonName[match(as.character(named), images$id)]))

assigned <- orig %>%
  left_join(hier, by = "scientificName") %>%
  mutate(iNaturalistTaxonName = scientificName, kingdom = "Plantae", infraorder = NA, superfamily = NA,
         nameStatus = "provisional") %>%
  select(all_of(names(orig)), iNaturalistTaxonId, iNaturalistTaxonName, kingdom, subphylum, class, subclass, superorder,
         order, infraorder, superfamily, family, subfamily, tribe, genus, species, subspecies, variety, nameStatus)

timedWrite(assigned, assigned_file)
timedWrite(taxa, taxa_file)
