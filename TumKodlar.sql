/* =====================================================================
   SATIŞ VE STOK ANALİZ SİSTEMİ  -  Microsoft SQL Server (T-SQL)
   Sırasıyla: veritabanı, tablolar, veri, trigger, view, CRUD, sorgular.
   Veriler sentetiktir (gerçek kişi içermez).
   DİKKAT: Aynı isimli veritabanı varsa silinip yeniden kurulur.

   ÇALIŞTIRMA: Hiçbir satırı seçmeden F5'e basın.

   BÖLÜMLER
     1) Tablolar                  4) View'lar
     2) Veriler                   5) INSERT / UPDATE / DELETE
     3) İş kuralı (trigger)       6) Sorgular ve analizler
   ===================================================================== */
USE master;
GO
IF DB_ID(N'SatisStokAnalizDB') IS NOT NULL
BEGIN
    ALTER DATABASE SatisStokAnalizDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SatisStokAnalizDB;
END
GO
CREATE DATABASE SatisStokAnalizDB;
GO
USE SatisStokAnalizDB;
GO

/* ---------------- 1) TABLOLAR ---------------- */
CREATE TABLE Bolge (
    BolgeID INT IDENTITY PRIMARY KEY,
    BolgeAdi NVARCHAR(40) NOT NULL UNIQUE
);
CREATE TABLE Sehir (
    SehirID INT IDENTITY PRIMARY KEY,
    SehirAdi NVARCHAR(40) NOT NULL UNIQUE,
    BolgeID INT NOT NULL REFERENCES Bolge(BolgeID)
);
CREATE TABLE Musteri (
    MusteriID INT IDENTITY PRIMARY KEY,
    Ad NVARCHAR(40) NOT NULL,
    Soyad NVARCHAR(40) NOT NULL,
    Email NVARCHAR(100) NOT NULL UNIQUE,
    Telefon VARCHAR(20) NULL,
    SehirID INT NOT NULL REFERENCES Sehir(SehirID),
    KayitTarihi DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE)
);
CREATE TABLE Kategori (
    KategoriID INT IDENTITY PRIMARY KEY,
    KategoriAdi NVARCHAR(50) NOT NULL UNIQUE
);
CREATE TABLE Urun (
    UrunID INT IDENTITY PRIMARY KEY,
    UrunAdi NVARCHAR(80) NOT NULL UNIQUE,
    KategoriID INT NOT NULL REFERENCES Kategori(KategoriID),
    BirimFiyat DECIMAL(10,2) NOT NULL CHECK (BirimFiyat > 0),
    Aktif BIT NOT NULL DEFAULT 1
);
CREATE TABLE Tedarikci (
    TedarikciID INT IDENTITY PRIMARY KEY,
    FirmaAdi NVARCHAR(80) NOT NULL UNIQUE,
    SehirID INT NOT NULL REFERENCES Sehir(SehirID)
);
CREATE TABLE UrunTedarikci (          -- çoka çok
    UrunID INT NOT NULL REFERENCES Urun(UrunID),
    TedarikciID INT NOT NULL REFERENCES Tedarikci(TedarikciID),
    AlisFiyati DECIMAL(10,2) NOT NULL CHECK (AlisFiyati > 0),
    PRIMARY KEY (UrunID, TedarikciID)
);
CREATE TABLE Depo (
    DepoID INT IDENTITY PRIMARY KEY,
    DepoAdi NVARCHAR(50) NOT NULL UNIQUE,
    SehirID INT NOT NULL REFERENCES Sehir(SehirID)
);
CREATE TABLE Stok (                   -- Urun-Depo çoka çok
    UrunID INT NOT NULL REFERENCES Urun(UrunID),
    DepoID INT NOT NULL REFERENCES Depo(DepoID),
    Miktar INT NOT NULL DEFAULT 0 CHECK (Miktar >= 0),
    KritikSeviye INT NOT NULL DEFAULT 20 CHECK (KritikSeviye >= 0),
    GuncellemeTarihi DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    PRIMARY KEY (UrunID, DepoID)
);
CREATE TABLE Calisan (
    CalisanID INT IDENTITY PRIMARY KEY,
    AdSoyad NVARCHAR(80) NOT NULL,
    DepoID INT NOT NULL REFERENCES Depo(DepoID)
);
CREATE TABLE Siparis (
    SiparisID INT IDENTITY PRIMARY KEY,
    MusteriID INT NOT NULL REFERENCES Musteri(MusteriID),
    CalisanID INT NOT NULL REFERENCES Calisan(CalisanID),
    DepoID INT NOT NULL REFERENCES Depo(DepoID),
    SiparisTarihi DATE NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    Durum NVARCHAR(20) NOT NULL DEFAULT N'Hazırlanıyor'
        CHECK (Durum IN (N'Hazırlanıyor', N'Kargoda', N'Teslim Edildi', N'İptal')),
    CONSTRAINT CK_Siparis_Tarih CHECK (SiparisTarihi <= CAST(GETDATE() AS DATE))
);
CREATE TABLE SiparisDetay (
    SiparisID INT NOT NULL REFERENCES Siparis(SiparisID) ON DELETE CASCADE,
    UrunID INT NOT NULL REFERENCES Urun(UrunID),
    Adet INT NOT NULL CHECK (Adet > 0),
    BirimFiyat DECIMAL(10,2) NOT NULL CHECK (BirimFiyat > 0),  -- satış anındaki fiyat
    PRIMARY KEY (SiparisID, UrunID)
);
CREATE TABLE Odeme (                  -- Siparis ile bire bir
    OdemeID INT IDENTITY PRIMARY KEY,
    SiparisID INT NOT NULL UNIQUE REFERENCES Siparis(SiparisID) ON DELETE CASCADE,
    Yontem NVARCHAR(20) NOT NULL CHECK (Yontem IN (N'Kredi Kartı', N'Havale', N'Kapıda Ödeme')),
    Tutar DECIMAL(12,2) NOT NULL CHECK (Tutar > 0),
    OdemeTarihi DATE NOT NULL
);
CREATE TABLE StokHareket (
    HareketID INT IDENTITY PRIMARY KEY,
    UrunID INT NOT NULL REFERENCES Urun(UrunID),
    DepoID INT NOT NULL REFERENCES Depo(DepoID),
    HareketTipi NVARCHAR(10) NOT NULL CHECK (HareketTipi IN (N'Giriş', N'Çıkış')),
    Miktar INT NOT NULL CHECK (Miktar > 0),
    Tarih DATETIME2 NOT NULL DEFAULT SYSDATETIME()
);
GO

