# Helpers shared by the scripts which each write one source's own file: digitize_RBCM_vascular_plants.R,
# digitize_Lomer_collections.R, digitize_CPNWH_vascular_plants.R and digitize_CMN_records.R. Each source keeps a file of
# its own - records of one source are never written into the file of another.

suppressMessages({
  library(readxl); library(dplyr); library(stringr); library(sf)
})

raw.dir <- "../records/raw"
dig.dir <- "../records/digitized"
dwc.dir <- "../records/digitized/DarwinCore"                  # one file for each source, from which all records are pooled
archive.dir <- "../records/digitized/archive/DarwinCore"      # the older versions these are made from or replace

# The island's outline, as the site has it
island.file <- "../../spatial_data/vectors/Galiano.geojson"

read_text_csv <- function(path) {
  as.data.frame(readr::read_csv(path, col_types = readr::cols(.default = "c"), show_col_types = FALSE, name_repair = "minimal"))
}

blank <- function(x) { x <- as.character(x); ifelse(is.na(x), "", str_squish(x)) }

# The distance in metres from each point to the furthest shore of the island, for a record known only to be on it
island_uncertainty <- function(lat, lon) {
  island <- st_transform(st_union(st_make_valid(st_zm(st_read(island.file, quiet = TRUE)))), 32610)
  shore <- st_cast(st_convex_hull(island), "POINT")
  points <- st_transform(st_as_sf(data.frame(lon = as.numeric(lon), lat = as.numeric(lat)), coords = c("lon", "lat"), crs = 4326), 32610)
  as.character(round(apply(st_distance(points, shore), 1, max), -2))
}

# The distance in metres of each point from the island, NA without coordinates
distance_from_island <- function(lat, lon) {
  island <- st_transform(st_union(st_make_valid(st_zm(st_read(island.file, quiet = TRUE)))), 32610)
  lat <- suppressWarnings(as.numeric(lat)); lon <- suppressWarnings(as.numeric(lon))
  ok <- !is.na(lat) & !is.na(lon)
  out <- rep(NA_real_, length(lat))
  if (any(ok)) {
    points <- st_transform(st_as_sf(data.frame(lon = lon[ok], lat = lat[ok]), coords = c("lon", "lat"), crs = 4326), 32610)
    out[ok] <- as.numeric(st_distance(points, island))
  }
  out
}

# Assemble a name from its parts, without authors: 'Genus species ssp. x var. y'
join_name <- function(genus, species, subspecies = "", variety = "") {
  subspecies <- blank(subspecies); variety <- blank(variety)
  str_squish(paste(blank(genus), blank(species), ifelse(subspecies == "", "", paste("ssp.", subspecies)),
                   ifelse(variety == "", "", paste("var.", variety))))
}

write_source <- function(x, path) {
  x[] <- lapply(x, blank)
  write.csv(x, path, row.names = FALSE, na = "")
  message(basename(path), ": ", nrow(x), " rows")
}

# Read an export of the Consortium of Pacific Northwest Herbaria, which leaves the quotes within its fields unescaped, e.g.
# those of seconds of latitude, and so must be split on the quotes and commas between fields
read_cpnwh <- function(path) {
  lines <- str_remove(readLines(path, encoding = "UTF-8", warn = FALSE), "\r$")
  parts <- strsplit(str_sub(lines, 2, -2), '","', fixed = TRUE)
  width <- length(parts[[1]])
  parts <- lapply(parts, function(x) c(x, rep("", width - length(x))))
  stopifnot(all(lengths(parts) == width))
  x <- as.data.frame(do.call(rbind, parts[-1]))
  names(x) <- parts[[1]]
  x[] <- lapply(x, function(v) blank(str_replace_all(v, '""', '"')))
  x
}
