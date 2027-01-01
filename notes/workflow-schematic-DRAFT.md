# How the workflows fit together - DRAFT

A first sketch of how the Biodiversity Galiano workflow, the review workflow made for the Saanich Peninsula, and the
website framework connect, as a basis for a `bioreportR` package used within a template repository. It records what
exists as of 24 December 2026. It is expected to be simplified later, once the questions at the end are settled.

```mermaid
flowchart TD
  A[Historical sources: PDFs, lists, exports] --> S1[1. Digitize]
  S1 --> B[One Darwin Core file per source]
  B --> S2[2. Normalize names]
  K[Common review key: decisions and notes] --> S2
  S2 --> N[Names to review]
  S2 --> S3[3. Consolidate]
  I[iNaturalist and GBIF records] --> S3
  S3 --> C[Full catalogue]
  C --> S4[4. Working list: every reported name and its decision]
  K --> S4
  N --> K
  S4 --> F[Checklist]
  S4 --> X[Excluded taxa]
  S4 --> U[Under review]
  U --> O[Review sheet: open questions only]
  O --> S5[5. Review]
  L[Reference floras] --> S5
  S5 -. answers .-> K
  X --> S6
  C --> S6
  F --> S6[6. Prepare site data]
  G[Settings, boundaries, conservation ranks] --> S6
  S6 --> P[Site data package]
  P --> S7[7. Build website]
  R[Story pages in R Markdown] --> S7
  S7 --> W[Published site]
  K -. notes shown with each taxon .-> S7
  W -. community notes, always open .-> K
```

Steps 1 to 3 come from the Biodiversity Galiano workflow, 4 and 5 are the general form of the Saanich review, and 6 and 7 the
website framework. All of them are in this repository: steps 1 to 5 in `workflow/`, whose `README.md` describes its folders.

## What does each step now

Steps 1 to 5 were moved here from `adfsimon-bioinfo` on 25 December 2026. That repository is as it was, and nothing here reads it.

| Step | Now | State |
|---|---|---|
| 1. Digitize | `workflow/scripts/digitize_*.R` | Works; a script for each source |
| 2. Normalize names | `write_one_DwC_file_per_source.R`, with `inaturalist_taxonomy.R` of `scripts/` | Works; written for Galiano |
| 3. Consolidate | `scripts/consolidate_records.R` | Works; shared between the projects |
| 4. Working list | `pool_review_decisions.R`, then `write_working_list.R` of `scripts/` | Works; the second shared between the projects |
| 5. Review | The review list, `workflow/keys/Galiano_Tracheophyta_review_list.xlsx`, in the format of Emma's worksheet | Tested with made-up answers; not shared with anyone yet |
| 6. Prepare site data | the other `scripts/*.R`, then `R/build.R` | Works; many file names fixed in the scripts |
| 7. Build website | `npm run build`, or *Build Website* in RStudio | Works |

Every record on the website, those of iNaturalist among them, comes from the consolidated catalogue, and so has passed through
the taxon key. That holds every vascular plant observation of the iNaturalist union catalogue of 30 December 2025, the captive and
undated ones too: the output of the older script `parse_iNat_records.R`, which left those out, is no longer read.

## Decided

- **A name reported only to species stays at species where the checklist has more than one of its infrataxa** - 13 species.
  Where the checklist has only one, the name takes that infrataxon, as before.
- **A species is never listed beside its own infrataxa,** since that would overstate the known diversity.
- **Synonyms are settled upstream as far as possible.** Any of them can be reopened in the review sheet or on the website.
- **One common review key** is to hold the decisions of every step.

## Names reported only to species

The taxon key and the rule log now hold the 13 species at species, and the consolidated catalogue already did. On the
website each is in the tree of taxa above its infrataxa, off the checklist, so that its records are shown but it is not counted.

| Vignette | What it lists | Records held at species |
|---|---|---|
| Atlas | Taxa of the checklist, by reporting status | On the map and in the totals; the species has its own page, but the search box doesn't offer it |
| In Memoriam, Lost Plants, Find the Plants | Taxa of the checklist, each by its own records | Not used: an infrataxon is judged only by the records which name it |
| Protected Areas | Native taxa of the checklist | Left out, 561 of them within protected areas |
| Living Data | Taxa of the checklist | In the totals |
| Lost Plants, *Excluded* | Names kept off the checklist, from the working list | Not used |

Still to settle:

- The search box and Protected Areas would each need a change to the shared framework.
- *Claytonia exigua* ssp. *exigua* is shown as lost, though the species was recorded in 2022.
- *Circaea alpina* ssp. *alpina*: the observations identified only to species stay with the species. No record names the subspecies.

## The working list

One list, a step of the workflow, holds every reported name with the decision on it, and everything downstream is filtered from
it. It is written afresh on every run from the full catalogue and the common review key, so is never edited itself: a decision
changes the key, and the key changes the list. The acceptance of each taxon now on the checklist is a decision in the key like
any other. As of 24 December 2026 it has 1,318 names and accounts for all 28,120 records:

| Goes to | Decision | Names | Records |
|---|---|---|---|
| Checklist | Accepted | 812 | 25,038 |
| Excluded | Not established | 57 | 104 |
| Excluded | Rejected | 10 | 11 |
| Under review | Undecided | 94 | 167 |
| Records only | Held at species | 14 | 939 |
| Records only | Identified only above species | 331 | 1,861 |

The checklist so filtered is the curated summary, `workflow/summaries/Tracheophyta_summary.csv`, with the reporting status and first and last
reports of each taxon added from the records which now have its name. `workflow/run_workflow.R` runs steps 1 to 4 together, in under half
a minute.

