import os
import re
from decimal import Decimal
from datetime import date
from flask import Flask, render_template, request, redirect, url_for, flash, jsonify
import pyodbc

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET_KEY", "degistir-bu-gizli-anahtari")

def get_connection():
    """SQL Server bağlantısı. Bilgileri .env yerine ortam değişkenlerinden alır."""
    server = os.getenv("DB_SERVER", r"localhost")
    database = os.getenv("DB_NAME", "SatisStokAnalizDB")
    driver = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
    trusted = os.getenv("DB_TRUSTED_CONNECTION", "yes").lower() in ("yes", "true", "1")
    encrypt = os.getenv("DB_ENCRYPT", "no")
    if trusted:
        conn_str = (
            f"DRIVER={{{driver}}};SERVER={server};DATABASE={database};"
            f"Trusted_Connection=yes;Encrypt={encrypt};TrustServerCertificate=yes;"
        )
    else:
        user = os.getenv("DB_USER", "")
        password = os.getenv("DB_PASSWORD", "")
        conn_str = (
            f"DRIVER={{{driver}}};SERVER={server};DATABASE={database};"
            f"UID={user};PWD={password};Encrypt={encrypt};TrustServerCertificate=yes;"
        )
    return pyodbc.connect(conn_str)

def rows_to_dict(cursor, rows):
    cols = [c[0] for c in cursor.description]
    return [dict(zip(cols, row)) for row in rows]

def query(sql, params=()):
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute(sql, params)
        return rows_to_dict(cur, cur.fetchall()) if cur.description else []

def execute(sql, params=()):
    with get_connection() as conn:
        cur = conn.cursor()
        cur.execute(sql, params)
        conn.commit()

@app.template_filter("money")
def money(value):
    try:
        return f"{float(value):,.2f} ₺".replace(",", "X").replace(".", ",").replace("X", ".")
    except (TypeError, ValueError):
        return "0,00 ₺"

@app.route("/")
def dashboard():
    kpi = query("""
        SELECT
          (SELECT COUNT(*) FROM Musteri) AS MusteriSayisi,
          (SELECT COUNT(*) FROM Urun WHERE Aktif=1) AS UrunSayisi,
          (SELECT COUNT(*) FROM Siparis) AS SiparisSayisi,
          (SELECT COALESCE(SUM(Tutar),0) FROM Odeme) AS ToplamCiro,
          (SELECT COALESCE(AVG(Tutar),0) FROM Odeme) AS OrtalamaSepet,
          (SELECT COUNT(*) FROM vw_KritikStok) AS KritikStokSayisi
    """)[0]
    category = query("""
        SELECT KategoriAdi AS Etiket, CAST(SUM(Tutar) AS DECIMAL(18,2)) AS Deger
        FROM vw_SatisDetay GROUP BY KategoriAdi ORDER BY Deger DESC
    """)
    monthly = query("""
        SELECT FORMAT(SiparisTarihi,'yyyy-MM') AS Etiket,
               CAST(SUM(Tutar) AS DECIMAL(18,2)) AS Deger
        FROM vw_SatisDetay GROUP BY FORMAT(SiparisTarihi,'yyyy-MM')
        ORDER BY Etiket
    """)
    status = query("""
        SELECT Durum AS Etiket, COUNT(*) AS Deger
        FROM Siparis GROUP BY Durum ORDER BY Deger DESC
    """)
    regions = query("""
        SELECT BolgeAdi AS Etiket, CAST(SUM(Tutar) AS DECIMAL(18,2)) AS Deger
        FROM vw_SatisDetay GROUP BY BolgeAdi ORDER BY Deger DESC
    """)
    stock = query("""
        SELECT TOP 10 UrunAdi AS Etiket, SUM(Miktar) AS Deger
        FROM Stok st JOIN Urun u ON u.UrunID=st.UrunID
        GROUP BY UrunAdi ORDER BY Deger ASC
    """)
    top_products = query("""
        SELECT TOP 10 UrunAdi, SUM(Adet) AS Adet, SUM(Tutar) AS Ciro
        FROM vw_SatisDetay GROUP BY UrunAdi ORDER BY Adet DESC
    """)
    return render_template("dashboard.html", kpi=kpi, category=category,
        monthly=monthly, status=status, regions=regions, stock=stock, top_products=top_products)