/* ---------------- 2) VERİLER ---------------- */
INSERT INTO Bolge (BolgeAdi) VALUES
(N'Marmara'),(N'Ege'),(N'İç Anadolu'),(N'Akdeniz'),(N'Karadeniz');

INSERT INTO Sehir (SehirAdi, BolgeID) VALUES
(N'İstanbul',1),(N'Bursa',1),(N'İzmir',2),(N'Manisa',2),(N'Ankara',3),
(N'Konya',3),(N'Antalya',4),(N'Adana',4),(N'Samsun',5),(N'Trabzon',5);

INSERT INTO Kategori (KategoriAdi) VALUES
(N'Bilgisayar'),(N'Telefon'),(N'Ev Aletleri'),(N'Mobilya'),(N'Kırtasiye'),(N'Spor');

INSERT INTO Urun (UrunAdi, KategoriID, BirimFiyat) VALUES
(N'Dizüstü Bilgisayar 14',1,28000),(N'Dizüstü Bilgisayar 16',1,42000),(N'Masaüstü PC',1,31000),(N'Monitör 24',1,5200),(N'Monitör 27',1,7900),
(N'Mekanik Klavye',1,2100),(N'Kablosuz Mouse',1,750),(N'SSD 1TB',1,3200),(N'Webcam',1,1400),(N'USB Hub',1,480),
(N'Akıllı Telefon A',2,18000),(N'Akıllı Telefon B',2,35000),(N'Akıllı Telefon C',2,52000),(N'Tablet 10',2,12500),(N'Akıllı Saat',2,6500),
(N'Bluetooth Kulaklık',2,2400),(N'Powerbank',2,900),(N'Şarj Adaptörü',2,450),(N'Telefon Kılıfı',2,250),(N'Ekran Koruyucu',2,150),
(N'Elektrikli Süpürge',3,7800),(N'Robot Süpürge',3,16500),(N'Kahve Makinesi',3,4200),(N'Su Isıtıcı',3,950),(N'Tost Makinesi',3,1600),
(N'Blender',3,1850),(N'Ütü',3,2300),(N'Hava Fritözü',3,4800),(N'Mikrodalga Fırın',3,5600),(N'Vantilatör',3,1500),
(N'Çalışma Masası',4,3900),(N'Ofis Koltuğu',4,5400),(N'Kitaplık',4,2700),(N'Dolap',4,8200),(N'Sehpa',4,1900),
(N'Sandalye',4,1100),(N'TV Ünitesi',4,4300),(N'Komodin',4,1300),(N'Ayakkabılık',4,1700),(N'Raf Seti',4,850),
(N'Defter Seti',5,180),(N'Kalem Seti',5,220),(N'Ajanda',5,160),(N'Hesap Makinesi',5,640),(N'Dosyalık',5,120),
(N'Beyaz Tahta',5,780),(N'Zımba',5,140),(N'A4 Kağıt Kolisi',5,900),(N'Fosforlu Kalem',5,90),(N'Sırt Çantası',5,1100),
(N'Yoga Matı',6,520),(N'Dambıl Seti',6,2600),(N'Koşu Bandı',6,19500),(N'Bisiklet',6,11500),(N'Futbol Topu',6,650),
(N'Basketbol Topu',6,700),(N'Kamp Çadırı',6,3800),(N'Uyku Tulumu',6,1750),(N'Tenis Raketi',6,2900),(N'Matara',6,300);

