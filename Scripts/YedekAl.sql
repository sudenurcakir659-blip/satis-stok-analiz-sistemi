-- Önce TumKodlar.sql çalıştırılmış olmalı. Dosya SQL Server'ın varsayılan yedek klasörüne yazılır.
BACKUP DATABASE SatisStokAnalizDB TO DISK = N'Database.bak' WITH INIT, FORMAT;
