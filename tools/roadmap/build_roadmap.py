#!/usr/bin/env python3
"""Duskroots roadmap builder (plan restructure, user decision 2026-09-30).

Documentation/roadmap/roadmap.json is the single source of the roadmap. This
script renders it into
  * Documentation/alpha-plan.md, the roadmap every session reads (generated:
    never edit it by hand);
  * the user's page on the Desktop (--desktop), an HTML page in which the
    user writes notes and saves them into the page itself; a rebuild keeps
    those notes.

Usage:
  python3 tools/roadmap/build_roadmap.py                 rewrite alpha-plan.md
  python3 tools/roadmap/build_roadmap.py --check         verify roadmap.json, alpha-plan.md and every link
  python3 tools/roadmap/build_roadmap.py --desktop [P]   also write the Desktop page (default below)
  python3 tools/roadmap/build_roadmap.py --notes [P]     print the user's notes from the Desktop page
"""
from datetime import datetime
from pathlib import Path
import base64
import hashlib
import html
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.parse

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'Documentation/roadmap/roadmap.json'
PLAN = ROOT / 'Documentation/alpha-plan.md'
TEMPLATE = Path(__file__).with_name('roadmap_template.html')
FONT_DISPLAY = ROOT / 'game/art/fonts/PixelifySans.ttf'
FONT_TEXT = ROOT / 'game/art/fonts/Rubik.ttf'
DESKTOP_PAGE = Path.home() / 'Desktop/Duskroot-Roadmap.html'
# Timestamped copies of the Desktop page as it was before each rebuild.
BACKUP_DIR = Path.home() / 'Desktop/Duskroot_Archive/roadmap'
BACKUPS_KEPT = 10
BUILD_STAMP_LENGTH = 12
SCHEMA = 1
NOTES_BLOCK = re.compile(r'<script type="application/json" id="duskroot-notes">(.*?)</script>', re.S)
# Phase and stage statuses in legend order.
STATUS_EN = {'done': 'done', 'active': 'in progress', 'next': 'next', 'planned': 'planned',
             'absorbed': 'absorbed into another phase'}
STATUS_DE = {'done': 'erledigt', 'active': 'läuft', 'next': 'als Nächstes', 'planned': 'geplant',
             'absorbed': 'aufgegangen'}
PHASE_LISTS = (('parts', 'Parts', 'Teile'), ('decisions', 'Decisions', 'Entscheidungen'),
               ('exit', 'Exit criteria', 'Exit-Kriterien'))
TEXT_KEYS = ('updated', 'title', 'subtitle', 'summary', 'core_loop')
LIST_GROUPS = ('stages', 'frame', 'phases', 'tracks', 'rules', 'sections', 'archive')
# Required keys per entry of each list; stages, phases and tracks also carry an id.
ITEM_KEYS = {'stages': ('id', 'name', 'when', 'status', 'text'),
             'phases': ('id', 'name', 'status', 'summary'),
             'tracks': ('id', 'name', 'status', 'queue'),
             'frame': ('topic', 'decision'),
             'sections': ('old', 'place'),
             'archive': ('label', 'path')}
ID_GROUPS = ('stages', 'phases', 'tracks')
TEXT_LISTS = ('parts', 'decisions', 'exit', 'open', 'queue')
OPTIONAL_TEXT = ('when', 'session', 'branch')
# Ids become HTML ids, CSS classes and note keys.
ID_PATTERN = re.compile(r'[A-Za-z0-9.-]+')
GENERAL_NOTE = 'general'


def load() -> dict:
    return json.loads(SOURCE.read_text(encoding='utf-8'))


def is_text_list(value) -> bool:
    return isinstance(value, list) and all(isinstance(entry, str) for entry in value)


