"""Lattice's typeface for the Python tools.

The one place the tools name the font files, as Media.font does for the
addon (Core/Media.lua). Weights: Light, Regular, Medium, SemiBold, Bold.
"""

import os

FONTS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Media", "Fonts")
FAMILY = "MimirSans"


def path(weight):
    """The file for a weight, e.g. path("SemiBold")."""
    return os.path.join(FONTS, f"{FAMILY}-{weight}.ttf")