INSERT INTO Tedarikci (FirmaAdi, SehirID) VALUES
(N'Anadolu Teknoloji',5),(N'Marmara Dağıtım',1),(N'Ege Elektronik',3),(N'Toros Ev Gereçleri',7),
(N'Karadeniz Mobilya',9),(N'Bursa Ofis',2),(N'Konya Spor',6),(N'Çukurova Lojistik',8);

INSERT INTO UrunTedarikci (UrunID, TedarikciID, AlisFiyati)
SELECT UrunID, 1 + UrunID % 8, BirimFiyat * 0.70 FROM Urun
UNION ALL
SELECT UrunID, 1 + (UrunID + 3) % 8, BirimFiyat * 0.74 FROM Urun WHERE UrunID % 2 = 0;

INSERT INTO Depo (DepoAdi, SehirID) VALUES
(N'İstanbul Depo',1),(N'Ankara Depo',5),(N'İzmir Depo',3);

INSERT INTO Calisan (AdSoyad, DepoID) VALUES
(N'Ece Aydın',1),(N'Mert Kaya',2),(N'Selin Arslan',3),(N'Can Yıldız',1),(N'Deniz Koç',2),(N'Burak Şahin',3);

-- 1..600 arası yardımcı sayı tablosu
SELECT TOP (600) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
INTO #Sayi
FROM sys.all_objects a CROSS JOIN sys.all_objects b;

-- 200 müşteri
;WITH Adlar AS (
    SELECT * FROM (VALUES
    (0,N'Ahmet'),(1,N'Ayşe'),(2,N'Mehmet'),(3,N'Fatma'),(4,N'Ali'),(5,N'Zeynep'),(6,N'Mustafa'),(7,N'Elif'),(8,N'Emre'),(9,N'Merve'),
    (10,N'Hakan'),(11,N'Seda'),(12,N'Oğuz'),(13,N'Gizem'),(14,N'Kerem'),(15,N'İrem'),(16,N'Yusuf'),(17,N'Büşra'),(18,N'Onur'),(19,N'Ceren')) v(i,Ad)
), Soyadlar AS (
    SELECT * FROM (VALUES
    (0,N'Yılmaz'),(1,N'Demir'),(2,N'Çelik'),(3,N'Öztürk'),(4,N'Aksoy'),(5,N'Kurt'),(6,N'Özkan'),(7,N'Polat'),(8,N'Güneş'),(9,N'Acar')) v(i,Soyad)
)
INSERT INTO Musteri (Ad, Soyad, Email, Telefon, SehirID, KayitTarihi)
SELECT a.Ad, s.Soyad,
       CONCAT('musteri', x.n, '@ornek.com'),
       CASE WHEN x.n % 15 = 0 THEN NULL ELSE CONCAT('0500000', RIGHT(CONCAT('0000', x.n), 4)) END,
       1 + (x.n * 7) % 10,
       DATEADD(DAY, x.n % 300, '2024-01-01')
