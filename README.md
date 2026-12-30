# Satış ve Stok Analiz Sistemi

SQL Server + Python Flask ile hazırlanmış dönem projesi örneğidir.

## İçerik
- SQL Server veritabanı kurulum dosyası: `TumKodlar.sql`
- Flask web uygulaması: `SourceCode/app.py`
- Ürün ekleme, listeleme, arama, güncelleme ve silme
- Müşteri ekleme, listeleme, arama ve silme
- Stok durumu ekranı
- Dinamik KPI ve 5 grafik içeren dashboard
- Sipariş ekleme (stok kontrolü) ve tarih/durum filtresi
- Müşteri güncelleme
- 23 SQL sorgusu (TumKodlar.sql dosyasından okunur)

## 1. Gereksinimler
- Windows 10/11
- Python 3.10 veya üzeri
- Microsoft SQL Server
- SQL Server Management Studio (SSMS)
- Microsoft ODBC Driver 18 for SQL Server

## 2. Veritabanını kurma
1. SSMS'i açın ve SQL Server'a bağlanın.
2. `TumKodlar.sql` dosyasını açın.
3. Dosyanın tamamını çalıştırın (F5).
4. Script aynı isimli `SatisStokAnalizDB` veritabanı varsa silip yeniden oluşturur. Mevcut veritabanınızdaki veriler silinir; önce yedek alın.

## 3. Python ortamını kurma
Proje klasöründe PowerShell açın:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r SourceCode/requirements.txt
```

## 4. Bağlantı ayarları
`SourceCode/.env.example` dosyasını `.env` olarak kopyalayın. Windows kimlik doğrulaması kullanıyorsanız `DB_TRUSTED_CONNECTION=yes` bırakın. `DB_SERVER` değerini SQL Server kurulumunuza göre ayarlayın. Örnekler:
- `localhost`
- `.\SQLEXPRESS`
- `localhost,1433`

Uygulama ortam değişkenlerini okur. PowerShell'de örnek:

```powershell
$env:DB_SERVER=".\SQLEXPRESS"
$env:DB_NAME="SatisStokAnalizDB"
$env:DB_DRIVER="ODBC Driver 18 for SQL Server"
$env:DB_TRUSTED_CONNECTION="yes"
```

`.env` dosyasını otomatik yüklemek için isterseniz `python-dotenv` ekleyip `load_dotenv()` kullanabilirsiniz. Varsayılan kodda ortam değişkenleri kullanılır.

## 5. Uygulamayı çalıştırma
```powershell
python SourceCode/app.py
```
Tarayıcıdan `http://127.0.0.1:5000` adresini açın.

## Ekranlar
- `/` Dashboard
- `/urunler` Ürün yönetimi
- `/musteriler` Müşteri yönetimi
- `/stok` Stok takibi
- `/raporlar` SQL raporları

## Önemli notlar
- Kullanıcı girdileri parametreli SQL ile işlenir.
- Bu proje eğitim amaçlıdır. Gerçek kullanıma açmadan önce kimlik doğrulama, yetkilendirme, CSRF koruması, üretim sunucusu ve güvenli gizli anahtar yönetimi eklenmelidir.
- SQL dosyasındaki örnek kayıtlar sentetiktir; gerçek müşteri verisi değildir.
- `TumKodlar.sql` içinde veritabanı yeniden oluşturulduğundan, çalıştırmadan önce yedek alın.

## Belgeler
- ER_Diagram.pdf
- Project_Report.pdf / .docx
- Test_Senaryolari.docx

## Klasörler
- SourceCode/: web uygulaması
- Scripts/YedekAl.sql: SSMS ile Database.bak alır
- Scripts/veri_aktar.py: tabloları Data/ klasörüne CSV olarak aktarır (`python Scripts/veri_aktar.py`)
- Data/: sentetik veri setinin CSV dosyaları
