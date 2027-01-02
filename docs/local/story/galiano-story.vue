<fluid-import src="../../bioreportr/sfc/bioreportr-storyPage.vue"></fluid-import>
<!-- The story's data files, as its bioreportr.yaml names them - written by src/js/storyBuild.js -->
<fluid-import src="../../story/bioreportr-storyData.vue"></fluid-import>
<!-- The atlas's panel, tiles and tooltips, and the panes shared with the other bioReportR stories, each rendering its
     section from its own template - see paneComponent in the front matter of content/story/Traces.Rmd, LostPlants.Rmd
     and Protected.Rmd -->
<fluid-import src="../../bioreportr/sfc/bioreportr-atlasPanel.vue"></fluid-import>
<fluid-import src="../../bioreportr/sfc/bioreportr-storyPageTraces.vue"></fluid-import>
<fluid-import src="../../bioreportr/sfc/bioreportr-storyPageLostPlants.vue"></fluid-import>
<fluid-import src="../../bioreportr/sfc/bioreportr-storyPageProtectedAreas.vue"></fluid-import>
<!-- The pane in memory of Harvey Janszen, which frames the areas of his checklists - see content/story/Remembering.Rmd -->
<fluid-import src="../../bioreportr/sfc/bioreportr-storyPageRemembering.vue"></fluid-import>
<script>
"use strict";

// The story page of the Galiano Island vascular plant report. Its atlas and the panes it shares with the other
// bioReportR stories are layers of the story page defined in static/bioreportr/sfc, given this story's settings here. Its paths are relative to the
// story page, served at /story/, whose panes are written by src/js/storyBuild.js into static/story

fluid.registerNamespace("galiano");

fluid.def("galiano.story", {
    $layers: ["bioreportr.storyPage", "bioreportr.storyData", "bioreportr.atlasPanel", "bioreportr.storyPageTraces", "bioreportr.storyPageLostPlants",
        "bioreportr.storyPageProtectedAreas", "bioreportr.storyPageRemembering"],
    // The species of the Community Science pane, which open on the Atlas, are those of the iNaturalist project of its
    // panels - see paneOverrides below
    // Biodiversity Galiano Island holds every kingdom, so its species are narrowed to the vascular plants
    inatSpeciesQuery: {project_id: 5799, taxon_id: 211194},
    // Galiano Island's record is sparse until the 1970s and then crowded into a few years, e.g. 107 key moments in 2016
    // alone, so the opening timeline's pass is brisk. It opens on a random year, as on the other sites - see
    // bioreportr.traces.pacingDefaults in bioreportr-tracesPane.vue
    traces: {
        $component: {
            pacing: {
                targetMs: 160000
            }
        }
    },
    // The sources of the history of the curatorial notes on each taxon, by the column of the file holding each, oldest first - for Galiano Island, only the
    // notes of the Biodiversity Galiano review of the checklist, credited for now to Andrew Simon, who curates it, until
    // the author of each note can be told apart
    curationHistorySources: [
        {field: "notes", source: "Andrew Simon", label: "Review notes"}
    ],
    // The Download list panel names the story's whole area so, and its files so - see bioreportr-list.vue
    list: {
        $component: {
            areaName: "the whole of Galiano Island",
            // The stem of each downloaded checklist's file name, in plain letters
            fileStem: "Flora-of-Galiano-Island"
        }
    },
    paneOverrides: {
        Traces: {
            visibleMap: true,
            // The timeline plays over dimmed satellite imagery - every other pane shares one pale base map
            satellite: true
        },
        Remembering: {
            visibleMap: true,
            // Harvey's pane frames the areas of his checklists itself - see bioreportr.remembering.frame
            framesItself: true
        },
        Solow: {
            layers: ["reknitr.solowPaneHandler"]
        },
        TopContributions: {
            iNatPanels: [{
                // The vascular plants of the iNaturalist project Biodiversity Galiano Island - the project holds every
                // kingdom, so its observations are narrowed to the taxon
                taxon: {
                    id: 211194,
                    str: "Vascular plants"
                },
                project: {
                    id: 5799,
                    str: "biodiversitygaliano"
                },
                features: [{ // recentObservations
                    desc: "Recent vascular plant observations of Biodiversity Galiano"
                }, { // commonTaxa
                    desc: "The vascular plants most often reported to Biodiversity Galiano"
                }, { // favourites
                    desc: "The most favourited vascular plant observations of Biodiversity Galiano"
                }, { // stats
                    desc: "Statistics of the vascular plant observations of Biodiversity Galiano"
                }]
            }]
        }
    }
});
</script>

<style>
/* The Hul'qumi'num names of plants in the checklist, which this story alone has - upright, as italics mark a scientific name, and told
   from that by their colour. See scripts/assign_hulquminum_names.R */
.checklist-hulq-name {
    font-family: "Open Sans", "Noto Sans", "Helvetica Neue", "Segoe UI", sans-serif;
    color: #1d6a80;
}

.checklist-hulq-name em {
    font-style: normal;
}
</style>
