#!/usr/bin/env python3
"""
BLENDER 5.x ASSET GATE — Validateur & exportateur glTF/GLB bloquant (bpy).
Usage :
  blender --background <asset.blend> --python .studio/scripts/blender_asset_gate.py -- --type character --out dest.glb
  blender --background --python .studio/scripts/blender_asset_gate.py -- --type prop --glb res_asset.glb --check-only
"""

import argparse
import json
import sys
from pathlib import Path

import bpy


def parse_cli_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description="Studio Blender 5.x Asset QA Gate")
    parser.add_argument("--type", choices=["character", "prop"], required=True)
    parser.add_argument("--glb", default="", help="Optionnel : importer un .glb existant pour l'auditer")
    parser.add_argument("--out", default="", help="Chemin de sortie .glb si export demandé")
    parser.add_argument("--check-only", action="store_true", help="Valider sans réexporter")
    parser.add_argument("--config", default=".studio/studio_config.json", help="Chemin vers studio_config.json")
    return parser.parse_args(argv)


def main() -> int:
    args = parse_cli_args()
    cfg_path = Path(args.config)
    cfg = json.loads(cfg_path.read_text(encoding="utf-8")) if cfg_path.exists() else {}
    assets_cfg = cfg.get("assets_3d", {})
    max_tris = int(
        assets_cfg.get("max_tris_character", 60000)
        if args.type == "character"
        else assets_cfg.get("max_tris_prop", 16000)
    )
    pivot_tol = float(assets_cfg.get("pivot_tolerance_m", 0.22))
    uv_exempt_prefixes = tuple(assets_cfg.get("procedural_shader_uv_exempt_prefixes", ["Face_", "Mawa"]))

    if args.glb:
        for existing in list(bpy.data.objects):
            bpy.data.objects.remove(existing, do_unlink=True)
        glb_path = Path(args.glb).resolve()
        if not glb_path.exists():
            print(f"[FAIL][BLENDER-GATE] Fichier GLB introuvable : {glb_path}")
            return 1
        bpy.ops.import_scene.gltf(filepath=str(glb_path))

    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and not obj.name.startswith("Icosphere")]
    if not meshes:
        print("[FAIL][BLENDER-GATE] Aucun objet MESH détecté dans la scène.")
        return 1

    errors = []
    total_tris = 0
    min_z = 999999.0

    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        is_uv_exempt = obj.name.startswith(uv_exempt_prefixes)
        if len(mesh.uv_layers) == 0 and not is_uv_exempt:
            errors.append(f"Mesh '{obj.name}' ne possède aucune UV map.")
        for v in mesh.vertices:
            world_co = eval_obj.matrix_world @ v.co
            if world_co.z < min_z:
                min_z = world_co.z
        eval_obj.to_mesh_clear()

    if total_tris > max_tris:
        errors.append(f"Budget triangles dépassé : {total_tris} tris > max {max_tris} ({args.type}).")

    if (min_z < -0.05 or min_z > pivot_tol) and args.type == "character":
        errors.append(f"Pivot sol invalide : min Z = {min_z:.4f} m (attendu dans [-0.05, +{pivot_tol:.3f}] m).")

    if errors:
        for err in errors:
            print(f"[FAIL][BLENDER-GATE] {err}")
        print(f"STATUS: FAIL ({len(errors)} erreur(s) géométrique(s))")
        return 1

    if args.out and not args.check_only:
        out_path = Path(args.out).resolve()
        out_path.parent.mkdir(parents=True, exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=str(out_path),
            export_format="GLB",
            export_apply=True,
            export_yup=True,
        )
        print(f"[OK][BLENDER-GATE] Exporté proprement : {out_path} ({total_tris} tris)")

    print(f"STATUS: PASS ({total_tris}/{max_tris} tris, min_ground={min_z:.4f} m)")
    return 0


if __name__ == "__main__":
    code = main()
    if code != 0:
        sys.exit(code)
