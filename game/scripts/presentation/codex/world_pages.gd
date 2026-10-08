class_name WorldPages
extends RefCounted
## The codex pages of the world menu (A4.95, chapter Chronik): the details of
## a world. Builders only: the WorldMenu owns the flow.

## Placeholder lines for a world's traces, in the rune script (filled from A7).
const TRACE_LINES := ["RISS GEFLECHT","DAEMMER WALD","URALT STEIN"]
const RUNE_BASE := 0xE000
const RUNE_COUNT := 8

## Left: the world itself.
static func details_left(descriptor: WorldDescriptor, on_back: Callable) -> CodexPage:
	var page := CodexPage.new()
	page.heading(DuskrootLocale.t("CODEX_CHRONICLE"))
	page.title(descriptor.display_name)
	var planet := InkPlanet.new()
	planet.name = "DetailsPlanet"
	page.add(planet)
	planet.show_world(descriptor)
	page.line(DuskrootLocale.t("WORLD_SEED") % descriptor.seed)
	page.spacer()
	page.button(DuskrootLocale.t("COMMON_BACK"),on_back,true).name = "DetailsBack"
	return page

## Right: its entry (dates and play time) and the traces still to come.
static func details_right(descriptor: WorldDescriptor, stats: WorldStats, on_play: Callable) -> CodexPage:
	var page := CodexPage.new()
	page.heading(DuskrootLocale.t("DETAILS_ENTRY"))
	page.pair(DuskrootLocale.t("DETAILS_CREATED"),WorldInfoText.date(descriptor.created_unix)).name = "DetailsCreated"
	page.pair(DuskrootLocale.t("DETAILS_LAST_PLAYED"),WorldInfoText.last_played(stats)).name = "DetailsLastPlayed"
	page.pair(DuskrootLocale.t("DETAILS_PLAY_TIME"),WorldInfoText.play_time(stats)).name = "DetailsPlayTime"
	page.rule()
	page.line(DuskrootLocale.t("DETAILS_TRACES"))
	for text: String in TRACE_LINES: page.line(runes(text),CodexPage.INK_DIM)
	page.line(DuskrootLocale.t("DETAILS_TRACES_NOTE"),CodexPage.INK_DIM)
	page.spacer()
	page.button(DuskrootLocale.t("WORLD_PLAY"),on_play).name = "DetailsPlay"
	return page

## A text in the codex's rune script (one rune per letter, as the cards do).
static func runes(text: String) -> String:
	var result := ""
	for index in range(text.length()):
		var code := text.unicode_at(index)
		result += " " if text[index]==" " else String.chr(RUNE_BASE+code%RUNE_COUNT)
	return result