FROM #Sayi x
JOIN Adlar a ON a.i = (x.n - 1) % 20
JOIN Soyadlar s ON s.i = (x.n - 1) / 20
ORDER BY x.n;

-- 600 sipariş (2025-2026). 181-200 numaralı müşteriler hiç sipariş vermez.
INSERT INTO Siparis (MusteriID, CalisanID, DepoID, SiparisTarihi, Durum)
SELECT 1 + (n * 37) % 180,
       1 + n % 6,
       1 + n % 3,
       DATEADD(DAY, (n * 7919) % 727, '2025-01-01'),
       CASE n % 20 WHEN 0 THEN N'İptal' WHEN 1 THEN N'Hazırlanıyor'
                   WHEN 2 THEN N'Kargoda' ELSE N'Teslim Edildi' END
FROM #Sayi
ORDER BY n;

-- yaklaşık 1500 sipariş satırı. 58-60 numaralı ürünler hiç satılmaz.
INSERT INTO SiparisDetay (SiparisID, UrunID, Adet, BirimFiyat)
SELECT s.SiparisID, u.UrunID, 1 + (s.SiparisID + k.k) % 3,
       CAST(u.BirimFiyat * CASE WHEN YEAR(s.SiparisTarihi) = 2025 THEN 0.85 ELSE 1 END AS DECIMAL(10,2))
FROM Siparis s
JOIN (VALUES (1),(2),(3),(4)) k(k) ON k.k <= 1 + s.SiparisID % 4
JOIN Urun u ON u.UrunID = 1 + (s.SiparisID * 7 + k.k * 13) % 57;

INSERT INTO Odeme (SiparisID, Yontem, Tutar, OdemeTarihi)
SELECT s.SiparisID,
       CASE s.SiparisID % 3 WHEN 0 THEN N'Kredi Kartı' WHEN 1 THEN N'Havale' ELSE N'Kapıda Ödeme' END,
       SUM(d.Adet * d.BirimFiyat), s.SiparisTarihi
FROM Siparis s JOIN SiparisDetay d ON d.SiparisID = s.SiparisID
WHERE s.Durum <> N'İptal'
GROUP BY s.SiparisID, s.SiparisTarihi;

INSERT INTO Stok (UrunID, DepoID, Miktar)
SELECT u.UrunID, d.DepoID, (u.UrunID * 17 + d.DepoID * 29) % 120
FROM Urun u CROSS JOIN Depo d;

INSERT INTO StokHareket (UrunID, DepoID, HareketTipi, Miktar, Tarih)
SELECT UrunID, DepoID, N'Giriş', Miktar, '2026-01-01' FROM Stok WHERE Miktar > 0;

DROP TABLE #Sayi;
GO

/* ---------------- 3) İŞ KURALI TRIGGER ----------------
   Toplu veri yüklemesinden sonra oluşturulur: yeni satışlar stoktan düşer. */
