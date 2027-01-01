# The vascular plant workflow

From the sources of Galiano Island's vascular plant records to the checklist, the excluded taxa and the review list, from which the
website's scripts take their data. To refresh everything, run `Rscript scripts/update_records.R` from the project's root - see
*Bringing the records up to date* below.

| Folder | What it holds |
|---|---|
| `scripts/` | The steps which are this project's own: those reading its sources, the one pooling its keys, and the one writing its checklist. The others are in `../scripts/`, shared between the projects. `run_workflow.R` runs them all, and says in what order |
| `records/raw/` | The files as received: exports, spreadsheets |
| `records/digitized/` | Each source as a CSV. Where a source came in several exports, they are joined in `<source>_all_exports.csv` |
| `records/digitized/BioBlitz_2017_all_species.csv` | The lists submitted for the Galiano BioBlitz of 2017 joined into one, of every group; `BioBlitz_2017_vascular_plants.csv` is its vascular plants, from which the Darwin Core file is made |
| `records/digitized/BC_CDC_publicly_available_occurrences.csv` | Every visit and specimen reported in the BC CDC's accounts of its occurrences, with the source whose file already has it. Those which none has join the BC CDC's other records in its Darwin Core file |
| `records/digitized/DarwinCore/` | **The records to pool:** one Darwin Core file for each source, compiled species lists such as Janszen's of 2003 included |
| `records/digitized/source_name_corrections.csv` | Names misspelled in the transcription of a source, and the spelling meant. Applied before the key; `verbatimIdentification` keeps what was written |
| `records/digitized/UBC_Galiano_Island_vascular_plants_georeference_corrections.csv` | Positions of UBC's found to be in error, by catalogue number, each with its new georeference, source and reason. Applied to the Darwin Core file of UBC only while UBC still gives the position in error, which is kept in `verbatimLatitude` and `verbatimLongitude`; if it gives another, the run warns of it |
| `records/digitized/archive/DarwinCore/` | Earlier versions, from which those files are made |
| `summaries/Tracheophyta_summary.csv` | **The one curated summary:** the taxa accepted, each with its names, classification, iNaturalist ID, origin, conservation status and notes, and nothing found from records. To remove a note, delete it from `Notes` |
| `summaries/archive/` | The dated summaries before it, which also held first reports kept by hand. They give the dates of the notes and acceptances |
| `keys/` | Every decision and note: see below |
| `synthesized/` | Written by the workflow: the catalogue, and beside it the records not on the summary, so that none is lost |
| `working_list/` | Written by the workflow: every reported name with its decision, and the checklist filtered from it. The checklist is the summary with each taxon's reporting status and first and last reports added |

The iNaturalist download, `Galiano_Union_Catalogue_<date>-assigned.csv`, is in `big_data/` at the top of the repository, which is not
checked in. The latest there is the one used.

`records/digitized/DarwinCore_sources.csv` says what each file was made from, what it replaces, and how many rows were read, left out
and written. Sources are never merged with one another before the catalogue.

The files named `<source>_DwC.csv` are written by `scripts/write_one_DwC_file_per_source.R`, so are not to be edited by hand.
In them, `scientificName` is the current name, `verbatimIdentification` the name exactly as the source gave it, and `taxonID` the
iNaturalist ID of the name. No record is left out for being of a cultivated plant or without a date: `degreeOfEstablishment` says
`cultivated`, as of every captive iNaturalist observation, and the date is left blank.

