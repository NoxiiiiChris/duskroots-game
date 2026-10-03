"""Gaiathyr's authored clips by name (pure Python): the pose function of time of every timeline.py clip."""
from __future__ import annotations

import clips_combat
import clips_move

CLIPS = {**clips_move.CLIPS, **clips_combat.CLIPS}
TRAVEL = clips_move.TRAVEL      # authored clips in which the game moves the body: name -> its travel per pose