CREATE TRIGGER trg_SatisStokDus ON SiparisDetay AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t TABLE (UrunID INT, DepoID INT, Adet INT);
    INSERT INTO @t
    SELECT i.UrunID, s.DepoID, SUM(i.Adet)
    FROM inserted i JOIN Siparis s ON s.SiparisID = i.SiparisID
    GROUP BY i.UrunID, s.DepoID;

    IF EXISTS (SELECT 1 FROM @t t
               LEFT JOIN Stok st ON st.UrunID = t.UrunID AND st.DepoID = t.DepoID
               WHERE st.Miktar IS NULL OR st.Miktar < t.Adet)
    BEGIN
        ROLLBACK;
        THROW 50001, N'Yetersiz stok: sipariş kaydedilmedi.', 1;
    END;

    UPDATE st SET Miktar = st.Miktar - t.Adet, GuncellemeTarihi = SYSDATETIME()
    FROM Stok st JOIN @t t ON st.UrunID = t.UrunID AND st.DepoID = t.DepoID;

    INSERT INTO StokHareket (UrunID, DepoID, HareketTipi, Miktar)
    SELECT UrunID, DepoID, N'Çıkış', Adet FROM @t;
END;
GO

/* ---------------- 4) VIEW'LAR ---------------- */
-- V1: İptal olmayan satış satırları (analizlerin temeli)
CREATE VIEW vw_SatisDetay AS
SELECT s.SiparisID, s.SiparisTarihi, s.MusteriID, u.UrunID, u.UrunAdi,
       k.KategoriID, k.KategoriAdi, c.SehirAdi, b.BolgeAdi,
       d.Adet, d.Adet * d.BirimFiyat AS Tutar
FROM Siparis s
JOIN SiparisDetay d ON d.SiparisID = s.SiparisID
JOIN Urun u ON u.UrunID = d.UrunID
JOIN Kategori k ON k.KategoriID = u.KategoriID
JOIN Musteri m ON m.MusteriID = s.MusteriID
JOIN Sehir c ON c.SehirID = m.SehirID
JOIN Bolge b ON b.BolgeID = c.BolgeID
WHERE s.Durum <> N'İptal';
GO
-- V2: Kritik stoktaki ürünler
CREATE VIEW vw_KritikStok AS
SELECT u.UrunID, u.UrunAdi, d.DepoAdi, st.Miktar, st.KritikSeviye
FROM Stok st
JOIN Urun u ON u.UrunID = st.UrunID
JOIN Depo d ON d.DepoID = st.DepoID
WHERE st.Miktar <= st.KritikSeviye;
GO
-- V3: Müşteri özeti (hiç siparişi olmayanlar dahil)
CREATE VIEW vw_MusteriOzet AS
SELECT m.MusteriID, m.Ad, m.Soyad,
       COUNT(DISTINCT v.SiparisID) AS SiparisSayisi,
       ISNULL(SUM(v.Tutar), 0) AS ToplamHarcama,
       MAX(v.SiparisTarihi) AS SonSiparis
FROM Musteri m
LEFT JOIN vw_SatisDetay v ON v.MusteriID = m.MusteriID
GROUP BY m.MusteriID, m.Ad, m.Soyad;
GO

/* ---------------- 5) INSERT / UPDATE / DELETE ---------------- */
-- INSERT 1-5
INSERT INTO Kategori (KategoriAdi) VALUES (N'Oyun');
DECLARE @kat INT = SCOPE_IDENTITY();
INSERT INTO Urun (UrunAdi, KategoriID, BirimFiyat) VALUES (N'Oyun Kolu', @kat, 1800);
DECLARE @urun INT = SCOPE_IDENTITY();
INSERT INTO Stok (UrunID, DepoID, Miktar) VALUES (@urun, 1, 50);
INSERT INTO Musteri (Ad, Soyad, Email, SehirID) VALUES (N'Test', N'Alıcı', N'test.alici@ornek.com', 1);
DECLARE @mus INT = SCOPE_IDENTITY();
INSERT INTO Siparis (MusteriID, CalisanID, DepoID) VALUES (@mus, 1, 1);
DECLARE @sip INT = SCOPE_IDENTITY();
INSERT INTO SiparisDetay (SiparisID, UrunID, Adet, BirimFiyat) VALUES (@sip, @urun, 2, 1800); -- trigger çalışır
INSERT INTO Musteri (Ad, Soyad, Email, SehirID) VALUES (N'Silinecek', N'Kayıt', N'sil@ornek.com', 2);
GO
-- UPDATE 1: Kırtasiye fiyatlarına %10 zam
UPDATE Urun SET BirimFiyat = BirimFiyat * 1.10 WHERE KategoriID = 5;
-- UPDATE 2: Kargodaki eski siparişleri teslim edildi yap
UPDATE Siparis SET Durum = N'Teslim Edildi' WHERE Durum = N'Kargoda' AND SiparisTarihi < '2026-12-01';
-- UPDATE 3: İstanbul deposunda kritik seviyeyi yükselt
UPDATE Stok SET KritikSeviye = 25 WHERE DepoID = 1;
-- UPDATE 4: Hiç satılmayan bir ürünü pasife al
UPDATE Urun SET Aktif = 0 WHERE UrunID = 60;
-- UPDATE 5: Müşteri telefonunu güncelle
UPDATE Musteri SET Telefon = '05000009999' WHERE Email = N'test.alici@ornek.com';