A name is resolved by the decisions for its source, the taxon key and the curated summary, and only then by
[taxonomy.assignr](https://github.com/IMERSS/taxonomy.assignr), which runs offline and changes no name: it gives the ID and
classification of names which the summary does not have, and lists those it questions. Its database is built once, in R, with
`taxonomy.assignr::open_dumps()`, and only changes with `taxonomy.assignr::update_dumps()`.

Decisions are made in, or pooled in, `keys/`:

| File | What it holds |
|---|---|
| `vascular_plant_taxon_key_2024.csv` | Synonyms and rejected names, for every source |
| `source_name_decisions.csv` | What one source meant by a name, where that differs from the key |
| `record_decisions.csv` | Decisions on single records, by their ID: rename, reject, planted, not planted, move, redate, questionable or note. A rename may say who identified it, in `identifiedBy` |
| `Galiano_Tracheophyta_taxon_rule_log.csv` | The rules of the earlier review cycles |
| `BC_non_established_plants.csv` | E-Flora BC's [list of vascular plants not established in the province](https://ibis.geog.ubc.ca/biodiversity/eflora/Non-establishedVascularSpeciesinBC.html). Every run asks of any on the checklist, as a candidate for removal. To keep one, give the reason in `Kept.On.Checklist`; to exclude one, reject it in the taxon key as `DELETE: Non-established` and take it off the summary |
| `record_decisions_applied.csv` | Written by the workflow: what each decision on a record changed, or why it was not applied |
| `names_to_review.csv` | Written by the workflow: names which neither the key nor the summary resolves, with what iNaturalist makes of each |
| `summary_names_to_check.csv` | Written by the workflow: names of the summary which iNaturalist has under another name, or whose ID is that of another taxon |
| `common_review_key.csv` | Written by the workflow: every decision and note from every step, one row each |
| `Galiano_Tracheophyta_review_list.xlsx` | Written by the workflow: the open questions on names as a list for the reviewers to fill in, one row for each name, in the format of Emma Menchions' review worksheet. Its second sheet says how |
| `review_sheet_answered.csv` | Written by the workflow: what the reviewers have filled in, collected from the list at the start of every run |

The list and the answers are not in this repository, which is public: what is made from them has the reviewers' decisions, without their
initials or comments. Keep a copy of both, since without the answers the next run would lose the decisions they hold.

## Bringing the records up to date

`Rscript scripts/update_records.R`, run from the project's root, does it all: it fetches the records into `big_data/`, which is not checked in, runs this workflow, prepares and builds
the site, and ends with a report of what there is to look at. The steps which prepare the site are listed, in order, in `update` in `../scripts/project.R`. The workflow takes the latest download there, and sorts every record fetched into those already represented, those identified anew since, which are updated, and those which are new,
by the rules of `../notes/curatorial-rules.md`, 22 to 26. `records/digitized/fetched_records_sorted.csv` counts them, and `records/digitized/identification_changes.csv`
lists each identification which changed. Names never decided on go under review.

## One set of names for a record

A record has the same Darwin Core names and values from its source to the catalogue in `synthesized/`, to the website's data and to the
records downloaded from the website. No script renames them on the way. An iNaturalist observation is identified as iNaturalist publishes
it: `occurrenceID` is its address and `catalogNumber` its number, by which `record_decisions.csv` names it. The checklists are not Darwin
Core. Every column of the catalogue is a Darwin Core term. The website adds the only two which are not:

| Column | What it holds |
|---|---|
| `iNaturalistTaxonId` | The ID of the taxon to which the site joins the record |
| `ProtectedArea` | The protected area in which the record falls: its number in the site's data, as listed in the `regionIndirection` file, and its name in a download |

The summary's `exotic` and `unlisted` are `introduced` and `uncertain` in `establishmentMeans`, and a cultivated plant is told by
`degreeOfEstablishment`.

## The order of review

The rules by which names, origins and conservation statuses are settled are the same in every project: see `notes/curatorial-rules.md`. The evidence for
each name is scored by Emma Menchions' steps, which are among them: the working list and the review list give the score as `confidence`, whether the
BC Conservation Data Centre lists the plant as `regionally_confirmed`, and what to look at first as `to_review`.

## First and last reports

A taxon's reporting status and its first and last reports are never kept by hand. Every run finds them afresh from the records which
then have its name, so a record identified anew, by iNaturalist, the key or a decision, stops counting for its former name. The run
says which reports have changed since the last, and which taxa on the checklist have no record of a wild plant left: each is asked of
in the `question` of the working list. How they are worked out is explained in `scripts/write_checklist.R`.

A taxon which rested only on iNaturalist observations since identified there as something else is simply taken off the summary. It is
not listed among the excluded, and needs no note. If the new identification is the mistaken one, e.g. of the only observation of a
plant, correct that observation in `keys/record_decisions.csv` instead, by a rename.

An identification changed on iNaturalist is only known here once a new download is put in `big_data/`.

## Where it came from

The workflow was made from the vascular plant scripts of
[Biodiversity Galiano](https://github.com/IMERSS/adfsimon-bioinfo/tree/main/Biodiversity_Galiano), which stay there as they were, with
the original transcriptions and the scripts which made the files in `records/digitized/archive/DarwinCore/`. Nothing here reads that
repository. A decision on a name or a record is made here.

## The penultimate working list

`../scripts/write_penultimate_list.R`, shared between the projects, writes `working_list/Galiano_Tracheophyta_penultimate_list.csv`: every taxon on the
checklist, excluded or under review, in the columns of the reviewers' Google Sheets, with its name, records, origin and conservation status as they
now are. It is for bringing such a sheet up to date by hand, and is written whenever the site's summary is prepared. It is not in this repository.
