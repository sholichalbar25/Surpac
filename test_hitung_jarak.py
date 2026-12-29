"""Jalankan: python test_hitung_jarak.py"""
import tempfile
from pathlib import Path

from hitung_jarak import hitung


def cek(nama, isi, harapan):
    with tempfile.TemporaryDirectory() as d:
        f = Path(d) / nama
        f.write_text(isi)
        assert [b[1:] for b in hitung(f, 60)] == harapan, hitung(f, 60)


def dxf(*pasangan):
    semua = [(0, "SECTION"), (2, "ENTITIES"), *pasangan, (0, "ENDSEC"), (0, "EOF")]
    return "\n".join(f"{k}\n{v}" for k, v in semua)


# Tanpa pemisah: segmen dipisah oleh lompatan dan pergantian nomor string
cek("a.str", "1,0,0,0\n1,3,4,12\n1,500,0,0\n1,510,0,0\n2,510,0,0\n2,520,0,0\n",
    [[1, 1, 2, 5.0, 13.0], [1, 2, 2, 10.0, 10.0], [2, 1, 2, 10.0, 10.0]])
# Dengan judul dan pemisah: lompatan jauh tetap satu segmen
cek("b.str", "tes,29-Dec-26,,\n0,0,0,0\n1,0,0,0\n1,100,0,0\n0,0,0,0\n1,105,0,0\n1,110,0,0\n0,0,0,0,END\n",
    [[1, 1, 2, 100.0, 100.0], [1, 2, 2, 5.0, 5.0]])
# Polyline tertutup menghitung sisi penutup
titik = [(0, 0), (3, 0), (3, 4)]
cek("c.dxf", dxf((0, "POLYLINE"), (8, "2030"), (70, 9),
                 *[p for x, y in titik for p in ((0, "VERTEX"), (8, "2030"), (10, x), (20, y), (30, 5))],
                 (0, "SEQEND")),
    [[2030, 1, 4, 12.0, 12.0]])
cek("d.dxf", dxf((0, "LWPOLYLINE"), (8, "A"), (70, 0), *[p for x, y in titik for p in ((10, x), (20, y))],
                 (0, "LINE"), (8, "A"), (10, 0), (20, 0), (30, 0), (11, 3), (21, 4), (31, 12)),
    [["A", 1, 3, 7.0, 7.0], ["A", 2, 2, 5.0, 13.0]])
print("OK")