def validate(data: dict) -> list:
    """Structural errors in roadmap.json; the renderers trust what passes."""
    errors = [] if data.get('schema') == SCHEMA else [f'schema must be {SCHEMA}']
    errors += [f'missing key: {key}' for key in TEXT_KEYS + LIST_GROUPS if key not in data]
    if errors:
        return errors
    errors += [f'{key} must be text' for key in TEXT_KEYS if not isinstance(data[key], str)]
    errors += [f'{key} must be a list' for key in LIST_GROUPS if not isinstance(data[key], list)]
    if errors:
        return errors
    if not is_text_list(data['rules']):
        errors.append('rules must be a list of text')
    for group, keys in ITEM_KEYS.items():
        seen = set()
        for index, item in enumerate(data[group]):
            where = f'{group}[{index}]'
            if not isinstance(item, dict):
                errors.append(f'{where} must be an object')
                continue
            errors += [f'{where}: missing {key}' for key in keys if key not in item]
            errors += [f'{where}: {key} must be a list of text' for key in TEXT_LISTS
                       if key in item and not is_text_list(item[key])]
            errors += [f'{where}: {key} must be text' for key in keys + OPTIONAL_TEXT
                       if key in item and key not in TEXT_LISTS and not isinstance(item[key], str)]
            links = item.get('links', [])
            if not isinstance(links, list) or not all(isinstance(link, dict) and 'label' in link and 'path' in link
                                                      for link in links):
                errors.append(f'{where}: links must be objects with label and path')
            if group not in ID_GROUPS:
                continue
            ident = str(item.get('id', ''))
            if not ID_PATTERN.fullmatch(ident):
                errors.append(f'{where}: id {ident!r} may only use letters, digits, dots and dashes')
            elif ident in seen:
                errors.append(f'{where}: duplicate id {ident!r}')
            seen.add(ident)
            if group != 'tracks' and item.get('status') not in STATUS_EN:
                errors.append(f'{where}: unknown status {item.get("status")!r}')
    return errors


def split_link(path: str) -> tuple:
    target, _, anchor = path.partition('#')
    return target, anchor


def slug(heading: str) -> str:
    """GitHub-style anchor of a markdown heading."""
    text = heading.strip().lower()
    text = re.sub(r'[^\w\- ]', '', text)
    return text.replace(' ', '-')


def anchors(path: Path) -> set:
    found = set()
    seen = {}
    fenced = False
    for line in path.read_text(encoding='utf-8').splitlines():
        if line.lstrip().startswith('```'):
            fenced = not fenced
            continue
        match = None if fenced else re.match(r'^#{1,6} (.+)$', line)
        if not match:
            continue
        base = slug(match.group(1))
        count = seen.get(base, 0)
        seen[base] = count + 1
        found.add(base if count == 0 else f'{base}-{count}')
    return found


def links_of(data: dict) -> list:
    result = []
    for group in ('phases', 'tracks'):
        for item in data[group]:
            result += item.get('links', [])
    result += data.get('archive', [])
    return result


def link_errors(data: dict) -> list:
    errors = []
    for link in links_of(data):
        target, anchor = split_link(link['path'])
        path = ROOT / target
        if not path.is_file():
            if not link.get('pending'):
                errors.append(f'missing file: {link["path"]}')
            continue
        if anchor and anchor not in anchors(path):
            errors.append(f'missing anchor: {link["path"]}')
    return errors


def phase_numbers(phases: list) -> list:
    """Running number of each phase; an absorbed phase has none (None)."""
    numbers = []
    count = 0
    for phase in phases:
        if phase['status'] == 'absorbed':
            numbers.append(None)
        else:
            count += 1
            numbers.append(count)
    return numbers


def cell(text: str) -> str:
    """Text safe inside a markdown table cell."""
    return text.replace('|', '\\|')


def md_link(link: dict) -> str:
    target, anchor = split_link(link['path'])
    if link.get('pending') and not (ROOT / target).is_file():
        return f'{link["label"]}: `{target}` (not merged yet)'
    relative = os.path.relpath(ROOT / target, PLAN.parent).replace(os.sep, '/')
    return f'[{link["label"]}]({relative}{"#" + anchor if anchor else ""})'


