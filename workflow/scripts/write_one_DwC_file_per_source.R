# Write one Darwin Core file for each source of the island's plant records, into the one folder from which all are pooled.
#
# Output: ../records/digitized/DarwinCore/<source>_DwC.csv   one file for each source
#         ../records/digitized/DarwinCore_sources.csv        what each was made from, which older files it replaces, and
#                                                                  the rows read, left out and written
# Input:  the older versions in ../records/digitized/archive/DarwinCore, and the sources digitized by digitize_*.R
#
# Rules:
# - One source, one file. Where a source came in several exports, or as plots and vegetation, these are joined first.
# - A record belongs to the source which holds it. Those which another source merely republishes are left out of it: UBC and
#   RBCM specimens in the exports of CPNWH and the BC CDC.
# - Every source counts in its own right. A species list compiled from its author's observations, collections and the records of
#   others, e.g. Janszen's of 2003, is a source like the rest and each of its entries a record, even if one may repeat what
#   another source holds, since what each was based on cannot be known. Such an entry has no date or position of its own.
# - Every group which a source reports is kept. The vascular plants are those whose phylum is Tracheophyta.
# - Only Darwin Core terms, with valid values. Each file has only the terms which its source fills, in one order throughout.
# - scientificName is the current name of a vascular plant, by the taxon key and the curated summary, without its authority,
#   which is in scientificNameAuthorship. The name exactly as the source has it is in verbatimIdentification, and 'sp.' and
#   'cf.' are in identificationQualifier.
# - A name misspelled in the transcription of a source is corrected by ../records/digitized/source_name_corrections.csv, before the
#   key. Differences of format alone, e.g. x for ×, _ for a space, var for var., are evened out in the sources and the key alike.
# - taxonID is the iNaturalist ID of the name: that which the summary has for it, or for a name not in the summary, that which
#   taxonomy.assignr finds for the very same name. The package comes after the key, offline, and changes no name: see
#   inaturalist_taxonomy.R. What it makes of the names which the key and summary do not have is given for them in
#   ../keys/names_to_review.csv, and the names of the summary which it questions are in ../keys/summary_names_to_check.csv.
# - The curator's decisions on what one source meant by a name, in ../keys/source_name_decisions.csv, come before the key, and
#   are given in identificationRemarks. A record whose name either marks DELETE is kept under the name reported, with the
#   reason in identificationRemarks.
# - An infrataxon known to neither is given the current name of its species. This, and every name which nothing resolves and
#   so stays as reported, is listed in ../keys/names_to_review.csv.
# - A species of which the summary has more than one infrataxon is held at the species where its source gives no infrataxon,
#   rather than given one of them by the key.
# - Dates are only as precise as the source's. A survey dated by its year stays so, rather than being given 1 January.
# - Records keep the numbers they have in the consolidated file, e.g. SIMON2021:12. Rows of a source the same in every
#   field are written once, with the numbers of the others in otherCatalogNumbers.
# - iNaturalist is read from the current download alone. Once Antranig Basman's merged and de-duplicated iNaturalist and GBIF
#   records replace it, the specimens GBIF republishes must be left out in the same way, matched by catalogue number.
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
source("inaturalist_taxonomy.R")

taxon.key <- read_text_csv("../keys/vascular_plant_taxon_key_2024.csv")
taxon.key[] <- lapply(taxon.key, blank)

# A name in one format, however its source or the key writes it
tidy_name <- function(x) {
  str_squish(str_replace_all(x, c("_" = " ", "\\s[xX×]\\s" = " × ", "\\bspp\\. (?=[a-z])" = "ssp. ", "\\bvar (?=[a-z])" = "var. ")))
}
key.names <- tidy_name(taxon.key$Taxon)
key.row <- function(x) coalesce(match(x, taxon.key$Taxon), match(tidy_name(x), key.names))

# Names misspelled in the transcription of a source
spellings <- read_text_csv("../records/digitized/source_name_corrections.csv")
corrected_names <- function(from, name) {
  for (i in which(spellings$source == from)) {
    misspelled <- paste0("^", spellings$misspelled[i], "(?![a-zë-])")
    hit <- str_detect(tidy_name(name), misspelled)
    name[hit] <- str_replace(tidy_name(name[hit]), misspelled, spellings$corrected[i])
  }
  name
}
summary. <- read_text_csv("../summaries/Tracheophyta_summary.csv")
summary.[] <- lapply(summary., blank)
plain <- function(x) str_replace(str_replace_all(x, " (ssp|subsp|var|f)\\. ", " "), "^(\\S+) × (\\S+)$", "\\1 \\2")
infrataxa <- word(summary.$Taxon[str_detect(summary.$Taxon, " (ssp|var)\\. ")], 1, 2)
several.infrataxa <- unique(infrataxa[duplicated(infrataxa)])
to.review <- list()

