# Take the outdated swaps out of the taxon key, keys/vascular_plant_taxon_key_2024.csv, by the names which the latest curated
# summary accepts.
#
# Input:  ../keys/archive/vascular_plant_taxon_key_2024_as_of_2026-11-15.csv   the key as it was
#         the summary of 2026-04-04
# Output: ../keys/vascular_plant_taxon_key_2024.csv
#         ../keys/taxon_key_changes_2026-12-24.csv      every swap removed or changed, and why
#         ../keys/taxon_key_to_decide_2026-12-24.csv    those which the summary cannot settle, left as they were
#
# A swap is removed if it repeats another, or if the summary accepts the very name it replaces. It is changed if the summary
# accepts another name for what it points to: that which the key itself swaps for it, or the species without its infrataxon.
# One is added where the key had the accepted name and its synonym the wrong way round.
# The curator decided on 2026-12-24 that a name given only to species is held at species where the summary has more than one of
# its infrataxa, since which of them is meant is unknown. Where it has only one, the key's swap for that one stands.
# It was run once. The curator's decisions since are made in the key itself, and added by hand to the list of changes: running it again
# would undo them.

source("source_file_functions.R")

key <- read_text_csv("../keys/archive/vascular_plant_taxon_key_2024_as_of_2026-11-15.csv")
key[] <- lapply(key, function(v) ifelse(is.na(v), "", v))
accepted <- blank(read_text_csv("../summaries/archive/Tracheophyta_summary_2026-04-04.csv")$Taxon)
binomial <- function(x) word(x, 1, 2)

changes <- data.frame()
log_change <- function(rows, action, newTaxon, reason) if (any(rows)) changes <<- bind_rows(changes, data.frame(Taxon = key$Taxon[rows],
  Matched.Taxon = key$Matched.Taxon[rows], action, New.Matched.Taxon = newTaxon, reason, Critical.Note = key$Critical.Note[rows]))

repeated <- duplicated(key)
log_change(repeated, "removed", "", "repeats another row")
key <- key[!repeated, ]

swap <- key$Matched.Taxon != ""
own <- swap & key$Taxon %in% accepted
was <- key[own, ]
log_change(own, "removed", "", ifelse(was$Taxon == was$Matched.Taxon, "swaps an accepted name for itself", "the summary accepts the name itself"))
key <- key[!own, ]

swap <- key$Matched.Taxon != ""
lost <- swap & !key$Matched.Taxon %in% accepted
conflicting <- lost & key$Taxon %in% key$Taxon[swap & !lost]
log_change(conflicting, "removed", "", "another row swaps the name for one the summary accepts")
key <- key[!conflicting, ]

lost <- key$Matched.Taxon != "" & !key$Matched.Taxon %in% accepted
current <- was$Taxon[match(key$Matched.Taxon, was$Matched.Taxon)]
species <- ifelse(str_count(key$Matched.Taxon, " ") > 1 & binomial(key$Matched.Taxon) %in% accepted, binomial(key$Matched.Taxon), NA)
current <- ifelse(is.na(current), species, current)
update <- lost & !is.na(current)
log_change(update, "changed", current[update], "the summary has this name in place of the one swapped for")
key$Matched.Taxon[update] <- current[update]

# Where the summary accepts a name which the key swapped for another, that other is the synonym: add it, if of another name
# altogether. Infrataxa of the same species are resolved by their species in write_one_DwC_file_per_source.R
back <- was %>% filter(Taxon != Matched.Taxon, binomial(Taxon) != binomial(Matched.Taxon), !Matched.Taxon %in% accepted, !Matched.Taxon %in% key$Taxon) %>%
  transmute(Taxon_ = Matched.Taxon, Matched.Taxon = Taxon, Critical.Note = "synonym, by the summary") %>% rename(Taxon = Taxon_) %>% distinct()
changes <- bind_rows(changes, back %>% transmute(Taxon, Matched.Taxon = "", action = "added", New.Matched.Taxon = Matched.Taxon,
  reason = "the key had the swap the other way round", Critical.Note))
key <- bind_rows(key, back)
key <- key[order(key$Taxon), ]

# Held at species: a name given only to species, abbreviated or sensu lato included, which was swapped for one of several
infrataxa <- accepted[str_detect(accepted, " (ssp|var)\\. ")]
several <- names(which(table(binomial(infrataxa)) > 1))
only.species <- str_count(key$Taxon, " ") == 1 | str_detect(key$Taxon, " sens\\. lat\\.$")
hold <- only.species & word(key$Taxon, 2) == word(key$Matched.Taxon, 2) & str_count(key$Matched.Taxon, " ") > 1 & binomial(key$Matched.Taxon) %in% several
hold <- hold & !is.na(hold)
log_change(hold, "changed", binomial(key$Matched.Taxon[hold]), "held at species, by the curator's decision: the summary has more than one of its infrataxa")
key$Matched.Taxon[hold] <- binomial(key$Matched.Taxon[hold])
key$Critical.Note[hold] <- "hold at species: infrataxon not given, and the summary has more than one (A. Simon, 2026-12-24)"
key <- distinct(key)

# Left for a decision
decide <- bind_rows(
  key %>% filter(Matched.Taxon != "", !Matched.Taxon %in% accepted, !str_detect(Critical.Note, "^hold at species")) %>% mutate(question = "the summary has neither name: add it to the summary, or swap it for another?"),
  key %>% filter(Taxon == "Potentilla egedii") %>% mutate(question = "the key swaps P. anserina ssp. pacifica for Argentina pacifica: this too?"),
  key %>% filter(Taxon %in% Taxon[duplicated(Taxon)]) %>% mutate(question = "swapped for two names"),
  key %>% filter(Taxon == "M. sativa") %>% mutate(question = "in Janszen's list, by its order and his master sheet, this is Medicago sativa"),
  key %>% filter(Taxon == "P. palustris") %>% mutate(question = "in Janszen's list, by its order and his master sheet, this is Potentilla palustris (Comarum palustre): he has Poa palustris only from Saturna"),
  key %>% filter(Taxon == "Plectritis congesta brachystemon") %>% mutate(question = "should this be Plectritis congesta ssp. brachystemon, which the summary accepts?"),
  key %>% filter(Matched.Taxon != "", str_detect(Critical.Note, "verify|validation|legacy")) %>% mutate(question = "its own note asks for it to be verified"),
  key %>% filter(Matched.Taxon == "", !str_detect(Critical.Note, "^DELETE")) %>% mutate(question = "no name and no reason given")) %>%
  group_by(Taxon, Matched.Taxon, Critical.Note) %>% summarise(question = paste(question, collapse = "; "), .groups = "drop")

write.csv(key, "../keys/vascular_plant_taxon_key_2024.csv", row.names = FALSE)
write.csv(changes, "../keys/taxon_key_changes_2026-12-24.csv", row.names = FALSE)
write.csv(decide, "../keys/taxon_key_to_decide_2026-12-24.csv", row.names = FALSE)
message("key: ", nrow(key), " rows; ", sum(changes$action == "removed"), " removed, ", sum(changes$action == "changed"), " changed, ", sum(hold), " of them held at species, ", nrow(back), " added, ", nrow(decide), " to decide")
