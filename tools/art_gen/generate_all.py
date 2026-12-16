"""Master deterministic Pillow asset generator for Ricochet Zero."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_heroes
import gen_enemies
import gen_town_buildings
import gen_town_env
import gen_arenas_bg


def main() -> None:
    gen_heroes.generate_all_heroes()
    gen_enemies.generate_all_enemies()
    gen_town_buildings.generate_all_buildings()
    gen_town_env.generate_all_town_envs()
    gen_arenas_bg.generate_all_arenas_and_bg()
    print("ALL RICOCHET ZERO PIXEL ART ASSETS GENERATED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