def render_markdown(data: dict) -> str:
    out = [f'# {data["title"]}', '',
           '> Generated from `Documentation/roadmap/roadmap.json` by `tools/roadmap/build_roadmap.py`;',
           f'> do not edit this file by hand. Updated {data["updated"]}.', '',
           data['summary'], '', '## Where things stand', '']
    for stage in data['stages']:
        out.append(f'- **{stage["name"]}** ({stage["when"]}): {stage["text"]}')
    out += ['', '## Frame', '', '| Topic | Decision |', '|---|---|']
    out += [f'| {cell(row["topic"])} | {cell(row["decision"])} |' for row in data['frame']]
    out += ['', '## Core loop', '', data['core_loop'], '', '## Phases', '',
            'In order; the IDs stay (user 2026-09-30).', '',
            '| # | ID | Phase | Status | When |', '|---|---|---|---|---|']
    for phase, number in zip(data['phases'], phase_numbers(data['phases'])):
        out.append(f'| {number or "–"} | {phase["id"]} | {cell(phase["name"])} | {STATUS_EN[phase["status"]]} '
                   f'| {cell(phase.get("when", ""))} |')
    for phase in data['phases']:
        out += ['', f'### {phase["id"]} {phase["name"]} ({STATUS_EN[phase["status"]]})', '', phase['summary']]
        where = [f'{label}: `{phase[key]}`' for key, label in (('session', 'Session'), ('branch', 'Branch')) if phase.get(key)]
        if where:
            out += ['', '; '.join(where) + '.']
        for key, label, _ in PHASE_LISTS:
            if phase.get(key):
                out += ['', f'{label}:', ''] + [f'- {entry}' for entry in phase[key]]
        if phase.get('open'):
            out += ['', 'Open questions (ask the user):', ''] + [f'- {entry}' for entry in phase['open']]
        if phase.get('links'):
            out += ['', 'See: ' + '; '.join(md_link(link) for link in phase['links']) + '.']
    out += ['', '## Tracks', '', 'Parallel work outside the phases, each in its own lane.']
    for track in data['tracks']:
        out += ['', f'### {track["name"]}', '']
        if track.get('session'):
            out += [f'Session: {track["session"]}.', '']
        out += [f'Status: {track["status"]}', '', 'Queue:', ''] + [f'- {entry}' for entry in track['queue']]
        if track.get('links'):
            out += ['', 'See: ' + '; '.join(md_link(link) for link in track['links']) + '.']
    out += ['', '## Rules', ''] + [f'- {rule}' for rule in data['rules']]
    out += ['', '## Where the former sections went', '',
            'Code comments and older documents cite "alpha-plan §N"; the plan files keep',
            'those section numbers.', '', '| Former section | Now |', '|---|---|']
    out += [f'| {cell(row["old"])} | {cell(row["place"])} |' for row in data['sections']]
    out += ['', '## Archive', ''] + [f'- {md_link(link)}' for link in data['archive']]
    return '\n'.join(out) + '\n'


def inline(text: str) -> str:
    """Escape for HTML and turn `code` spans into <code>."""
    return re.sub(r'`([^`]+)`', r'<code>\1</code>', html.escape(text, quote=False))


def attr(value: str) -> str:
    """Escape for an HTML attribute value."""
    return html.escape(value, quote=True)


def repo_root_for_links() -> Path:
    """The main checkout (worktrees share its .git): links on the Desktop page
    must not point into a temporary worktree."""
    try:
        common = subprocess.run(['git', 'rev-parse', '--git-common-dir'], cwd=ROOT,
                                capture_output=True, text=True, check=True).stdout.strip()
        return (ROOT / common).resolve().parent
    except (OSError, subprocess.CalledProcessError):
        return ROOT


def html_link(link: dict, base: Path) -> str:
    target, anchor = split_link(link['path'])
    if link.get('pending') and not (ROOT / target).is_file():
        return f'<span class="link pending">{inline(link["label"])}</span>'
    url = 'file://' + urllib.parse.quote(str(base / target)) + ('#' + urllib.parse.quote(anchor) if anchor else '')
    return f'<a class="link" href="{attr(url)}">{inline(link["label"])}</a>'


def note_keys(data: dict) -> set:
    """Every note field the page renders for this roadmap."""
    keys = {GENERAL_NOTE}
    for group, prefix in (('stages', 'stage:'), ('phases', 'phase:'), ('tracks', 'track:')):
        keys |= {prefix + item['id'] for item in data[group]}
    return keys


def orphan_notes(data: dict, payload: dict) -> list:
    """Saved notes whose stage, phase or track no longer exists."""
    return sorted(set(payload.get('notes', {})) - note_keys(data))


def note_box(key: str, label: str) -> str:
    """A collapsed note field; the page opens it when it holds a note."""
    return (f'<details class="note"><summary>{html.escape(label)}</summary>'
            f'<textarea data-note="{attr(key)}" rows="3" aria-label="{attr(label)}" placeholder="Eigene Notiz …"></textarea></details>')


