"""Tüm tabloları Data/ klasörüne CSV olarak aktarır."""
import csv
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "SourceCode"))
from app import get_connection

TABLES = ["Bolge", "Sehir", "Musteri", "Kategori", "Urun", "Tedarikci", "UrunTedarikci",
          "Depo", "Stok", "Calisan", "Siparis", "SiparisDetay", "Odeme", "StokHareket"]

with get_connection() as conn:
    cur = conn.cursor()
    for table in TABLES:
        cur.execute(f"SELECT * FROM {table}")
        with open(root / "Data" / f"{table}.csv", "w", newline="", encoding="utf-8-sig") as f:
            writer = csv.writer(f)
            writer.writerow([c[0] for c in cur.description])
            writer.writerows(cur.fetchall())
        print(table, "aktarıldı")
