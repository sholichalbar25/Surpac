"""Hitung jarak setiap string dari file STR/DXF Surpac, lalu export ke CSV atau Excel.

Contoh:
  python hitung_jarak.py folder_dxf file.str -o hasil.xlsx
  python hitung_jarak.py file.str -o hasil.csv
"""
import argparse
import csv
import math
import sys
from pathlib import Path

HEADER = ["File", "String", "Segmen", "Jumlah Titik", "Jarak 2D (m)", "Jarak 3D (m)"]


def baca_str(path, lompatan):
    """Hasil: daftar (nomor string, titik). Kolom STR adalah string, Y, X, Z."""
    baris = []
    for no, teks in enumerate(path.read_text(encoding="utf-8-sig", errors="replace").splitlines(), 1):
        if not teks.strip():
            continue
        kolom = [k.strip() for k in teks.split(",")]
        if kolom[0] == "0":
            baris.append(None)
            continue
        try:
            nomor = int(kolom[0])
            y, x, z = map(float, kolom[1:4])
            if not all(map(math.isfinite, (x, y, z))):
                raise ValueError
        except ValueError:
            if no == 1:
                continue  # baris judul STR Surpac
            raise ValueError(f"{path.name} baris {no} tidak terbaca: {teks!r}") from None
        baris.append((nomor, (x, y, z)))

    while baris and baris[0] is None:
        baris.pop(0)
    while baris and baris[-1] is None:
        baris.pop()
    ada_pemisah = None in baris

    segmen, sebelumnya = [], None
    for b in baris:
        if b is not None:
            nomor, titik = b
            baru = sebelumnya is None or sebelumnya[0] != nomor
            # shortcut: tanpa baris pemisah, batas segmen ditebak dari lompatan; export STR dengan baris 0 jika tebakan salah
            if not baru and not ada_pemisah:
                baru = math.dist(sebelumnya[1][:2], titik[:2]) > lompatan
            if baru:
                segmen.append((nomor, []))
            segmen[-1][1].append(titik)
        sebelumnya = b
    return segmen


def baca_dxf(path):
    """Hasil: daftar (nama layer, titik) dari POLYLINE, LWPOLYLINE, dan LINE."""
    isi = path.read_text(encoding="utf-8", errors="replace").splitlines()
    if isi and isi[0].startswith("AutoCAD Binary DXF"):
        raise ValueError(f"{path.name}: DXF biner tidak didukung, simpan sebagai DXF ASCII")

    entitas, di_entities = [], False
    for kode, nilai in zip(isi[::2], isi[1::2]):
        try:
            kode = int(kode)
        except ValueError:
            raise ValueError(f"{path.name}: bukan DXF ASCII yang valid") from None
        nilai = nilai.strip()
        if kode == 2 and entitas and entitas[-1][0] == "SECTION":
            di_entities = nilai == "ENTITIES"
        if kode == 0:
            if nilai == "ENDSEC":
                di_entities = False
            entitas.append((nilai, [], di_entities))
        elif entitas:
            entitas[-1][1].append((kode, nilai))

    segmen, dilewati, polyline = [], set(), None
    for jenis, data, dipakai in entitas:
        if not dipakai or jenis == "SEQEND":
            continue
        d = dict(data)
        layer, flag = d.get(8, ""), int(d.get(70, 0))
        layer = int(layer) if layer.isdigit() else layer
        xyz = lambda a: tuple(float(d.get(a + i, 0)) for i in (0, 10, 20))
        if jenis == "VERTEX":
            if polyline is not None:
                polyline[1].append(xyz(10))
        elif jenis == "POLYLINE":
            if flag & (16 | 64):  # mesh, bukan garis
                polyline = None
                dilewati.add("MESH")
            else:
                polyline = (layer, [], flag & 1)
                segmen.append(polyline)
        elif jenis == "LWPOLYLINE":
            xs = [float(n) for k, n in data if k == 10]
            ys = [float(n) for k, n in data if k == 20]
            z = float(d.get(38, 0))
            segmen.append((layer, [(x, y, z) for x, y in zip(xs, ys)], flag & 1))
        elif jenis == "LINE":
            segmen.append((layer, [xyz(10), xyz(11)], 0))
        else:
            dilewati.add(jenis)
        # shortcut: busur (bulge) dihitung sebagai garis lurus, tambah rumus busur jika DXF memakainya
        if any(k == 42 and float(n) for k, n in data):
            print(f"PERINGATAN {path.name}: ada busur, jaraknya dihitung sebagai garis lurus", file=sys.stderr)
    if dilewati:
        print(f"PERINGATAN {path.name}: entitas dilewati: {', '.join(sorted(dilewati))}", file=sys.stderr)
    return [(layer, titik + titik[:1] if tertutup else titik) for layer, titik, tertutup in segmen]