def build_stamp() -> str:
    """Changes with the roadmap, the page template or this renderer; a tab
    opened before a rebuild refuses to save over the newer page."""
    digest = hashlib.sha256()
    for path in (SOURCE, TEMPLATE, Path(__file__)):
        digest.update(path.read_bytes())
    return digest.hexdigest()[:BUILD_STAMP_LENGTH]


def render_html(data: dict, notes: dict) -> str:
    base = repo_root_for_links()
    stages = []
    for stage in data['stages']:
        stages.append(
            f'<li class="stage s-{stage["status"]} st-{stage["id"]}"><span class="node" aria-hidden="true"></span>'
            f'<div class="card px"><h3>{inline(stage["name"])}</h3><p class="when">{inline(stage["when"])}</p>'
            f'<p>{inline(stage["text"])}</p>{note_box("stage:" + stage["id"], "Notiz")}</div></li>')
    phases = []
    for phase, number in zip(data['phases'], phase_numbers(data['phases'])):
        status = phase['status']
        meta = [inline(phase.get('when', ''))]
        meta += [f'{label} <code>{html.escape(phase[key])}</code>' for key, label in
                 (('session', 'Session'), ('branch', 'Branch')) if phase.get(key)]
        blocks = []
        for key, _, label in PHASE_LISTS:
            if phase.get(key):
                is_open = status in ('active', 'next') and key != 'decisions'
                blocks.append(f'<details{" open" if is_open else ""} data-open="{int(is_open)}">'
                              f'<summary>{label}</summary><ul>'
                              + ''.join(f'<li>{inline(entry)}</li>' for entry in phase[key]) + '</ul></details>')
        if phase.get('open'):
            blocks.append('<div class="open"><h4>Offene Fragen</h4><ul>'
                          + ''.join(f'<li>{inline(entry)}</li>' for entry in phase['open']) + '</ul></div>')
        if phase.get('links'):
            blocks.append('<p class="links">' + ' '.join(html_link(link, base) for link in phase['links']) + '</p>')
        order = f'{number:02d}' if number else '–'
        phases.append(
            f'<li class="phase s-{status}" id="p-{phase["id"]}">'
            f'<span class="node" aria-hidden="true"></span><article class="card">'
            f'<header><span class="order">{order}</span><span class="pid">{html.escape(phase["id"])}</span>'
            f'<h3>{inline(phase["name"])}</h3><span class="chip">{STATUS_DE[status]}</span></header>'
            f'<p class="meta">{" · ".join(part for part in meta if part)}</p>'
            f'<p class="summary">{inline(phase["summary"])}</p>{"".join(blocks)}'
            f'{note_box("phase:" + phase["id"], "Notiz")}</article></li>')
    tracks = []
    for track in data['tracks']:
        queue = ''.join(f'<li>{inline(entry)}</li>' for entry in track['queue'])
        links = (' '.join(html_link(link, base) for link in track['links'])) if track.get('links') else ''
        session = f'<p class="meta">Session: {inline(track["session"])}</p>' if track.get('session') else ''
        tracks.append(
            f'<li class="lane t-{track["id"]}"><div class="lane-head"><h3>{inline(track["name"])}</h3>{session}</div>'
            f'<div class="lane-body"><p class="status">{inline(track["status"])}</p><ol class="queue">{queue}</ol>'
            f'{"<p class=links>" + links + "</p>" if links else ""}{note_box("track:" + track["id"], "Notiz")}</div></li>')
    orphans = ''.join(f'<label class="note"><span>{html.escape(key)}</span>'
                      f'<textarea data-note="{attr(key)}" rows="4" placeholder="Eigene Notiz …"></textarea></label>'
                      for key in orphan_notes(data, notes))
    if orphans:
        orphans = ('<div class="orphans"><h3>Notizen ohne Platz</h3><p class="lead">Die Stufe, Phase oder Bahn dieser '
                   'Notizen gibt es nicht mehr. Übertrage, was noch gilt, und leere dann das Feld; beim nächsten '
                   'Speichern ist die Notiz weg.</p>' + orphans + '</div>')
    legend = ''.join(f'<span class="s-{status}">{label}</span>' for status, label in STATUS_DE.items())
    frame = ''.join(f'<tr><th scope="row">{inline(row["topic"])}</th><td>{inline(row["decision"])}</td></tr>'
                    for row in data['frame'])
    rules = ''.join(f'<li>{inline(rule)}</li>' for rule in data['rules'])
    sections = ''.join(f'<tr><td>{inline(row["old"])}</td><td>{inline(row["place"])}</td></tr>' for row in data['sections'])
    archive = ' '.join(html_link(link, base) for link in data['archive'])
    plan_url = 'file://' + urllib.parse.quote(str(base / 'Documentation/alpha-plan.md'))
    fonts = ('@font-face{font-family:"Pixelify Sans";src:url(data:font/ttf;base64,%s) format("truetype");font-display:block}'
             '@font-face{font-family:"Rubik";src:url(data:font/ttf;base64,%s) format("truetype");font-weight:300 900;font-display:block}'
             % (base64.b64encode(FONT_DISPLAY.read_bytes()).decode(), base64.b64encode(FONT_TEXT.read_bytes()).decode()))
    notes_json = json.dumps(notes, ensure_ascii=False, sort_keys=True).replace('<', '\\u003c')
    page = TEMPLATE.read_text(encoding='utf-8')
    for marker, value in (('FONTS', fonts), ('BUILD', build_stamp()), ('SUBTITLE', inline(data['subtitle'])),
                          ('UPDATED', html.escape(data['updated'])), ('PLAN_URL', attr(plan_url)), ('LEGEND', legend),
                          ('STAGES', ''.join(stages)), ('PHASES', ''.join(phases)), ('TRACKS', ''.join(tracks)),
                          ('FRAME', frame), ('CORE_LOOP', inline(data['core_loop'])), ('RULES', rules),
                          ('SECTIONS', sections), ('ARCHIVE', archive), ('ORPHANS', orphans), ('NOTES', notes_json)):
        page = page.replace('<!--@' + marker + '@-->', value).replace('/*@' + marker + '@*/', value)
    return page