# Names which the key excludes, and to which it may swap others: their records are given the name, and the reason that it is excluded
excluded <- taxon.key$Taxon[taxon.key$Matched.Taxon == "" & str_detect(taxon.key$Critical.Note, "^DELETE")]

source.decisions <- read_text_csv("../keys/source_name_decisions.csv")
source.decisions[] <- lapply(source.decisions, blank)

# The current name of each vascular plant: name is as parsed, verbatim as reported
current_names <- function(from, name, verbatim) {
  # Janszen's abbreviated names are in the key, but one which he lists under two genera is not to be resolved by it
  abbreviated <- str_detect(verbatim, "^[A-Z]\\. ")
  ambiguous <- abbreviated & paste(verbatim) %in% verbatim[duplicated(paste(verbatim, name)) == FALSE & duplicated(verbatim)]
  in_summary <- function(x) as.character(ifelse(x %in% summary.$Taxon, x, NA))
  by_key <- function(x) {
    to <- taxon.key$Matched.Taxon[key.row(x)]
    as.character(ifelse(to %in% c(summary.$Taxon, excluded), to, NA))
  }
  resolve <- function(x) coalesce(in_summary(x), summary.$Taxon[match(plain(x), plain(summary.$Taxon))], by_key(x))
  undivided <- function(x, found) str_count(x, " ") == 1 & x %in% several.infrataxa & (is.na(found) | word(found, 1, 2) == x)

  current <- coalesce(resolve(name), as.character(ifelse(ambiguous, NA, coalesce(by_key(verbatim), in_summary(verbatim)))))
  held <- undivided(name, current)

  # An infrataxon known to neither: its species
  species <- ifelse(str_detect(name, "^[A-Z][a-zë-]+ [a-zë-]+ (?!×)"), word(name, 1, 2), NA)
  bySpecies <- is.na(current) & !is.na(species)
  asSpecies <- resolve(species)
  bySpecies <- bySpecies & (!is.na(asSpecies) | species %in% several.infrataxa)
  # never another infrataxon of the same species
  current[bySpecies] <- ifelse(is.na(asSpecies) | word(asSpecies, 1, 2) == species, species, asSpecies)[bySpecies]
  current[held] <- NA

  decision <- source.decisions[source.decisions$source == from, ]
  decided <- match(name, decision$Taxon)
  current[!is.na(decided)] <- na_if(decision$Matched.Taxon[decided[!is.na(decided)]], "")
  held <- held & is.na(decided)

  key.note <- function(x) taxon.key$Critical.Note[key.row(x)]
  note <- coalesce(as.character(ifelse(current %in% excluded, key.note(current), NA)), key.note(verbatim), key.note(name), key.note(paste(name, "sp.")), "")
  note <- ifelse((is.na(current) | current %in% excluded) & str_detect(note, "^DELETE"), paste("taxon key:", str_remove(note, "^DELETE:\\s*")), "")
  source.note <- decision$Critical.Note[decided]
  note <- ifelse(is.na(decided) | blank(source.note) == "", note, paste("curator's decision for this source:", str_remove(source.note, "^DELETE:\\s*")))

  open <- is.na(current) & !held & note == "" & str_detect(name, " ")
  review <- open | (bySpecies & is.na(decided))
  if (any(review)) to.review[[from]] <<- data.frame(source = from, name, verbatim, writtenAs = coalesce(current, name),
    outcome = ifelse(open, "not known to the key or summary: left as reported", "infrataxon not known: given its species"))[review, ]

  # 'sp.' and 'cf.' of the summary's own names go with the qualifiers
  found <- coalesce(current, name)
  row <- match(found, summary.$Taxon)
  now <- str_squish(str_remove(found, " sp\\.$| cf\\.?(?= )"))
  qualifier <- ifelse(str_detect(found, " cf\\.? "), paste("cf.", word(found, -1)), ifelse(str_detect(found, " sp\\.$"), "sp.", ""))
  data.frame(name = now, changed = now != name, qualifier, note, row)
}