@app.route("/urunler")
def products():
    term = request.args.get("q", "").strip()
    category = request.args.get("category", 0, type=int)
    sql = """
      SELECT u.UrunID,u.UrunAdi,k.KategoriAdi,u.BirimFiyat,u.Aktif,
             COALESCE(SUM(st.Miktar),0) AS Stok
      FROM Urun u JOIN Kategori k ON k.KategoriID=u.KategoriID
      LEFT JOIN Stok st ON st.UrunID=u.UrunID
      WHERE (?='' OR u.UrunAdi LIKE '%' + ? + '%')
        AND (?=0 OR u.KategoriID=?)
      GROUP BY u.UrunID,u.UrunAdi,k.KategoriAdi,u.BirimFiyat,u.Aktif
      ORDER BY u.UrunAdi
    """
    data = query(sql, (term, term, category, category))
    cats = query("SELECT KategoriID,KategoriAdi FROM Kategori ORDER BY KategoriAdi")
    return render_template("products.html", products=data, categories=cats, term=term, category=category)

@app.route("/urun/ekle", methods=["POST"])
def product_add():
    name = request.form.get("name", "").strip()
    category_id = request.form.get("category_id", type=int)
    price = request.form.get("price", type=float)
    stock = request.form.get("stock", type=int, default=0)
    if not name or not category_id or price is None or price <= 0 or stock < 0:
        flash("Ürün bilgilerini kontrol edin. Fiyat pozitif, stok sıfır veya daha büyük olmalı.", "danger")
        return redirect(url_for("products"))
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute("INSERT INTO Urun(UrunAdi,KategoriID,BirimFiyat) OUTPUT INSERTED.UrunID VALUES(?,?,?)",
                        (name, category_id, price))
            product_id = cur.fetchone()[0]
            cur.execute("INSERT INTO Stok(UrunID,DepoID,Miktar) VALUES(?,1,?)", (product_id, stock))
            conn.commit()
        flash("Ürün başarıyla eklendi.", "success")
    except pyodbc.IntegrityError:
        flash("Bu ürün adı zaten kayıtlı veya ilişkili veri geçersiz.", "danger")
    return redirect(url_for("products"))

@app.route("/urun/guncelle/<int:product_id>", methods=["POST"])
def product_update(product_id):
    name = request.form.get("name", "").strip()
    category_id = request.form.get("category_id", type=int)
    price = request.form.get("price", type=float)
    active = request.form.get("active", "0") == "1"
    if not name or not category_id or price is None or price <= 0:
        flash("Geçerli ürün adı, kategori ve pozitif fiyat girin.", "danger")
        return redirect(url_for("products"))
    try:
        execute("UPDATE Urun SET UrunAdi=?,KategoriID=?,BirimFiyat=?,Aktif=? WHERE UrunID=?",
                (name, category_id, price, int(active), product_id))
        flash("Ürün güncellendi.", "success")
    except pyodbc.IntegrityError:
        flash("Güncelleme yapılamadı. Ürün adı benzersiz olmalı.", "danger")
    return redirect(url_for("products"))

@app.route("/urun/sil/<int:product_id>", methods=["POST"])
def product_delete(product_id):
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute("SELECT COUNT(*) FROM SiparisDetay WHERE UrunID=?", (product_id,))
            if cur.fetchone()[0]:
                flash("Bu ürünün sipariş geçmişi var, silinemez. Pasif yapabilirsiniz.", "danger")
                return redirect(url_for("products"))
            for table in ("StokHareket", "Stok", "UrunTedarikci", "Urun"):
                cur.execute(f"DELETE FROM {table} WHERE UrunID=?", (product_id,))
            conn.commit()
        flash("Ürün silindi.", "success")
    except pyodbc.Error:
        flash("Ürün silinemedi.", "danger")
    return redirect(url_for("products"))

@app.route("/musteriler")
def customers():
    term = request.args.get("q", "").strip()
    city = request.args.get("city", 0, type=int)
    start = request.args.get("start", "")
    end = request.args.get("end", "")
    sql = """SELECT TOP 300 m.MusteriID,m.Ad,m.Soyad,m.Email,m.Telefon,s.SehirAdi,m.KayitTarihi
             FROM Musteri m JOIN Sehir s ON s.SehirID=m.SehirID WHERE 1=1"""
    params = []
    if term:
        sql += " AND (m.Ad LIKE '%' + ? + '%' OR m.Soyad LIKE '%' + ? + '%' OR m.Email LIKE '%' + ? + '%')"
        params += [term] * 3
    for value, condition in ((city, "m.SehirID=?"), (start, "m.KayitTarihi>=?"), (end, "m.KayitTarihi<=?")):
        if value:
            sql += " AND " + condition
            params.append(value)
    data = query(sql + " ORDER BY m.MusteriID DESC", params)
    cities = query("SELECT SehirID,SehirAdi FROM Sehir ORDER BY SehirAdi")
    return render_template("customers.html", customers=data, cities=cities, term=term,
                           city=city, start=start, end=end)

