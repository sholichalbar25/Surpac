# Hitung Jarak String Surpac

Menghitung jarak 2D dan 3D setiap segment string, lalu menyimpannya ke Excel (`.xlsx`) atau CSV.

| File | Kegunaan |
|---|---|
| `hitung_jarak.tcl` | Macro Surpac. Membaca layer yang sedang aktif. |
| `hitung_jarak.py` | Versi di luar Surpac. Membaca file STR/DXF langsung. |

## Macro Surpac

Ditulis untuk Surpac 7.9 (64-bit). Tidak perlu Python atau Excel.

1. Buka file STR atau DXF di Surpac dan pastikan layernya aktif.
2. Jalankan `hitung_jarak.tcl`.
3. Isi nama file hasil, pilih `xlsx` atau `csv`, lalu klik Apply.

Tanpa path lengkap, hasil disimpan di folder kerja Surpac. Jarak diambil dari nilai `2dlength` dan `3dlength` milik Surpac.

Status: perhitungan dan export sudah diuji dengan data layer tiruan. Form dan pembacaan layer belum diuji di dalam Surpac.

## Versi Python

Perlu Python 3.8 atau lebih baru. Export Excel perlu `openpyxl`:

```
pip install openpyxl
```

```
python hitung_jarak.py folder_dxf file.str -o hasil.xlsx
python hitung_jarak.py file.str -o hasil.csv
```

STR tanpa baris pemisah `0,` dipisah menjadi segmen jika jarak datar dua titik berurutan lebih dari 60 m. Ubah batasnya dengan `--lompatan`.

Busur (bulge) di DXF dihitung sebagai garis lurus, dan script memberi peringatan.

## Contoh hasil

Angka di bawah ini hanya contoh.

| Layer | String | Segment | Jumlah Titik | Jarak 2D (m) | Jarak 3D (m) |
|---|---|---|---|---|---|
| contoh.str | 1 | 1 | 5 | 120.500 | 121.250 |
| contoh.str | 1 | 2 | 4 | 80.000 | 80.125 |

Versi Python memakai judul kolom `File` dan `Segmen`.

File hasil dengan nama yang sama langsung ditimpa.

## Tes

```
python test_hitung_jarak.py
tclsh test_hitung_jarak.tcl
```
