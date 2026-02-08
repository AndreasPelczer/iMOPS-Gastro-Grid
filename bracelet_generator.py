"""
NASA Fidget Bracelet Generator
140mm Umfang, 25mm breit, engmaschig
Erzeugt eine STL-Datei mit ineinandergreifenden Kettengliedern.
"""

import numpy as np
from stl import mesh
import math

# === Parameter ===
UMFANG_MM = 140.0
BREITE_MM = 25.0
RING_DICKE = 1.2          # Materialstaerke eines Rings
RING_BREITE = 4.0          # Breite eines einzelnen Rings
RING_LAENGE = 6.0          # Laenge (Ausdehnung) eines Rings
SPALT = 0.4                # Druckspalt zwischen Ringen
REIHEN = int(BREITE_MM / (RING_BREITE + SPALT))
RADIUS = UMFANG_MM / (2 * math.pi)

def create_torus_segment(R, r, n_major=24, n_minor=8):
    """Erzeugt einen Torus (Donut-Ring) als Mesh-Vertices + Faces."""
    vertices = []
    for i in range(n_major):
        theta = 2 * math.pi * i / n_major
        for j in range(n_minor):
            phi = 2 * math.pi * j / n_minor
            x = (R + r * math.cos(phi)) * math.cos(theta)
            y = (R + r * math.cos(phi)) * math.sin(theta)
            z = r * math.sin(phi)
            vertices.append([x, y, z])

    faces = []
    for i in range(n_major):
        for j in range(n_minor):
            i_next = (i + 1) % n_major
            j_next = (j + 1) % n_minor
            v0 = i * n_minor + j
            v1 = i_next * n_minor + j
            v2 = i_next * n_minor + j_next
            v3 = i * n_minor + j_next
            faces.append([v0, v1, v2])
            faces.append([v0, v2, v3])

    return np.array(vertices), np.array(faces)


def create_link(R_link=2.5, r_wire=0.6, n_major=24, n_minor=8):
    """Erstellt ein einzelnes Kettenglied (abgerundetes Rechteck aus 2 Halbkreisen + 2 Stangen)."""
    verts, faces = create_torus_segment(R_link, r_wire, n_major, n_minor)
    # Ovales Glied: Strecke in X-Richtung
    stretched = verts.copy()
    stretch = RING_LAENGE / 2.0
    mask_pos = stretched[:, 0] > 0
    mask_neg = stretched[:, 0] < 0
    stretched[mask_pos, 0] += stretch
    stretched[mask_neg, 0] -= stretch
    return stretched, faces


def build_chain_bracelet():
    """Baut das komplette Armband aus ineinandergreifenden Kettengliedern."""
    link_verts, link_faces = create_link(
        R_link=RING_BREITE / 2.0,
        r_wire=RING_DICKE / 2.0,
        n_major=20,
        n_minor=8
    )

    # Berechne Anzahl Glieder pro Ring
    glied_laenge = RING_LAENGE + RING_BREITE + SPALT
    glieder_pro_ring = max(int(UMFANG_MM / glied_laenge), 12)
    winkel_pro_glied = 2 * math.pi / glieder_pro_ring

    all_meshes = []

    for reihe in range(REIHEN):
        offset_z = reihe * (RING_BREITE + SPALT)
        is_offset_row = reihe % 2 == 1
        phase = winkel_pro_glied / 2 if is_offset_row else 0

        for g in range(glieder_pro_ring):
            winkel = g * winkel_pro_glied + phase

            # Rotation: Glieder abwechselnd um 90 Grad drehen (Verkettung)
            is_rotated = (g + reihe) % 2 == 0

            v = link_verts.copy()

            # Rotation um Z fuer Verkettung
            if is_rotated:
                rot90 = np.array([
                    [0, -1, 0],
                    [1, 0, 0],
                    [0, 0, 1]
                ], dtype=float)
                v = v @ rot90.T

            # Position auf dem Kreis
            x = RADIUS * math.cos(winkel)
            y = RADIUS * math.sin(winkel)

            # Rotation zur Tangente des Kreises
            rot_angle = winkel + math.pi / 2
            rot_mat = np.array([
                [math.cos(rot_angle), -math.sin(rot_angle), 0],
                [math.sin(rot_angle), math.cos(rot_angle), 0],
                [0, 0, 1]
            ], dtype=float)
            v = v @ rot_mat.T

            # Translation
            v[:, 0] += x
            v[:, 1] += y
            v[:, 2] += offset_z

            # Mesh erstellen
            link_mesh = mesh.Mesh(np.zeros(link_faces.shape[0], dtype=mesh.Mesh.dtype))
            for i, f in enumerate(link_faces):
                for j in range(3):
                    link_mesh.vectors[i][j] = v[f[j]]

            all_meshes.append(link_mesh)

    # Alle Meshes kombinieren
    combined = mesh.Mesh(np.concatenate([m.data for m in all_meshes]))
    return combined


if __name__ == "__main__":
    print(f"NASA Fidget Bracelet Generator")
    print(f"  Umfang: {UMFANG_MM}mm, Breite: {BREITE_MM}mm")
    print(f"  Radius: {RADIUS:.1f}mm")
    print(f"  Reihen: {REIHEN}")
    print(f"Generiere...")

    bracelet = build_chain_bracelet()
    output_path = "/home/user/iMOPS-Gastro-Grid/nasa_fidget_bracelet_140x25.stl"
    bracelet.save(output_path)
    print(f"Fertig! Gespeichert: {output_path}")
    print(f"  Dreiecke: {len(bracelet.data)}")
