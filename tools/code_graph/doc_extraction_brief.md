# Document extraction brief (code graph, document layer)

You extract what Duskroot's project documents state into a small, checkable
graph fragment. `tools/code_graph/build.py --docs-import` validates your file
and rejects a document whose entry breaks the schema below, so follow it exactly.

## Input

Your task names one plan file, `graphify-out/doc_staging/chunk_NN.todo.json`:

- `documents`: the documents to read (paths relative to the repository root).
  Read each one completely. Read nothing else except `known_classes`.
- `known_classes`: a text file with every GDScript class name of the game.
- `result_path`: the absolute path of the one file you write.

## Output

Write one JSON file to `result_path` with the Write tool, nothing else:

```json
{"documents": [
  {"source": "Documentation/plan/depth.md",
   "summary": "One sentence: what this document is for.",
   "nodes": [
     {"label": "Dig limit -16 m", "kind": "rule", "line": 42,
      "note": "Terrain cannot be dug below -16 m (user decision 2026-09-30)."}
   ],
   "edges": [
     {"from": "Dig limit -16 m", "to": "Phase A4.8", "relation": "part_of",
      "confidence": "EXTRACTED", "line": 42}
   ]}
]}
```

One entry per document of your chunk, `source` copied verbatim from the plan.

### Nodes

A node is a named thing the document is about. `kind` is one of:

| kind | use for |
|---|---|
| `decision` | a choice that was made, usually dated ("user decision 2026-09-30") |
| `rule` | a binding constraint or standard ("never overwrite approved assets") |
| `phase` | a roadmap phase or work package |
| `system` | a part of the game or its code (terrain streaming, rift tool, save system) |
| `feature` | a player-facing capability (sitting, swimming, undo) |
| `entity` | a character, creature, Ancient, biome, item, UI screen |
| `tool` | a pipeline, script or external tool (Blender pixel pipeline, Graphify) |
| `asset` | an art, audio or data asset or asset family |
| `open_question` | something the document marks as undecided |

- `label`: the canonical name, at most 120 characters. The label is the node's
  identity across all documents: the same thing must get the same label in
  every document. So use the name the project uses, not a paraphrase:
  - phases as `Phase A4.8` (id only, no title);
  - code by its exact class name from `known_classes` (`TerrainEdits`), with
    kind `system`; such a node only links the document to the class, its note
    is not kept, so state what the document says about the class in a
    decision or rule node with an edge to it;
  - characters, creatures and Ancients by their proper name (`Rifthollow`,
    `Moosling`, `Sylvaroth`);
  - decisions and rules as a short statement of their content
    (`No screen filter until rebuilt as post-processing`), not "Decision 3".
- `line`: the 1-based line in the document where the thing is stated.
- `note`: at most 300 characters, the fact in the document's own terms, with
  its date if one is given. Optional for self-explanatory labels.

Extract what stays true and matters for someone changing the game: decisions,
rules, how systems depend on each other, what belongs to which phase, open
questions. Skip changelog detail, file listings, command output, hashes, and
anything the document marks as superseded or historical. Aim for 5 to 30 nodes
per document depending on its length; a short status page may have 3.

A document that declares itself archived, legacy or a retained reference of a
retired pipeline (PixelLab, Asset Lab, Sprite-Fusion, the 2D part-based
animation pipeline, the `duskroot_default` player) gets an entry with its
summary and **no nodes and no edges**; name it under UNCERTAINTIES. The same
goes for single sections marked that way inside a current document.

### Edges

- `from`, `to`: a node label of this document, or a label you expect another
  document to define (it is dropped if none does), or one of these prefixes:
  - `class:TerrainEdits` — a GDScript class from `known_classes`;
  - `code:game/scripts/world/terrain_edits.gd` — any repository file path;
  - `doc:Documentation/plan/depth.md` — another document.
- `relation`, one of:
  - `part_of` — belongs to a phase, system or larger thing;
  - `requires` — cannot work or be built without the target;
  - `supersedes` — replaces an older decision, rule or system;
  - `rationale_for` — the reason behind the target;
  - `implements` — code or a tool that realises the target;
  - `references` — points to it, nothing stronger;
  - `conceptually_related_to` — related, no direction.
- `confidence`: `EXTRACTED` when the document says it, `INFERRED` when it
  follows from what the document says. Do not add edges you cannot justify
  from the text.
- `line`: the line that supports the edge.

Link statements to code wherever the document names code: a decision about
terrain editing should have an edge to `class:TerrainEdits` or to the script
path it names.

## Rules

- Only what the documents say. No outside knowledge, no guesses about code.
- Do not edit any file other than `result_path`. No git commands.
- Work in few steps, every extra step re-reads everything you loaded: read the
  plan, then all documents and `known_classes` in one batch of parallel Read
  calls, then write the result once. Write no helper scripts.
- The file must be valid JSON. Before you finish, read it back once and check
  that every edge endpoint without a prefix is a node label in some entry.
- Return: the number of documents, nodes and edges written, and a list of
  UNCERTAINTIES (documents that were unclear, contradictory or mostly
  historical). If anything is ambiguous, report it there instead of guessing.
