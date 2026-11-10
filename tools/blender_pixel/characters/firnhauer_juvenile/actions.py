"""The Firnhauer juvenile keys nothing of its own: its master is the adult's, with the adult's Actions (from_adult.py).

What the pipeline asks a character's actions.py after the master is built is therefore the adult's answer:
creature_motion.py reads the body's way per pose in master metres (`travel`), which the export turns into game
metres at the juvenile's own size (creature_gait.game_per_master with its profile).
"""
from __future__ import annotations

import importlib.util
from pathlib import Path

ADULT = Path(__file__).resolve().parents[1] / "firnhauer" / "actions.py"
_spec = importlib.util.spec_from_file_location("firnhauer_actions", ADULT)
_adult = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_adult)

travel = _adult.travel