def panjang(titik, dimensi):
    return sum(math.dist(a[:dimensi], b[:dimensi]) for a, b in zip(titik, titik[1:]))


def hitung(path, lompatan):
    segmen = baca_str(path, lompatan) if path.suffix.lower() == ".str" else baca_dxf(path)
    if not segmen:
        print(f"PERINGATAN {path.name}: tidak ada string", file=sys.stderr)
    urutan, hasil = {}, []
    for nama, titik in segmen:
        urutan[nama] = urutan.get(nama, 0) + 1
        hasil.append([path.name, nama, urutan[nama], len(titik),
                      round(panjang(titik, 2), 3), round(panjang(titik, 3), 3)])
    return hasil


def simpan(baris, output):
    if output.suffix.lower() == ".csv":
        with output.open("w", newline="", encoding="utf-8-sig") as f:
            csv.writer(f).writerows([HEADER, *baris])
        return
    from openpyxl import Workbook
    from openpyxl.styles import Font

    wb = Workbook()
    ws = wb.active
    ws.title = "Jarak String"
    for b in [HEADER, *baris]:
        ws.append(b)
    for sel in ws[1]:
        sel.font = Font(bold=True)
    for kolom, lebar in zip("ABCDEF", (36, 12, 10, 14, 14, 14)):
        ws.column_dimensions[kolom].width = lebar
    for baris_sel in ws.iter_rows(min_row=2, min_col=5, max_col=6):
        for sel in baris_sel:
            sel.number_format = "#,##0.000"
    ws.freeze_panes = "A2"
    wb.save(output)


def main():
    p = argparse.ArgumentParser(description="Hitung jarak setiap string dari file STR/DXF Surpac.")
    p.add_argument("input", nargs="+", type=Path, help="file .str/.dxf atau folder")
    p.add_argument("-o", "--output", type=Path, default=Path("hasil_jarak.xlsx"), help="file .xlsx atau .csv")
    p.add_argument("--lompatan", type=float, default=60,
                   help="batas lompatan (m) untuk memisah segmen STR tanpa baris pemisah (bawaan 60)")
    a = p.parse_args()
    if a.output.suffix.lower() not in (".csv", ".xlsx"):
        p.error("output harus .csv atau .xlsx")

    files = []
    for i in a.input:
        if i.is_dir():
            files += sorted(f for f in i.iterdir() if f.suffix.lower() in (".str", ".dxf"))
        elif i.suffix.lower() in (".str", ".dxf"):
            files.append(i)
        else:
            p.error(f"bukan folder atau file .str/.dxf: {i}")
    if not files:
        p.error("tidak ada file .str atau .dxf")

    try:
        baris = [b for f in files for b in hitung(f, a.lompatan)]
        simpan(baris, a.output)
    except PermissionError as e:
        sys.exit(f"GAGAL: {e.filename} tidak bisa diakses. Tutup dulu file itu jika terbuka di Excel.")
    except (OSError, ValueError) as e:
        sys.exit(f"GAGAL: {e}")

    for b in baris:
        print(f"{b[0]}  string {b[1]}  segmen {b[2]}  {b[3]} titik  2D {b[4]:.3f} m  3D {b[5]:.3f} m")
    print(f"Tersimpan: {a.output.resolve()}")


if __name__ == "__main__":
    main()
