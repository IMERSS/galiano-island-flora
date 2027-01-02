# The settings, beyond its data files named in bioreportr.yaml and bioreportr-prep.yaml, of the Galiano Island project read by the shared scripts of the bioReportR framework, such as
# scripts/intersectShapes.R and scripts/Protected_map_mapbox.R. This file is the project's own, and is not copied by
# copyFrameworkOut.sh

# The project's data files: those its story page reads, named in bioreportr.yaml, and those which only prepare them,
# named in bioreportr-prep.yaml
config <- c(yaml::read_yaml("bioreportr.yaml")$data, yaml::read_yaml("bioreportr-prep.yaml")$data)

project <- list(
  # The year from which a record counts as recent, shared with the story page through the settings of bioreportr.yaml
  recentYear = yaml::read_yaml("bioreportr.yaml")$settings$recentYear,
  # The source catalogue, whose records are labelled with the regions they fall in
  obsFile = file.path("tabular_data", config$catalogue),
  # The index of the shapes the records are intersected with - see spatial_data/vectors
  shapeIndexFile = file.path("tabular_data", config$shapeIndex),
  # The iNaturalist projects whose observations scripts/fetch_inaturalist.R fetches: Biodiversity Galiano Island, and the Biodiversity
  # Galiano Collection Project, which has every observation within the place Galiano Island, BC, CA - the island and those beside it, e.g.
  # Parker and Gossip - which is not casual. taxon is the iNaturalist id of the vascular plants, and file the name of the download in big_data
  inaturalist = list(queries = list(list(project_id = 5799), list(project_id = 147834, not_in_project = 5799)), taxon = 211194, file = "Galiano_Union_Catalogue"),
  # The records which scripts/fetch_gbif.R fetches from GBIF: those within the project's boundary, drawn by Chu in 2021, which takes in
  # Parker and Gossip and the other islands beside Galiano, unlike Galiano.geojson, the shore of the island itself, and those naming the
  # place. taxon is GBIF's key of the vascular plants, and file the name of the download in big_data
  gbif = list(boundary = "spatial_data/vectors/Galiano_project_boundary.geojson", place = "Galiano", country = "CA", taxon = 7707728,
    file = "Galiano_GBIF_Tracheophyta",
    # Labels of places outside it, whose specimens have a position within it by mistake. Campbell Bay is on Mayne Island
    elsewhere = "^Vancouver Island|^Mayne Island|Mayne Island West side|[Ll]ake Cowichan|Ladner|Campbell Bay"),
  # The workflow assigns the reporting statuses, by Harvey Janszen's checklist as well as the dated records - see scripts/assign_reporting_status.R
  workflowStatuses = TRUE,
  # What scripts/update_records.R runs to bring the site up to date, after workflow/run_workflow.R: the steps which prepare its data, in order,
  # and the panes whose text or maps follow it
  update = list(
    steps = c(
      "scripts/prepare_sources.R", "scripts/prepare_working_list.R",
      "scripts/prepare_excluded_taxa.R", "scripts/prepare_set_aside_taxa.R", "scripts/prepare_excluded_taxa.R",
      "scripts/prepare_summary_final.R", "scripts/prepare_obs.R", "scripts/prepare_set_aside.R",
      "scripts/intersectShapes.R", "scripts/assign_conservation_status.R", "scripts/apply_record_annotations.R",
      "scripts/apply_study_estimates.R", "scripts/assign_accepted_names.R", "scripts/assign_conservation_status.R",
      "scripts/assign_hulquminum_names.R",
      "scripts/prepare_excluded_taxa.R", "scripts/prepare_curation_history.R", "scripts/write_penultimate_list.R"),
    panes = c("Traces", "Status", "LostPlants", "Solow", "TopContributions", "Protected")),
  # The summary of the catalogue's taxa
  summaryFile = file.path("tabular_data", config$summary),
  # The settings of the curation history, read by scripts/prepare_curation_history.R from the Biodiversity Galiano summary,
  # named as the list in bioreportr-prep.yaml - its one source, the summary's Notes, given as the field "notes" as
  # curationHistorySources in galiano-story.vue names it, and the notes of the taxa kept off the checklist, from the
  # working list written by scripts/prepare_working_list.R
  # The columns of the checklist naming each taxon and giving its provincial and national statuses, read by
  # scripts/assign_conservation_status.R for any taxon which the BC CDC's rankings don't rank
  conservation = list(name = "Taxon", provincial = "Provincial.Status", national = "National.Status"),
  # What workflow/run_workflow.R runs for this project beside the steps which every project has: its checklist, with the first and last reports of each taxon
  workflow = list(lists = list("workflow/scripts/write_checklist.R")),
  # The pooling of the workflow's records, by scripts/consolidate_records.R: the name of its files, the files of its taxon key, in workflow/keys,
  # and the latitudes and longitudes to which a decision may move a record
  # Notes on the sources
  # - BC CDC: request fresh data, and ask for the EO ID for use as unique ID: the present numbers follow the order of the rows
  # - Erickson 2022, DL21 & DL22: not included. Its table is a query of BC CDC element occurrences, not survey detections. Its vascular rows are
  #   ecological communities, a non-detection (Plagiobothrys tenellus, 'not seen since 1980'), or occurrences among the BC CDC 2019 records
  # - Lomer: the specimens will be deposited at UBC, and should be checked for duplicates against UBC records in the future
  # - GCA DL63 vegetation inventory: not yet added
  # - Galiano BioBlitz of 27 May 2017: from the lists its participants submitted, joined by digitize_BioBlitz_2017.R. What they also put on
  #   iNaturalist, or collected for UBC, is in the files of those sources too
  consolidation = list(
    name = "Galiano_Island",
    taxonKeys = "vascular_plant_taxon_key_2024.csv",
    position = "^4[89](\\.\\d+)?, ?-12[34](\\.\\d+)?$"),
  curation = list(
    # The region as the review list names it
    region = "Galiano Island",
    nameColumn = "Taxon",
    idColumn = "ID",
    history = list(notes = "Notes"),
    # The notes' reviewers' signatures, e.g. "(QC)" or "-AS, HJ", are spelled out
    expandInitials = "notes",
    reviewedBy = NULL,
    # The reviewers who sign the notes with their initials - in citations, e.g. "HJ (2001)", initials are left as written
    reviewers = c(
      AS = "Andrew Simon",
      HJ = "Harvey Janszen",
      QC = "Quentin Cronk"
    ),
    automatic = c(),
    # The flags of the working list by which the curators exclude a taxon, each with the label shown for it - those of
    # the Saanich Peninsula, onto which scripts/prepare_working_list.R maps the Biodiversity Galiano decisions
    flags = c(is_doubtful = "doubtful", is_persisting_or_waif = "persisting or waif", is_planted = "planted"),
    # Of the names set aside, the gallery shows those which scripts/prepare_working_list.R chooses
    choosesSetAside = TRUE
  ),
  # The settings of the map of Harvey Janszen's checklists in the pane in memory of him, read by
  # scripts/Janszen_checklists_mapbox.R: the area picked out as the project's own - Galiano Island, which lies within
  # his Outer Gulf Islands checklist and so is drawn over it from the project's own boundary
  janszen = list(
    highlight = "Galiano",
    extraAreas = data.frame(folder = "Galiano", name = "Galiano Island", path = "spatial_data/vectors/Galiano.geojson")
  ),
  # Where the Atlas opens, a little nearer the island than the Protected Areas pane
  atlas = list(view = list(lon = -123.45, lat = 48.936, zoom = 10.3)),
  # The settings of the Protected Areas pane's map and summaries, read by scripts/Protected_map_mapbox.R
  protected = list(
    # The categories of protected area, in order of precedence, coloured from the site's own: its blue, sand and
    # purple, softened greens and teal, set on the dark satellite base
    # set on the dark satellite base - those of the Saanich Peninsula, of which Galiano Island has four
    palette = data.frame(
      category = c("National park reserve", "Ecological reserve", "Provincial park", "Migratory bird sanctuary",
                   "Regional park", "Water supply area", "Private conservation land"),
      color = c("#5a96d2", "#decb90", "#8cc084", "#9fd0e0", "#4fae98", "#7c86c9", "#a593d8")
    ),
    # Each category in the plural, as it opens a sentence - or in the singular, for a category of a single area, as
    # Galiano Island's one ecological reserve and one regional park
    categoryPlural = c("National park reserve" = "The national park reserve", "Ecological reserve" = "The ecological reserve",
      "Provincial park" = "Provincial parks", "Migratory bird sanctuary" = "Migratory bird sanctuaries",
      "Regional park" = "The regional park", "Water supply area" = "Water supply areas",
      "Private conservation land" = "Private conservation lands"),
    # The island's shore, framing the study area
    boundary = function () sf::st_read("spatial_data/vectors/Galiano.geojson", quiet = TRUE),
    view = list(lon = -123.42, lat = 48.925, zoom = 10.4),
    # The wording of the summaries, where it is not the default - see default.text in scripts/Protected_map_mapbox.R
    text = list(
      overview = function (v) str_glue("Based on our current knowledge, {v$stats$protected.percent} percent of the ",
        "{v$stats$species} native vascular plant species known to the island have been reported within its ",
        "protected and conserved areas, from provincial parks and its ecological reserve to the lands held by the Galiano ",
        "Conservancy Association, the Islands Trust Conservancy, the Galiano Club and other conservancies. The other ",
        "{v$stats$unprotected} have so far been recorded only outside them."),
      # Shown only once the island has a published KBA - see has.kbas in scripts/Protected_map_mapbox.R
      kbas = function (v) str_glue("Key Biodiversity Areas mark the places that matter most for the persistence of species and ",
        "ecosystems. The island holds {v$published} published Key Biodiversity Areas, and {v$proposed} more are proposed. ",
        "Together the published KBAs hold {v$percent(v$stats$kba)} percent of the native plant diversity known to the ",
        "island: {v$stats$kba} of its {v$stats$species} native vascular plant species have been ",
        "reported within them.")
    )
  )
)