-- DELETE 1: Siparişi olmayan test müşterisi
DELETE FROM Musteri WHERE Email = N'sil@ornek.com';
-- DELETE 2: Pasif ürünün tedarikçi bağlantıları
DELETE FROM UrunTedarikci WHERE UrunID IN (SELECT UrunID FROM Urun WHERE Aktif = 0);
-- DELETE 3: 2025 Temmuz öncesi iptal siparişler (detaylar CASCADE ile silinir)
DELETE FROM Siparis WHERE Durum = N'İptal' AND SiparisTarihi < '2025-07-01';
-- DELETE 4: İptal siparişlere ait varsa ödemeler
DELETE FROM Odeme WHERE SiparisID IN (SELECT SiparisID FROM Siparis WHERE Durum = N'İptal');
-- DELETE 5: Eski stok hareketleri
DELETE FROM StokHareket WHERE Tarih < '2026-01-01';
GO

/* ---------------- 6) SORGULAR VE ANALİZLER ----------------
   [A] = ileri düzey analiz problemi */

-- S1 [A]: 2026'da en çok satılan 10 ürün (JOIN, GROUP BY, BETWEEN, ORDER BY)
SELECT TOP 10 UrunAdi, SUM(Adet) AS ToplamAdet, SUM(Tutar) AS Ciro
FROM vw_SatisDetay
WHERE SiparisTarihi BETWEEN '2026-01-01' AND '2026-12-31'
GROUP BY UrunAdi
ORDER BY ToplamAdet DESC;

-- S2: Ortalama fiyatın üzerindeki ürünler (Subquery)
SELECT UrunAdi, BirimFiyat FROM Urun
WHERE BirimFiyat > (SELECT AVG(BirimFiyat) FROM Urun)
ORDER BY BirimFiyat DESC;

-- S3 [A]: Hiç sipariş vermeyen müşteriler (LEFT JOIN)
SELECT m.MusteriID, m.Ad, m.Soyad, m.Email
FROM Musteri m LEFT JOIN Siparis s ON s.MusteriID = m.MusteriID
WHERE s.SiparisID IS NULL;

-- S4: Hiç satılmayan ürünler (LEFT JOIN)
SELECT u.UrunAdi, u.Aktif
FROM Urun u LEFT JOIN SiparisDetay d ON d.UrunID = u.UrunID
WHERE d.UrunID IS NULL;

-- S5: Her kategorinin en pahalı ürünü (Correlated Subquery, INNER JOIN)
SELECT k.KategoriAdi, u.UrunAdi, u.BirimFiyat
FROM Urun u INNER JOIN Kategori k ON k.KategoriID = u.KategoriID
WHERE u.BirimFiyat = (SELECT MAX(x.BirimFiyat) FROM Urun x WHERE x.KategoriID = u.KategoriID);

-- S6 [A]: Müşterinin kendi ortalamasının 1,5 katını aşan siparişler (Correlated Subquery)
SELECT o.SiparisID, s.MusteriID, o.Tutar
FROM Odeme o INNER JOIN Siparis s ON s.SiparisID = o.SiparisID
WHERE o.Tutar > (SELECT 1.5 * AVG(o2.Tutar)
                 FROM Odeme o2 INNER JOIN Siparis s2 ON s2.SiparisID = o2.SiparisID
                 WHERE s2.MusteriID = s.MusteriID);