What is not yet joined to it: the normalizing of names (step 2), which still reads the taxon key
rather than the common key; and `Tracheophyta_review.R` in `adfsimon-bioinfo`, of whose log of rules the key reads a copy.

## The website fed by the working list

Applied on 24 December 2026, with the iNaturalist records taken from the consolidated catalogue since 25 December. The site's
scripts take their names, checklist and excluded taxa from the working list, and the
decisions on single records with them. `scripts/prepare_summary.R` gives the order in which they run.

| | Before | Now |
|---|---|---|
| Taxa on the checklist | 812 | 812 |
| Records | 24,734 | 26,053 |
| Taxa with records | 792 | 796 |
| Confirmed, historical, new | 547, 82, 183 | 545, 82, 185 |
| Lost Plants gallery | 51 | 50, without *Carex livida* and *Poa howellii*, and with *Pinus ponderosa* var. *ponderosa* |
| Excluded | 56 | 128, with *Cardamine angulata*, *Fraxinus latifolia* and 70 names known only from cultivated plants |
| Native taxa in protected areas | 375 of 438 | 374 of 441 |
| Taxa with no extirpation probability | 20 | 52, chiefly those known only from Janszen's undated list |
| Earliest record | 1958 | 1928, from specimens of the Royal BC Museum |

- Of the records gained, 942 are held at species. Seventeen rows are gone, each a second entry of a row which its source still has.
- The extirpation probabilities cover the whole period of record, so an earlier start changes most of them, though few by much.
- Every position is the true one where iNaturalist gives it. Four observations have only a position which iNaturalist has
  obscured. They are marked so upstream, and are listed on the site but not mapped.
- An excluded name stays out of the gallery if the checklist has its taxon under another, e.g. *Carex rostrata*.
- 66 of the records shown are of cultivated plants, and 10 are iNaturalist observations without a date - see below. *Echinops
  sphaerocephalus* is known only from a cultivated plant, and *Pinus ponderosa* var. *ponderosa* only from those and Janszen's list.
- The Protected Areas pane still counts a cultivated plant as a report of its species. That is in the shared framework.

## The common review key

`workflow/scripts/pool_review_decisions.R` pools the present files into
`workflow/keys/common_review_key.csv`, one row for each decision or note: what it is about, the action, the reason in the
curator's own words, who made it and when, the step it came from, and whether it is standing or open. The working list is
made from it.

| Where a note is made | How it reaches the key | What happens then |
|---|---|---|
| Upstream: digitizing and consolidating | From the taxon key and the decisions for one source | Applied to the names on every run |
| On a single record | From `record_decisions.csv` | Applied to that record on every run |
| Checklist `Notes` | One row each, with a suggested topic: name, identification, establishment, place, record | The topic says which step it bears on |
| Review list | One row for each name in question; the answers are collected into `review_sheet_answered.csv` | The answer stands, and the row it answers is kept as superseded |
| Website | From `static/curation/taxa.csv` and `observations.csv` | Always open: a curator decides whether to act |

## Decisions on single records

A decision may be about one record rather than a name: this specimen is misidentified, that plant was sown. These are made in
`workflow/keys/record_decisions.csv`, one row each: the record's ID, its name, the action, a new value if there is one, the reason, who
decided and when. Every one of the 28,402 records has an ID which no other shares.

| Action | What happens to the record |
|---|---|
| rename | Identified as another taxon; the former name is kept with it |
| reject | Set aside: kept, but counted for no taxon and not shown on the website |
| planted | Marked as from a planting, and left out of the taxon's extirpation probability |
| not planted | Marked as wild, whatever is planted near it, or though iNaturalist has it as captive |
| move, redate | Given a corrected position or date; the former one is kept in its remarks |
| note | Nothing changes |

The consolidation applies them, so the source files stay as they were, and writes what each one changed in
`workflow/keys/record_decisions_applied.csv`. A decision whose record can't be found, or is of another plant than it says, is not applied but
stays open, and is reported by every run: this guards against a source which numbers its records anew. A visitor's note on a
record of the website stays open in the key too, with the record's ID, until a decision on that record is made here. Records are
reviewed apart from names, so none of this is in the review list.
The working list shows every such decision beside its taxon.

The first are those on *Meconella oregana*: the iNaturalist and BC CDC records of 2014 are planted, and Janszen's specimen of
1980, V107366, is not. The website reads them from here, in place of its own `record-annotations.csv`, which went by place.

## Cultivated plants, and records without a date

No record is left out for being either: it is kept, and marked for what it is.

| Record | How it is marked | What follows |
|---|---|---|
| Captive on iNaturalist | `degreeOfEstablishment` is `cultivated` | Shown on the website as cultivated, but left out of the taxon's extirpation probability and reporting status, as one decided to be planted is |
| Without a date | No date is given to it | Shown, but it counts neither as a historical nor as a recent iNaturalist observation. The undated entries of a list, e.g. Janszen's, count as historical |

A name known only from cultivated plants is decided by its records: it is `planted`, so is on the working list and among the excluded
taxa, and isn't asked of the reviewers. Any decision on the name in the taxon key takes the place of that, and so does its first record
of a wild plant, which puts it in question. An accepted taxon known only from cultivated plants stays on the checklist, with a question
beside it in the working list.

## Order of the steps - recommended

Normalize each source on its own, then combine them. A decision can then hold for one source alone, each record keeps its
name as reported, and an error can be traced to its source. iNaturalist and GBIF, once merged, are treated as one more source
and go through the same key. A last check after combining finds any name which the key or the checklist doesn't have.
