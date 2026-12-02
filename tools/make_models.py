"""Генератор всех моделей (.glb). Запуск: python3 tools/make_models.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from meshkit import write_glb
from model_elf import build_elf, build_bow, build_arrow
from model_misc import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models"); os.makedirs(OUT, exist_ok=True)
def out(name, meshes, skel=None):
    n = write_glb(os.path.join(OUT, name + ".glb"), meshes, skel, name); print(f"{name:12s} {n:6d} tris")

if __name__ == "__main__":
    for old in os.listdir(OUT): os.remove(os.path.join(OUT, old))
    sk, m = build_elf(); out("elf", m, sk)
    out("bow", build_bow()); out("arrow", build_arrow())
    sk, m = build_wolf(); out("wolf", m, sk)
    sk, m = build_goblin(); out("goblin", m, sk); out("club", build_club())
    out("pine", build_pine()); out("oak", build_oak()); out("rock", build_rock()); out("grass", build_grass())
    for i in range(3): out(f"mountain{i+1}", build_mountain(10 + i * 7))
    out("flowers", build_flowers())