-- S7 [A]: Aylık ciro ve değişim oranı (CTE, LAG)
WITH Aylik AS (
    SELECT DATEFROMPARTS(YEAR(SiparisTarihi), MONTH(SiparisTarihi), 1) AS Ay, SUM(Tutar) AS Ciro
    FROM vw_SatisDetay
    GROUP BY DATEFROMPARTS(YEAR(SiparisTarihi), MONTH(SiparisTarihi), 1)
)
SELECT Ay, Ciro,
       CAST(100.0 * (Ciro - LAG(Ciro) OVER (ORDER BY Ay)) / NULLIF(LAG(Ciro) OVER (ORDER BY Ay), 0) AS DECIMAL(10,2)) AS DegisimYuzde
FROM Aylik ORDER BY Ay;

-- S8 [A]: Her kategoride en çok ciro yapan 3 ürün (ROW_NUMBER)
SELECT KategoriAdi, UrunAdi, Ciro, Sira
FROM (SELECT KategoriAdi, UrunAdi, SUM(Tutar) AS Ciro,
             ROW_NUMBER() OVER (PARTITION BY KategoriAdi ORDER BY SUM(Tutar) DESC) AS Sira
      FROM vw_SatisDetay GROUP BY KategoriAdi, UrunAdi) t
WHERE Sira <= 3;

-- S9 [A]: 2025 - 2026 kategori karşılaştırması (CASE WHEN)
SELECT KategoriAdi,
       SUM(CASE WHEN YEAR(SiparisTarihi) = 2025 THEN Tutar ELSE 0 END) AS Ciro2025,
       SUM(CASE WHEN YEAR(SiparisTarihi) = 2026 THEN Tutar ELSE 0 END) AS Ciro2026
FROM vw_SatisDetay GROUP BY KategoriAdi;

-- S10 [A]: Bölgesel performans ve toplam ciro içindeki pay
SELECT BolgeAdi, COUNT(DISTINCT SiparisID) AS SiparisSayisi, SUM(Tutar) AS Ciro,
       CAST(100.0 * SUM(Tutar) / SUM(SUM(Tutar)) OVER () AS DECIMAL(5,2)) AS PayYuzde
FROM vw_SatisDetay GROUP BY BolgeAdi ORDER BY Ciro DESC;

-- S11 [A]: En sık birlikte satılan ürün çiftleri (self join, HAVING)
SELECT TOP 10 u1.UrunAdi AS Urun1, u2.UrunAdi AS Urun2, COUNT(*) AS BirlikteSayisi
FROM SiparisDetay a
INNER JOIN SiparisDetay b ON a.SiparisID = b.SiparisID AND a.UrunID < b.UrunID
INNER JOIN Urun u1 ON u1.UrunID = a.UrunID
INNER JOIN Urun u2 ON u2.UrunID = b.UrunID
GROUP BY u1.UrunAdi, u2.UrunAdi
HAVING COUNT(*) > 1
ORDER BY BirlikteSayisi DESC;

-- S12 [A]: 2025'te alışveriş yapıp 2026'da yapmayan müşteriler (IN / NOT IN)
SELECT MusteriID, Ad, Soyad FROM Musteri
WHERE MusteriID IN (SELECT MusteriID FROM Siparis WHERE YEAR(SiparisTarihi) = 2025)
  AND MusteriID NOT IN (SELECT MusteriID FROM Siparis WHERE YEAR(SiparisTarihi) = 2026);

-- S13 [A]: Müşteri segmentasyonu (CASE WHEN, View)
SELECT Ad, Soyad, SiparisSayisi, ToplamHarcama,
       CASE WHEN ToplamHarcama >= 150000 THEN N'VIP'
            WHEN ToplamHarcama >= 50000 THEN N'Sadık'
            WHEN ToplamHarcama > 0 THEN N'Standart'
            ELSE N'Pasif' END AS Segment