terms <- c('institutionCode','collectionCode','datasetName','basisOfRecord','informationWithheld','bibliographicCitation',
  'occurrenceID','catalogNumber','otherCatalogNumbers','recordNumber','recordedBy','individualCount','sex','establishmentMeans','degreeOfEstablishment',
  'occurrenceStatus','associatedReferences','occurrenceRemarks','fieldNumber','eventDate','year','month','day','verbatimEventDate',
  'habitat','samplingProtocol','eventRemarks','island','country','countryCode','stateProvince','locality','verbatimElevation',
  'locationRemarks','verbatimLatitude','verbatimLongitude','decimalLatitude','decimalLongitude','geodeticDatum','coordinateUncertaintyInMeters','georeferencedBy',
  'georeferencedDate','georeferenceProtocol','georeferenceSources','georeferenceVerificationStatus','georeferenceRemarks',
  'verbatimIdentification','identificationQualifier','identifiedBy','identificationVerificationStatus','identificationRemarks',
  'previousIdentifications','taxonID','scientificName','scientificNameAuthorship','kingdom','phylum','class','order','family','genus',
  'specificEpithet','infraspecificEpithet','taxonRank','vernacularName')

index <- list()

read_dwc <- function(file) {
  x <- read_text_csv(file.path(archive.dir, file))
  names(x)[names(x) == ""] <- "row"
  x[] <- lapply(x, function(v) ifelse(blank(v) == "NA", "", blank(v)))
  x
}

labelled <- function(label, value) ifelse(blank(value) == "", "", paste0(label, ": ", blank(value)))
joined <- function(..., sep = "; ") {
  parts <- cbind(...)
  apply(parts, 1, function(p) paste(p[!is.na(p) & p != ""], collapse = sep))
}

# Lists of people are separated by ' | ' in Darwin Core
people <- function(x) {
  x <- str_replace_all(blank(x), "\\s*;\\s*(;\\s*)*", " | ")
  str_replace_all(x, "^\\s*\\|\\s*|\\s*\\|\\s*$", "")
}
given_names <- function(x) str_replace_all(blank(x), ",\\s*(?=[A-Z])", "; ")

# Divide a name as reported into the plain name, what qualifies it, its epithets and its rank
parse_names <- function(reported) {
  name <- tidy_name(str_replace(reported, "\\. (?=lyngbyei)", " "))
  words <- str_match(name, "^((?:× )?\\S+)\\s+(.*)$")  # the genus, which may be a hybrid one
  name <- ifelse(is.na(words[, 3]) | str_detect(name, " / "), name, paste(words[, 2], str_to_lower(words[, 3])))
  qualifier <- rep("", length(name))
  take <- function(pattern, label = NULL) {
    hit <- str_detect(name, pattern)
    found <- if (is.null(label)) str_squish(str_extract(name[hit], pattern)) else label
    qualifier[hit] <<- found
    name[hit] <<- str_squish(str_remove(name[hit], pattern))
  }
  cf <- str_detect(name, "\\scf\\.?\\s")
  qualifier[cf] <- paste("cf.", str_match(name[cf], "\\scf\\.?\\s+(.*)$")[, 2])
  name[cf] <- str_replace(name[cf], "\\scf\\.?\\s+", " ")
  complex <- str_detect(name, " complex$")
  name[complex] <- str_remove(name[complex], " complex$")
  take("\\s\\(\\?\\)$", "?"); take("\\s\\([^)]*\\)$"); take("\\ssens\\. lat\\.$", "s.l."); take("\\svars\\.$"); take("\\sagg\\.$"); take("\\sgp$"); take("\\sspp?\\.?$")
  unknown <- str_detect(name, "^Unknown")
  name[unknown] <- "Plantae"
  # A variety of the same name as its subspecies adds nothing to it, e.g. Festuca rubra ssp. pruinosa var. pruinosa
  name <- str_replace(name, "\\b(ssp|subsp)\\. (\\S+) var\\. \\2$", "\\1. \\2")
  part <- str_match(name, "^(×?\\s?[A-Z][a-zë-]+)(?:\\s+(×\\s)?([a-zë-]+))?(?:\\s+(?:(ssp|subsp|var|f)\\.\\s+)?([a-zë-]+))?(?:\\s+(ssp|subsp|var|f)\\.\\s+([a-zë-]+))?$")
  formula <- str_detect(name, "^\\S+ [^×]+ × ")
  part[is.na(part)] <- ""
  marker <- ifelse(part[, 7] != "", part[, 7], part[, 5])
  data.frame(name, qualifier, unknown, genus = ifelse(formula, word(name, 1), part[, 2]), specific = ifelse(formula, "", part[, 4]),
    infraspecific = ifelse(formula, "", ifelse(part[, 8] != "", part[, 8], part[, 6])),
    rank = case_when(unknown ~ "kingdom", formula | part[, 3] != "" ~ "hybrid", marker %in% c("ssp", "subsp") ~ "subspecies", marker == "var" ~ "variety",
                     marker == "f" ~ "form", part[, 6] != "" ~ "infraspecific name", part[, 4] != "" ~ "species", part[, 2] != "" ~ "genus", TRUE ~ ""))
}