def read_notes(page: Path) -> dict:
    if not page.is_file():
        return {}
    match = NOTES_BLOCK.search(page.read_text(encoding='utf-8'))
    if not match or not match.group(1).strip():
        return {}
    return json.loads(match.group(1))


def back_up(page: Path) -> None:
    """A timestamped copy of the page before the rebuild; the newest few stay."""
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy2(page, BACKUP_DIR / f'Duskroot-Roadmap.{datetime.now():%Y-%m-%d_%H%M%S}.html')
    for old in sorted(BACKUP_DIR.glob('Duskroot-Roadmap.2*.html'))[:-BACKUPS_KEPT]:
        old.unlink()


def write_desktop(data: dict, page: Path) -> None:
    notes = read_notes(page)
    if page.is_file() and page.resolve() == DESKTOP_PAGE.resolve():
        back_up(page)
    page.write_text(render_html(data, notes), encoding='utf-8')
    print(f'Desktop page written: {page} ({len(notes.get("notes", {}))} notes kept)')
    orphans = orphan_notes(data, notes)
    if orphans:
        print(f'Notes without a place, shown under "Notizen ohne Platz": {", ".join(orphans)}')


def print_notes(page: Path) -> None:
    payload = read_notes(page)
    notes = payload.get('notes', {})
    if not notes:
        print(f'No notes in {page}.')
        return
    print(f'Notes in {page} (saved {payload.get("saved", "?")}):')
    for key in sorted(notes):
        print(f'\n[{key}]\n{notes[key].strip()}')


def main(argv: list) -> int:
    if '--notes' in argv:
        index = argv.index('--notes')
        print_notes(Path(argv[index + 1]).expanduser() if len(argv) > index + 1 else DESKTOP_PAGE)
        return 0
    data = load()
    errors = validate(data) or link_errors(data)
    if errors:
        print('ROADMAP FAILED:\n' + '\n'.join(errors))
        return 1
    rendered = render_markdown(data)
    if '--check' in argv:
        if not PLAN.is_file() or PLAN.read_text(encoding='utf-8') != rendered:
            print('ROADMAP: Documentation/alpha-plan.md is out of date; run python3 tools/roadmap/build_roadmap.py')
            return 1
        print(f'ROADMAP: alpha-plan.md current, {len(links_of(data))} links resolve')
        return 0
    PLAN.write_text(rendered, encoding='utf-8')
    print(f'Written: {PLAN.relative_to(ROOT)}')
    if '--desktop' in argv:
        index = argv.index('--desktop')
        target = argv[index + 1] if len(argv) > index + 1 and not argv[index + 1].startswith('--') else None
        write_desktop(data, Path(target).expanduser() if target else DESKTOP_PAGE)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