@app.route("/musteri/ekle", methods=["POST"])
def customer_add():
    try:
        execute("""INSERT INTO Musteri(Ad,Soyad,Email,Telefon,SehirID)
                   VALUES(?,?,?,?,?)""",
                (request.form["first_name"].strip(), request.form["last_name"].strip(),
                 request.form["email"].strip(), request.form.get("phone") or None,
                 int(request.form["city_id"])))
        flash("Müşteri eklendi.", "success")
    except (pyodbc.Error, KeyError, ValueError):
        flash("Müşteri eklenemedi. E-posta benzersiz ve zorunlu alanlar dolu olmalı.", "danger")
    return redirect(url_for("customers"))

@app.route("/musteri/sil/<int:customer_id>", methods=["POST"])
def customer_delete(customer_id):
    try:
        execute("DELETE FROM Musteri WHERE MusteriID=?", (customer_id,))
        flash("Müşteri silindi.", "success")
    except pyodbc.Error:
        flash("Müşterinin siparişleri bulunduğu için silinemedi.", "danger")
    return redirect(url_for("customers"))

@app.route("/stok")
def stock_page():
    depot = request.args.get("depot", 0, type=int)
    category = request.args.get("category", 0, type=int)
    critical = request.args.get("critical") == "1"
    sql = """SELECT u.UrunAdi,k.KategoriAdi,d.DepoAdi,st.Miktar,st.KritikSeviye,
               CASE WHEN st.Miktar=0 THEN N'Tükendi'
                    WHEN st.Miktar<=st.KritikSeviye THEN N'Kritik'
                    ELSE N'Normal' END AS Durum
             FROM Stok st JOIN Urun u ON u.UrunID=st.UrunID
             JOIN Kategori k ON k.KategoriID=u.KategoriID
             JOIN Depo d ON d.DepoID=st.DepoID WHERE 1=1"""
    params = []
    for value, condition in ((depot, "st.DepoID=?"), (category, "u.KategoriID=?")):
        if value:
            sql += " AND " + condition
            params.append(value)
    if critical:
        sql += " AND st.Miktar<=st.KritikSeviye"
    return render_template("stock.html", stock=query(sql + " ORDER BY st.Miktar", params),
        depots=query("SELECT DepoID,DepoAdi FROM Depo"),
        categories=query("SELECT KategoriID,KategoriAdi FROM Kategori ORDER BY KategoriAdi"),
        depot=depot, category=category, critical=critical)

PURPOSES = ['Talebi yüksek ürünleri bulmak', 'Pahalı ürün grubunu görmek', 'Kampanya hedefi müşterileri bulmak', 'Satılmayan stoğu tespit etmek', 'Kategori fiyat liderlerini görmek', 'Olağandışı büyük siparişleri bulmak', 'Ciro eğilimini izlemek', 'Kategori yıldızlarını belirlemek', 'Yıllık büyümeyi karşılaştırmak', 'Bölgelerin ciro payını görmek', 'Birlikte satış önerisi üretmek', 'Kaybedilen müşterileri bulmak', 'Müşterileri harcamaya göre ayırmak', 'Tedarik önceliği belirlemek', 'Yüksek sepetli şehirleri bulmak', 'Tedarikçi fiyat aralığını görmek', 'Çalışan satışlarını karşılaştırmak', 'Satış yapılan şehirleri listelemek', 'Bu yıl satılan kategorileri görmek', 'Ödeme yöntemlerini listelemek', 'Telefon ürünlerini aramak', 'Tarih aralığındaki satışları incelemek', 'Genel göstergeleri özetlemek']

def load_reports():
    """Sorguları TumKodlar.sql dosyasının 6. bölümünden okur."""
    path = os.path.join(app.root_path, "..", "TumKodlar.sql")
    with open(path, encoding="utf-8-sig") as f:
        text = f.read()
    parts = re.split(r"^-- S(\d+)(?: \[A\])?: (.*)$", text, flags=re.M)
    reports = []
    for no, title, body in zip(parts[1::3], parts[2::3], parts[3::3]):
        name, _, technique = title.strip().partition(" (")
        reports.append({"no": int(no), "name": name, "technique": technique.split(")")[0] or "GROUP BY, SUM",
                        "purpose": PURPOSES[int(no) - 1], "sql": re.split(r"^GO\s*$", body, flags=re.M)[0].strip()})
    return reports

