library(dplyr)
library(stringr)

source("scripts/utils.R")
source("scripts/project.R")
source("scripts/curatorial_rules.R")

# Give each plant of the summary its Hul'qumi'num name, which the checklist, the panels, the lists and the search show beside its other
# names. This is done for Galiano Island alone: the other projects' places have languages of their own, and never take these names.
# Each name is given with its language and source, as indigenousName, indigenousLanguage, indigenousLanguageCode, the language's ISO 639
# code, and indigenousNameSource, and again as hulquminumName, by which imerss-bioinfo's checklist shows it.
# The names are those of biogaliano.org, from the table of culturally significant species made for the Xetthecum project, in the same
# order of preference: that of Thom (2011), or for a plant without one there, that of Turner (2014). A plant which neither names has
# that of Luschiim (2021), from the same table, which biogaliano.org doesn't show. They are kept in the project's
# hulquminumNames, named in bioreportr-prep.yaml, a file edited by hand. Where characters were damaged as the name was copied from its
# source, it is set right there, and what the table has is kept as verbatimName.
#   - Thom, 2011: Hul'qumi'num Treaty Group. 2011. Ecosystem Guide: A Hul'q'umi'num Language Guide to Plants and Animals of Southern
#     Vancouver Island, the Gulf Islands and the Salish Sea
#   - Turner, 2014: Turner, N.J. 2014. Ancient Pathways, Ancestral Knowledge: Ethnobotany and Ecological Wisdom of Indigenous Peoples
#     of Northwestern North America. McGill-Queen's University Press
#   - Luschiim, 2021: Luschiim Arvid Charlie and Turner, N.J. 2021. Luschiim's Plants: Traditional Indigenous Foods, Materials and
#     Medicines. Harbour Publishing
# A plant is found by its iNaturalist id or its name, then by the name of its species, which a native subspecies or variety shares, and
# then by any earlier name of it.
# Run after scripts/assign_accepted_names.R. It may be run again.
# This script is the project's own, and is not copied by copyFrameworkOut.sh

names_file <- file.path("tabular_data", config$hulquminumNames)
given <- timedReadText(names_file)
summary <- read_summary()

plain <- function (name) str_squish(str_remove_all(rule_text(name), "\\b(ssp|subsp|var|f)\\.\\s|\\scomplex$"))
species <- function (name) word(paste0(plain(name), "  "), 1, 2)
key <- plain(given$scientificName)

shown <- ifelse(rule_text(summary$acceptedName) != "", summary$acceptedName, summary$scientificName)
shown <- ifelse(rule_text(shown) != "", shown, summary$iNaturalistTaxonName)
earlier <- vapply(str_split(rule_text(summary$previousNames), fixed(" | ")), function (names) {
  found <- na.omit(match(plain(names[names != ""]), key))
  if (length(found)) found[1] else NA_integer_
}, integer(1))
at <- coalesce(match(as.character(summary$id), given$id), match(plain(shown), key), match(plain(summary$iNaturalistTaxonName), key),
  ifelse(summary$introduction_status %in% "native", match(species(shown), key), NA), earlier)

named <- !is.na(at)
summary$hulquminumAuthority <- NULL
summary$hulquminumName <- coalesce(given$hulquminumName[at], "")
summary$indigenousName <- summary$hulquminumName
summary$indigenousLanguage <- ifelse(named, "Hul'qumi'num", "")
summary$indigenousLanguageCode <- ifelse(named, "hur", "")
summary$indigenousNameSource <- coalesce(given$hulquminumAuthority[at], "")
write_summary(summary)

listed <- summary$inSummary %in% c(1, "1")
message("Hul'qumi'num names given to ", sum(named & listed), " plants of the checklist, and ", sum(named & !listed), " other taxa")
