class_name WorldPages
extends RefCounted
## The codex pages of the world menu (A4.95, chapter Chronik): a new world,
## the details of a world, and a world that still needs its element. Builders
## only: the WorldMenu owns the flow and the drafts.

## Placeholder lines for a world's traces, in the rune script (filled from A7).
const TRACE_LINES := ["RISS GEFLECHT","DAEMMER WALD","URALT STEIN"]
const RUNE_BASE := 0xE000
const RUNE_COUNT := 8
## Planet texels on the new-world page: half the preview's own pixels, so
## the planet that flies off the page is the one shown on it.
const NEW_PLANET_PIXELS := 50
const SEED_LIMIT := 64

## Left page of a new world: name, seed (typed, or the rolled one) and the
## live planet of that seed. `on` holds the callbacks name_changed(text),
## seed_changed(text), roll(), back().
static func new_world_left(name_text: String, seed_text: String, hint: String, preview: PlanetPreview, on: Dictionary) -> CodexPage:
	var page := CodexPage.new()
	page.heading(DuskrootLocale.t("CODEX_CHRONICLE"))
	page.title(DuskrootLocale.t("NEW_WORLD_HEADING"))
	var name_field := page.captioned_field(DuskrootLocale.t("NEW_WORLD_NAME"),name_text,DuskrootLocale.t("NEW_WORLD_NAME_PLACEHOLDER"),WorldDescriptor.NAME_LIMIT)
	name_field.name = "WorldName"
	name_field.text_changed.connect(on.name_changed)
	# The die beside the seed rolls again.
	var dice := CodexPage.InkDice.new()
	dice.name = "RollSeed"
	dice.pressed.connect(on.roll)
	var seed_field := page.captioned_field(DuskrootLocale.t("NEW_WORLD_SEED_SHORT"),seed_text,DuskrootLocale.t("NEW_WORLD_SEED_PLACEHOLDER"),SEED_LIMIT,dice)
	seed_field.name = "WorldSeed"
	seed_field.text_changed.connect(on.seed_changed)
	var seed_hint := page.note(hint)
	seed_hint.name = "SeedHint"
	var planet := InkPlanet.new(NEW_PLANET_PIXELS,preview)
	planet.name = "NewPlanet"
	page.add(planet)
	page.spacer()
	page.button(DuskrootLocale.t("COMMON_BACK"),on.back,true).name = "NewWorldBack"
	page.remember_focus(name_field)
	return page

## Left page beside the element choice of a world that has none yet.
static func element_left(descriptor: WorldDescriptor, on_back: Callable) -> CodexPage:
	var page := CodexPage.new()
	page.heading(DuskrootLocale.t("CODEX_CHRONICLE"))
	page.title(descriptor.display_name)
	var planet := InkPlanet.new()
	page.add(planet)
	planet.show_world(descriptor)
	page.line(DuskrootLocale.t("ELEMENT_BODY"),CodexPage.INK_DIM)
	page.spacer()
	page.button(DuskrootLocale.t("COMMON_BACK"),on_back,true).name = "ElementBack"
	return page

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