@app.route("/raporlar")
def reports():
    items = load_reports()
    no = max(1, min(request.args.get("id", 1, type=int), len(items)))
    report = items[no - 1]
    params, start, end = (), None, None
    if no == 22:
        start = request.args.get("start") or "2026-06-01"
        end = request.args.get("end") or "2026-06-30"
        try:
            params = (date.fromisoformat(start), date.fromisoformat(end))
        except ValueError:
            start, end = "2026-06-01", "2026-06-30"
            params = (date.fromisoformat(start), date.fromisoformat(end))
        report["sql"] = "SELECT * FROM vw_SatisDetay\nWHERE SiparisTarihi BETWEEN ? AND ?\nORDER BY SiparisTarihi;"
    return render_template("reports.html", reports=items, report=report,
                           result=query(report["sql"], params), start=start, end=end)

@app.route("/musteri/guncelle/<int:customer_id>", methods=["POST"])
def customer_update(customer_id):
    f = request.form
    try:
        execute("UPDATE Musteri SET Ad=?,Soyad=?,Email=?,Telefon=? WHERE MusteriID=?",
                (f["first_name"].strip(), f["last_name"].strip(), f["email"].strip(),
                 f.get("phone") or None, customer_id))
        flash("Müşteri güncellendi.", "success")
    except (pyodbc.Error, KeyError):
        flash("Güncellenemedi. E-posta benzersiz olmalı.", "danger")
    return redirect(url_for("customers"))

@app.route("/siparisler")
def orders():
    start = request.args.get("start", "")
    end = request.args.get("end", "")
    status = request.args.get("status", "")
    sql = """SELECT TOP 200 s.SiparisID, s.SiparisTarihi, m.Ad + ' ' + m.Soyad AS Musteri,
                    d.DepoAdi, s.Durum, o.Tutar
             FROM Siparis s JOIN Musteri m ON m.MusteriID=s.MusteriID
             JOIN Depo d ON d.DepoID=s.DepoID
             LEFT JOIN Odeme o ON o.SiparisID=s.SiparisID WHERE 1=1"""
    params = []
    for value, condition in ((start, "s.SiparisTarihi>=?"), (end, "s.SiparisTarihi<=?"), (status, "s.Durum=?")):
        if value:
            sql += " AND " + condition
            params.append(value)
    return render_template("orders.html",
        orders=query(sql + " ORDER BY s.SiparisID DESC", params),
        customers=query("SELECT MusteriID, Ad + ' ' + Soyad AS AdSoyad FROM Musteri ORDER BY Ad, Soyad"),
        products=query("SELECT UrunID, UrunAdi FROM Urun WHERE Aktif=1 ORDER BY UrunAdi"),
        depots=query("SELECT DepoID, DepoAdi FROM Depo"),
        start=start, end=end, status=status)

@app.route("/siparis/ekle", methods=["POST"])
def order_add():
    customer, product, depot, qty = (request.form.get(k, type=int) for k in ("customer", "product", "depot", "qty"))
    if not all((customer, product, depot, qty)) or qty <= 0:
        flash("Tüm alanları doldurun; adet pozitif olmalı.", "danger")
        return redirect(url_for("orders"))
    try:
        with get_connection() as conn:
            cur = conn.cursor()
            cur.execute("""INSERT INTO Siparis(MusteriID,CalisanID,DepoID) OUTPUT INSERTED.SiparisID
                           SELECT ?, MIN(CalisanID), ? FROM Calisan WHERE DepoID=?""", (customer, depot, depot))
            order_id = cur.fetchone()[0]
            cur.execute("""INSERT INTO SiparisDetay(SiparisID,UrunID,Adet,BirimFiyat)
                           SELECT ?, UrunID, ?, BirimFiyat FROM Urun WHERE UrunID=? AND Aktif=1""",
                        (order_id, qty, product))
            cur.execute("""INSERT INTO Odeme(SiparisID,Yontem,Tutar,OdemeTarihi)
                           SELECT SiparisID, ?, Adet*BirimFiyat, CAST(GETDATE() AS DATE)
                           FROM SiparisDetay WHERE SiparisID=?""", ("Kredi Kartı", order_id))
            conn.commit()
        flash("Sipariş kaydedildi, stok güncellendi.", "success")
    except pyodbc.Error as error:
        flash("Yetersiz stok: sipariş kaydedilmedi." if "50001" in str(error) else "Sipariş kaydedilemedi.", "danger")
    return redirect(url_for("orders"))

@app.errorhandler(pyodbc.Error)
def database_error(error):
    app.logger.exception("Veritabanı hatası")
    return render_template("error.html",
        message="Veritabanına bağlanılamadı veya sorgu çalıştırılamadı. SQL Server servisinin, veritabanı adının ve ODBC ayarlarının doğru olduğunu kontrol edin."), 500

if __name__ == "__main__":
    app.run(debug=os.getenv("FLASK_DEBUG", "0") == "1")