# x holds the source's records, those of vascular plants first so that they keep their numbers; prefix numbers those without
# numbers of their own; read is the count before any were left out
write_one <- function(source, x, from, read = nrow(x), prefix = NULL, leftOut = "", replaces = "") {
  force(read)
  x[] <- lapply(x, blank)
  if (!is.null(prefix)) x$catalogNumber <- paste0(prefix, seq_len(nrow(x)))
  for (f in setdiff(c(terms, "verbatimScientificName"), names(x))) x[[f]] <- ""
  fill <- function(field, value) x[[field]] <<- ifelse(x[[field]] == "", value, x[[field]])
  if (all(x$phylum == "")) x$phylum <- "Tracheophyta"
  x$kingdom[x$phylum == "Tracheophyta"] <- "Plantae"
  if (source != "CMN") fill("island", "Galiano Island")  # some of CMN's localities are at sea
  fill("stateProvince", "British Columbia"); fill("country", "Canada"); fill("countryCode", "CA"); fill("occurrenceStatus", "present")

  # Names. Taxa above the genus are left as given, their rank known from the source
  x$verbatimIdentification <- ifelse(x$verbatimIdentification != "", x$verbatimIdentification, ifelse(x$verbatimScientificName != "", x$verbatimScientificName, x$scientificName))
  names. <- parse_names(corrected_names(source, x$scientificName))
  x$scientificName <- names.$name
  x$identificationQualifier <- ifelse(x$identificationQualifier == "", names.$qualifier, x$identificationQualifier)
  below <- x$taxonRank %in% c("", "genus", "species", "subspecies", "variety", "form", "hybrid")
  x$genus <- ifelse(below & !names.$unknown, names.$genus, x$genus)
  x$specificEpithet <- ifelse(below, names.$specific, ""); x$infraspecificEpithet <- ifelse(below, names.$infraspecific, "")
  suprageneric <- below & x$taxonRank == "" & names.$rank == "genus" & str_detect(x$scientificName, "(aceae|idae|phyta|phyceae|ales)$|^(Annelida|Amphipoda|Collembola)$")
  x$taxonRank <- ifelse(x$taxonRank != "" | suprageneric, x$taxonRank, names.$rank)
  x$genus[suprageneric | names.$unknown] <- ""
  x$phylum[names.$unknown] <- ""

  vascular <- which(x$phylum == "Tracheophyta")
  now <- current_names(source, x$scientificName[vascular], x$verbatimIdentification[vascular])
  # The curator's reinterpretation of a name, by the key, is noted on the record
  rostrata <- vascular[now$name == "Carex utriculata" & x$scientificName[vascular] == "Carex rostrata"]
  x$previousIdentifications[rostrata] <- joined(x$previousIdentifications[rostrata], rep("Carex rostrata", length(rostrata)), sep = " | ")
  x$identificationRemarks[rostrata] <- joined(x$identificationRemarks[rostrata], rep("reported as Carex rostrata; reinterpreted as Carex utriculata by taxon key rule (coastal BC reports of C. rostrata refer to C. utriculata)", length(rostrata)))
  x$scientificName[vascular] <- now$name
  x$identificationRemarks[vascular] <- joined(x$identificationRemarks[vascular], now$note)
  renamed <- vascular[now$changed]
  reparsed <- parse_names(x$scientificName[renamed])
  x$genus[renamed] <- reparsed$genus; x$specificEpithet[renamed] <- reparsed$specific; x$infraspecificEpithet[renamed] <- reparsed$infraspecific
  x$taxonRank[renamed] <- ifelse(str_detect(x$scientificName[renamed], " (complex|agg\\.)$"), "complex", reparsed$rank)
  x$identificationQualifier[vascular] <- ifelse(x$identificationQualifier[vascular] == "", now$qualifier, x$identificationQualifier[vascular])
  x$scientificNameAuthorship[renamed] <- ""  # that of the name reported
  known <- vascular[!is.na(now$row)]; row <- now$row[!is.na(now$row)]
  x$scientificNameAuthorship[known] <- ifelse(summary.$Subtaxon.Author[row] != "", summary.$Subtaxon.Author[row], summary.$Taxon.Author[row])
  x$taxonID[known] <- summary.$ID[row]
  x$class[known] <- summary.$Class[row]; x$order[known] <- summary.$Order[row]; x$family[known] <- summary.$Family[row]

  # The iNaturalist taxon of those which the summary does not have
  other <- vascular[is.na(now$row)]
  if (length(other) > 0) {
    taxa <- inaturalist_taxa(x$scientificName[other], x$taxonRank[other])
    other <- other[taxa$exact]
    x$taxonID[other] <- taxa$id[taxa$exact]
    groups <- inaturalist_groups(taxa$id[taxa$exact])
    for (g in names(groups)) x[[g]][other] <- ifelse(x[[g]][other] == "", groups[[g]], x[[g]][other])
  }

  # A name for several genera, or a whole group, is given as the phylum it belongs to
  several <- str_detect(x$scientificName, " / |^div\\. ")
  lichens <- x$scientificName == "div. lichens"
  x$kingdom[lichens] <- "Fungi"
  x$scientificName[several] <- ifelse(x$phylum[several] != "", x$phylum[several], x$kingdom[several])
  x$taxonRank[several] <- ifelse(x$phylum[several] != "", "phylum", "kingdom")
  for (f in c("genus", "specificEpithet", "infraspecificEpithet")) x[[f]][several] <- ""
  x$taxonRank <- case_when(x$taxonRank == "infraspecific name" & x$kingdom == "Animalia" ~ "subspecies", x$taxonRank != "" ~ x$taxonRank,
    str_detect(x$scientificName, "(aceae|idae)$") ~ "family", x$scientificName == "Annelida" ~ "phylum", x$scientificName == "Collembola" ~ "class",
    x$scientificName == "Amphipoda" ~ "order", TRUE ~ "")

  # Seaweeds given without their group
  brown <- x$kingdom == "" & x$genus %in% c("Fucus", "Nereocystis", "Sargassum")
  red <- x$kingdom == "" & x$genus %in% c("Chondracanthus", "Mastocarpus", "Mazzaella")
  green <- x$kingdom == "" & x$genus == "Ulva"
  x$kingdom[brown] <- "Chromista"; x$phylum[brown] <- "Ochrophyta"
  x$kingdom[red | green] <- "Plantae"; x$phylum[red] <- "Rhodophyta"; x$phylum[green] <- "Chlorophyta"

  # Dates and places
  x$eventDate <- str_remove(x$eventDate, "(-00)+$")
  whole <- str_extract(x$eventDate, "^\\d{4}(-\\d{2})?(-\\d{2})?$")
  whole <- ifelse(is.na(whole), "", whole)
  span <- str_split_fixed(x$eventDate, "/", 2)
  x$year <- ifelse(span[, 2] == "" | substr(span[, 1], 1, 4) == substr(span[, 2], 1, 4), substr(span[, 1], 1, 4), "")
  x$month <- sub("^0", "", substr(whole, 6, 7)); x$day <- sub("^0", "", substr(whole, 9, 10))
  placed <- x$decimalLatitude != "" & x$decimalLongitude != ""
  uncertainty <- suppressWarnings(as.numeric(x$coordinateUncertaintyInMeters))
  x$coordinateUncertaintyInMeters <- ifelse(placed & !is.na(uncertainty) & uncertainty > 0, x$coordinateUncertaintyInMeters, "")
  datum <- recode(x$geodeticDatum, "NAD 27.00" = "NAD27", "Unknown" = "not recorded", "NAD 83.00" = "NAD83", "NAD 83" = "NAD83", "NAD 27" = "NAD27", "WGS 84" = "WGS84")
  x$geodeticDatum <- ifelse(!placed, "", ifelse(datum == "", "not recorded", datum))
  x$georeferenceVerificationStatus <- recode(x$georeferenceVerificationStatus, "verified by data contributor" = "verified by contributor")
  for (f in c("recordedBy", "identifiedBy", "georeferencedBy")) x[[f]] <- people(x[[f]])

  x <- x[, terms]
  same <- do.call(paste, c(x[, setdiff(terms, if (is.null(prefix)) character() else "catalogNumber")], sep = "\r"))
  repeats <- duplicated(same)
  if (any(repeats)) {
    others <- tapply(x$catalogNumber[repeats], same[repeats], paste, collapse = " | ")
    x$otherCatalogNumbers[match(names(others), same)] <- as.vector(others)
    x <- x[!repeats, ]
  }
  used <- terms[sapply(x, function(v) any(v != ""))]
  path <- file.path(dwc.dir, paste0(source, "_DwC.csv"))
  write.csv(x[, used], path, row.names = FALSE, na = "")
  index[[source]] <<- data.frame(source, file = basename(path), rowsRead = read, rowsLeftOut = read - nrow(x) - sum(repeats), reasonLeftOut = leftOut,
    identicalRowsMerged = sum(repeats), recordsWritten = nrow(x), vascularPlants = sum(x$phylum == "Tracheophyta"),
    madeFrom = paste(from, collapse = "; "), replaces = paste(replaces, collapse = "; "))
}