FROM vw_MusteriOzet ORDER BY ToplamHarcama DESC;

-- S14: Kritik stok ve aciliyet durumu (View, CASE WHEN)
SELECT *, CASE WHEN Miktar = 0 THEN N'Tükendi'
               WHEN Miktar < KritikSeviye / 2 THEN N'Acil'
               ELSE N'Takip' END AS Aciliyet
FROM vw_KritikStok ORDER BY Miktar;

-- S15: Ortalama sepeti genel ortalamadan yüksek şehirler (GROUP BY, HAVING, Subquery)
SELECT c.SehirAdi, AVG(o.Tutar) AS OrtalamaSepet
FROM Odeme o
INNER JOIN Siparis s ON s.SiparisID = o.SiparisID
INNER JOIN Musteri m ON m.MusteriID = s.MusteriID
INNER JOIN Sehir c ON c.SehirID = m.SehirID
GROUP BY c.SehirAdi
HAVING AVG(o.Tutar) > (SELECT AVG(Tutar) FROM Odeme);

-- S16: Tedarikçi analizi (LEFT JOIN, COUNT, MIN, MAX)
SELECT t.FirmaAdi, COUNT(ut.UrunID) AS UrunSayisi,
       MIN(ut.AlisFiyati) AS EnDusuk, MAX(ut.AlisFiyati) AS EnYuksek
FROM Tedarikci t LEFT JOIN UrunTedarikci ut ON ut.TedarikciID = t.TedarikciID
GROUP BY t.FirmaAdi;

-- S17: Çalışan performansı (3+ tablo, HAVING)
SELECT c.AdSoyad, d.DepoAdi, COUNT(o.OdemeID) AS SiparisSayisi, SUM(o.Tutar) AS Ciro
FROM Calisan c
INNER JOIN Depo d ON d.DepoID = c.DepoID
INNER JOIN Siparis s ON s.CalisanID = c.CalisanID
INNER JOIN Odeme o ON o.SiparisID = s.SiparisID
GROUP BY c.AdSoyad, d.DepoAdi
HAVING COUNT(o.OdemeID) > 10
ORDER BY Ciro DESC;

-- S18: Satış yapılan farklı şehirler (DISTINCT)
SELECT DISTINCT SehirAdi, BolgeAdi FROM vw_SatisDetay;
-- S19: 2026'da satış yapılan kategoriler (DISTINCT)
SELECT DISTINCT KategoriAdi FROM vw_SatisDetay WHERE SiparisTarihi >= '2026-01-01';
-- S20: Kullanılan ödeme yöntemleri (DISTINCT)
SELECT DISTINCT Yontem FROM Odeme;

-- S21: Adında 'Telefon' geçen ürünler (LIKE)
SELECT UrunAdi, BirimFiyat FROM Urun WHERE UrunAdi LIKE N'%Telefon%';

-- S22: Parametreli filtre örneği (BETWEEN) - uygulamada parametreler kullanıcıdan gelir
DECLARE @Bas DATE = '2026-06-01', @Bit DATE = '2026-06-30';
SELECT * FROM vw_SatisDetay WHERE SiparisTarihi BETWEEN @Bas AND @Bit ORDER BY SiparisTarihi;

-- S23: Dashboard KPI'ları (COUNT, SUM, AVG, MIN, MAX)
SELECT (SELECT COUNT(*) FROM Musteri) AS MusteriSayisi,
       (SELECT COUNT(*) FROM Urun) AS UrunSayisi,
       (SELECT COUNT(*) FROM Siparis) AS SiparisSayisi,
       (SELECT SUM(Tutar) FROM Odeme) AS ToplamCiro,
       (SELECT AVG(Tutar) FROM Odeme) AS OrtalamaSepet,
       (SELECT MIN(Tutar) FROM Odeme) AS EnKucukSiparis,
       (SELECT MAX(Tutar) FROM Odeme) AS EnBuyukSiparis,
       (SELECT COUNT(*) FROM vw_KritikStok) AS KritikStokSayisi;
GO

PRINT N'Kurulum ve tüm sorgular tamamlandı.';
GO