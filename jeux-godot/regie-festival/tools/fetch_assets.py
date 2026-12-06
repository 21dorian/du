#!/usr/bin/env python3
"""Télécharge les modèles, textures et ciels libres (CC0, Poly Haven) utilisés par le jeu dans assets/."""
import json, os, sys, urllib.request
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
MODELS = ["wooden_picnic_table", "plastic_monobloc_chair_01", "street_lamp_01", "flood_lights", "concrete_road_barrier",
          "shrub_01", "shrub_02", "portable_generator", "metal_trash_can",
          "wooden_crate_01", "plastic_crate_01", "Barrel_01", "planter_box_01", "CoffeeCart_01", "outdoor_table_chair_set_01",
          "modular_street_seating", "wooden_barrels_01", "utility_box_01", "propane_tank", "grass_medium_01", "potted_plant_01"]
TEXTURES = ["grass_path_2", "sparse_grass", "asphalt_02", "gravel_floor", "rectangular_paving", "brown_planks_05",
            "metal_plate", "box_profile_metal_sheet", "brown_mud_02"]
HDRIS = ["kloofendal_48d_partly_cloudy_puresky"]
UA = {"User-Agent": "regie-festival-asset-fetch/1.0"}
def _open(url): return urllib.request.urlopen(urllib.request.Request(url, headers=UA))
def get(url, path):
    if os.path.exists(path): return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    print("  ", os.path.relpath(path, ROOT)); open(path, "wb").write(_open(url).read())
def files(asset): return json.load(_open("https://api.polyhaven.com/files/" + asset))
for m in MODELS:
    print("modèle", m); g = files(m)["gltf"]["1k"]["gltf"]; d = os.path.join(ROOT, "models", m)
    get(g["url"], os.path.join(d, m + ".gltf"))
    for rel, inc in g.get("include", {}).items(): get(inc["url"], os.path.join(d, rel))
for t in TEXTURES:
    print("texture", t); f = files(t); d = os.path.join(ROOT, "textures", t)
    for kind, key in [("Diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm"), ("Rough", "rough")]:
        if kind in f and "1k" in f[kind]:
            src = f[kind]["1k"].get("jpg") or f[kind]["1k"].get("png"); get(src["url"], os.path.join(d, key + "." + src["url"].rsplit(".", 1)[1]))
for h in HDRIS:
    print("ciel", h); f = files(h)["hdri"]["2k"]["hdr"]; get(f["url"], os.path.join(ROOT, "sky", h + ".hdr"))
print("terminé")