# Put the records of vascular plants first, and give the kingdom and phylum of the source's own groups
by_group <- function(x, group, vascular, others) {
  known <- others[match(group, others$group), ]
  is.vascular <- group %in% vascular
  x$kingdom <- ifelse(is.vascular, "Plantae", blank(known$kingdom)); x$phylum <- ifelse(is.vascular, "Tracheophyta", blank(known$phylum))
  x[order(!is.vascular), ]
}

# ---- Herbaria and collectors, digitized by digitize_*.R ----

both.collectors <- function(x) { x$recordedBy <- joined(x$recordedBy, given_names(x$associatedCollectors)); x }

write_one("RBCM", RBCM.dwc, "RBCM_vascular_plants_all_exports.csv", read = 264,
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
write_one("Lomer", lomer, "Lomer_Galiano_collections_and_lists.csv",
  replaces = c("Lomer_2022_Galiano_collections_DwC.csv", "Lomer_Gossip_Island_plant_list_2022-06-13.csv"))

cpnwh <- mutate(CPNWH.dwc, recordedBy = joined(recordedBy, associatedCollectors))
write_one("CPNWH", cpnwh[cpnwh$alsoInSourceFile == "", ], "CPNWH_vascular_plants_all_exports.csv", read = 371,
  leftOut = "specimens of UBC and RBCM, in the files of those sources; Mayne Island records")

zich <- Zich.dwc
write_one("Zich_2016", zich, "Zich_2016_Mount_Sutil_vascular_plants.csv", prefix = "ZICH2016:")

write_one("BioBlitz_2017", BioBlitz.dwc, "BioBlitz_2017_vascular_plants.csv", read = nrow(bioblitz), prefix = "BIOBLITZ2017:",
  leftOut = "birds, insects, fungi, slime molds, lichens, bryophytes and a sea lion")

write_one("PMLS", PMLS.dwc, "PMLS_vascular_plants.csv", read = nrow(pmls), prefix = "PMLS2021:", leftOut = "marine animals and algae")

write_one("CMN", mutate(CMN.dwc, occurrenceRemarks = joined(occurrenceRemarks, labelled("Sex", sex)), sex = ""), "CMN_Galiano_Island_all_exports.csv", read = 70, leftOut = "Mayne Island record")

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
write_one("UBC", ubc, c("UBC_Galiano_Island_vascular_plants_2022-10-31_DwC.csv", "UBC_Galiano_Island_vascular_plants_georeferences_2026-11-14.csv",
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
write_one("BC_CDC", bind_rows(cdc, CDC.dwc), c("BC_Conservation_Data_Centre_Galiano_Island_SAR_2019-10-24_DwC.csv", "BC_CDC_publicly_available_occurrences.csv"),
  read = n + nrow(cdc.occurrences), prefix = "BCCDC2019:",
  leftOut = "specimens of UBC and RBCM, in the files of those sources; visits which found no plants; observations in both of its lists",
  replaces = "Erickson_2022_DL21_DL22_BC_CDC_rare_element_occurrences_DwC.csv (a query of the BC CDC's occurrences, not a survey)")

# ---- iNaturalist, from the current download alone ----

# Every observation is kept, and marked for what it is: one which iNaturalist has as captive is cultivated, and one without a date
# is undated. Neither is left out, as both were by the older script parse_iNat_records.R
download <- tail(sort(list.files("../../big_data", "^Galiano_Union_Catalogue_.*-assigned\\.csv$", full.names = TRUE)), 1)
inat <- read_text_csv(download)
inat[] <- lapply(inat, function(v) { v <- str_squish(blank(v)); ifelse(v == "NA", "", v) })
inat <- inat %>% filter(phylum == "Tracheophyta")
n <- nrow(inat)
# An obscured observation has its true position, where the download gives it. The few without one keep a position which iNaturalist
# has moved by some kilometres, so its accuracy says nothing of it. The website doesn't map these
true.position <- inat$private_latitude != ""
moved <- tolower(inat$coordinates_obscured) == "true" & !true.position
inat <- inat %>% mutate(moved = moved, latitude = ifelse(true.position, private_latitude, latitude), longitude = ifelse(true.position, private_longitude, longitude),
                        positional_accuracy = ifelse(moved, "", positional_accuracy)) %>%
  distinct(id, .keep_all = TRUE) %>% filter(scientific_name != "") %>% transmute(
  scientificName = scientific_name, vernacularName = common_name, class, order, family, genus, taxonRank = taxon_rank, datasetName = "iNaturalist",
  # Identified as iNaturalist itself publishes its observations: the address is the occurrenceID, and the number the catalogNumber
  institutionCode = "iNaturalist", occurrenceID = paste0("https://www.inaturalist.org/observations/", id), catalogNumber = id,
  recordedBy = ifelse(user_name == "", user_login, user_name), eventDate = str_sub(observed_on, 1, 10), basisOfRecord = "HumanObservation",
  decimalLatitude = latitude, decimalLongitude = longitude, coordinateUncertaintyInMeters = positional_accuracy, identificationVerificationStatus = quality_grade,
  degreeOfEstablishment = ifelse(tolower(captive) == "true", "cultivated", ""),
  informationWithheld = ifelse(moved, "true position, obscured on iNaturalist", ""),
  georeferenceRemarks = ifelse(moved, "position obscured by iNaturalist", ""))
write_one("iNaturalist", inat, str_remove(download, "^(\\.\\./)+"), read = n, leftOut = "repeated or unnamed observations",
  replaces = "iNaturalist_vascular_plant_observations_2022-10-16_DwC.csv")

# ---- Unpublished lists and surveys whose Darwin Core files hold only their own columns ----

brothers <- read_dwc("Brothers_2020_Galiano_Records_DwC.csv")
n <- nrow(brothers)
brothers$group <- case_when(brothers$Phylum != "Streptophyta" ~ "other", brothers$Subclass == "Bryidae" ~ "Bryophyta", brothers$Subclass == "Marchantiidae" ~ "Marchantiophyta", TRUE ~ "Tracheophyta")
brothers <- brothers %>% arrange(group != "Tracheophyta") %>%
  mutate(datasetName = ifelse(blank(datasetName) == "", "Brothers 2020 Galiano records", datasetName), scientificNameAuthorship = Author, vernacularName = `Common Name`, eventDate = str_replace(eventDate, "^(\\d{4})(\\d{2})(\\d{2})$", "\\1-\\2-\\3"),
         basisOfRecord = ifelse(institutionCode == "UBC", "PreservedSpecimen", "HumanObservation"), georeferenceVerificationStatus = "unable to georeference",
         kingdom = Kingdom, phylum = ifelse(group == "other", Phylum, group), class = ifelse(group == "other", Class, ""), order = Order, family = Family)
write_one("Brothers_2020", brothers, "Brothers_2020_Galiano_Records_DwC.csv", read = n, prefix = "BROTHERS2020:")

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
write_one("Gaylor_et_al_2002_DL63", dl63, "DL63_veg_list_2001-2002_DwC.csv", read = n, prefix = "GCA2002:", leftOut = "row without a name")

bog <- read_dwc("Galiano_Bog_Plant_List_Roemer_2000_DwC.csv")
n <- nrow(bog)
bog <- bog %>% { by_group(., .$Group, "vascular plants", tribble(~group, ~kingdom, ~phylum, "bryophytes", "Plantae", "Bryophyta",
  "charophytes", "Plantae", "Charophyta", "lichens", "Fungi", "Ascomycota")) } %>% survey("Roemer H (2000) Galiano Bog Plant List. Unpublished species list.",
  datasetName = "Galiano Bog Plant List", locality = "Ecological Reserve 128", decimalLatitude = "48.983313", decimalLongitude = "-123.55665",
  coordinateUncertaintyInMeters = "80", georeferencedBy = "Andrew Simon", georeferenceProtocol = "coordinates generalized based on locality information",
  georeferenceVerificationStatus = "verified by data custodian", occurrenceRemarks = joined(labelled("Abundance", Abundance.Notes), Notes))
write_one("Roemer_2000_Galiano_Bog", bog, "Galiano_Bog_Plant_List_Roemer_2000_DwC.csv", read = n, prefix = "ROEMER2000:")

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
write_one("Hunterston_2010", hunterston, "Hunterston_Farms_Bioblitz_2010_sorted_2022-10-16_DwC.csv", read = n, prefix = "HUNTERSTON2010:")

# The checklist abbreviates a genus to its initial after its first species, and sometimes where no species of it precedes
janszen <- read_dwc("Janszen_2003_Outer_Gulf_Islands_Vascular_Plant_Checklist_DwC.csv")
janszen$verbatimIdentification <- janszen$scientificName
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
parsed <- parse_names(janszen$scientificName)
at <- match(parsed$name, parse_names(blank(master[[1]]))$name)
# He has some at the species in one and an infrataxon in the other: match those whose species is in the master sheet once
master.species <- word(parse_names(blank(master[[1]]))$name, 1, 2)
once <- !master.species %in% master.species[duplicated(master.species)]
at <- coalesce(at, ifelse(once, seq_along(master.species), NA)[match(word(parsed$name, 1, 2), ifelse(once, master.species, NA), incomparables = NA)])
write_one("Janszen_2003", janszen %>% transmute(verbatimIdentification, scientificName, basisOfRecord = "MaterialCitation", recordedBy = "Harvey Janszen",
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
write_one("Erickson_Gates_2002_Laughlin_Lake", laughlin, "Laughlin_Vegetation_Data_2002-08-20_DwC.csv", prefix = "GCA2002-2:")

write_one("GCA_Laughlin_Lake_East_End", EastEnd.dwc, "GCA_Laughlin_Lake_East_End.csv", prefix = "GCALAUGHLIN:")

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
write_one("Roemer_2004_Mount_Sutil", roemer, c("Roemer_2004_Mt_Sutil_vegetation_DwC.csv", "Roemer_2004_Mt_Sutil_plot_metadata_DwC.csv"), read = n,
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
write_one("Simon_2018", simon, c("Simon_2018_vegetation_data_DwC.csv", "Simon_2018_transect_coordinates_DwC.csv"), read = n, prefix = "SIMON2021:",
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
for (i in seq_len(nrow(ready))) {
  x <- read_dwc(ready$file[i])
  write_one(ready$source[i], x[order(x$phylum != "Tracheophyta"), ], ready$file[i], prefix = ready$prefix[i])
}

to.review <- bind_rows(to.review) %>% count(outcome, name, writtenAs, verbatim, source, name = "records") %>% arrange(desc(outcome), name)
taxa <- inaturalist_taxa(to.review$name, parse_names(to.review$name)$rank)
to.review <- to.review %>% mutate(iNaturalistName = taxa$name, iNaturalistID = taxa$id, inINaturalist = unname(how[taxa$method]))
write.csv(to.review, "../keys/names_to_review.csv", row.names = FALSE, na = "")

# Names of the summary which iNaturalist has under another name, or whose ID is that of another taxon. A complex shares the
# name of its species, so is no mistake
taxa <- inaturalist_taxa(summary.$Taxon, parse_names(summary.$Taxon)$rank)
of.ID <- lapply(summary.$ID, function(id) if (id != "") taxon_record(taxonomy, id))
rank.of.ID <- sapply(of.ID, function(t) if (is.null(t)) "" else t$rank)
to.check <- data.frame(Taxon = summary.$Taxon, ID = summary.$ID,
  nameOfThatID = sapply(of.ID, function(t) if (is.null(t)) "not known" else paste0(t$name, " (", t$rank, if (!t$active) ", inactive", ")")),
  iNaturalistName = taxa$name, iNaturalistID = taxa$id,
  finding = ifelse(taxa$exact, "the ID is that of another taxon", "iNaturalist has it under another name")) %>%
  filter(is.na(iNaturalistID) | iNaturalistID != ID, rank.of.ID != "complex") %>% arrange(finding, Taxon)
write.csv(to.check, "../keys/summary_names_to_check.csv", row.names = FALSE, na = "")
close_dumps(taxonomy)

index <- bind_rows(index) %>% arrange(source)
write.csv(index, file.path(dig.dir, "DarwinCore_sources.csv"), row.names = FALSE, na = "")
print(index %>% select(source, rowsRead, rowsLeftOut, identicalRowsMerged, recordsWritten, vascularPlants), row.names = FALSE)
