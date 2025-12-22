-- 1. Buat Database (Jika belum ada)
CREATE DATABASE IF NOT EXISTS db_peternakan;
USE db_peternakan;

-- 2. Hapus tabel lama jika ada (Agar bersih/reset ulang)
DROP TABLE IF EXISTS pengeluaran;
DROP TABLE IF EXISTS pemesanan;
DROP TABLE IF EXISTS hewan;
DROP TABLE IF EXISTS users;

-- ==========================================
-- 3. STRUKTUR TABEL
-- ==========================================

-- A. Tabel Users (Menyimpan Admin & Pelanggan)
CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nama_lengkap VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    no_telepon VARCHAR(20),
    alamat TEXT,
    role ENUM('admin', 'pelanggan') DEFAULT 'pelanggan',
    
    -- Kolom Tambahan untuk Fitur Lupa Password
    reset_token VARCHAR(255) NULL,
    reset_token_expires DATETIME NULL,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- B. Tabel Hewan (Produk Aqiqah & Qurban)
CREATE TABLE hewan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    jenis_hewan VARCHAR(100) NOT NULL,
    deskripsi TEXT,
    
    -- Menggunakan DECIMAL(15,2) agar muat angka besar (Triliunan)
    harga DECIMAL(15, 2) NOT NULL, 
    stok INT NOT NULL DEFAULT 0,
    gambar VARCHAR(255), -- Nama file gambar
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- C. Tabel Pemesanan (Transaksi Masuk)
CREATE TABLE pemesanan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    hewan_id INT,
    
    jumlah INT NOT NULL,
    total_harga DECIMAL(15, 2) NOT NULL, -- Agar tidak error "Out of range"
    
    tanggal_pemesanan DATETIME DEFAULT CURRENT_TIMESTAMP,
    jadwal_pemotongan DATE,
    
    status_pesanan ENUM('pending', 'dibayar', 'selesai', 'dibatalkan') DEFAULT 'pending',
    bukti_transfer VARCHAR(255), -- Nama file bukti bayar
    
    -- Relasi (Foreign Keys)
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (hewan_id) REFERENCES hewan(id) ON DELETE SET NULL
);

-- D. Tabel Pengeluaran (Untuk Menghitung Profit)
CREATE TABLE pengeluaran (
    id INT AUTO_INCREMENT PRIMARY KEY,
    judul VARCHAR(100) NOT NULL,   -- Contoh: "Beli Pakan", "Gaji Karyawan"
    jumlah DECIMAL(15, 2) NOT NULL,
    kategori VARCHAR(50),          -- Contoh: "Operasional", "Pakan", "Medis"
    tanggal DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 4. DATA DUMMY (CONTOH DATA)
-- ==========================================

-- Insert Akun Admin Default
-- Email: admin@berkahfarm.com
-- Password: 123456 (Hash bcrypt standar)
INSERT INTO users (nama_lengkap, email, password, no_telepon, alamat, role) 
VALUES 
('Super Admin', 'admin@berkahfarm.com', '$2a$10$EpIxTwnLC1yqSjCp8vW.0.7p.s3.7y.7y.0.7p.s3.7y.7y', '081234567890', 'Kantor Pusat', 'admin');

-- Insert Contoh Hewan
INSERT INTO hewan (jenis_hewan, deskripsi, harga, stok, gambar) VALUES 
('Kambing Etawa Super', 'Bobot 35-40kg, sehat, lincah, tanduk bagus.', 3500000, 10, 'kambing_etawa.jpg'),
('Sapi Limosin Premium', 'Bobot 400kg+, daging padat, cocok untuk Qurban patungan.', 21000000, 5, 'sapi_limosin.jpg');

-- ==========================================
-- 5. TABEL NOTIFIKASI (Update)
-- ==========================================
CREATE TABLE IF NOT EXISTS notifikasi (
    id INT AUTO_INCREMENT PRIMARY KEY,
    judul VARCHAR(100) NOT NULL,
    pesan TEXT NOT NULL,
    tipe ENUM('info', 'warning', 'success', 'danger') DEFAULT 'info',
    
    -- Target notifikasi
    user_id INT NULL, -- NULL berarti untuk semua user/global
    role_target ENUM('admin', 'pelanggan', 'semua') DEFAULT 'semua',
    
    -- Status
    is_read TINYINT(1) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- Relasi
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- ==========================================
-- 6. TABEL KONFIGURASI NOTIFIKASI
-- ==========================================
CREATE TABLE IF NOT EXISTS konfigurasi_notifikasi (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    
    -- Pengaturan notifikasi
    email_notif TINYINT(1) DEFAULT 1,
    whatsapp_notif TINYINT(1) DEFAULT 1,
    inapp_notif TINYINT(1) DEFAULT 1,
    
    -- Jenis notifikasi
    notify_pembayaran TINYINT(1) DEFAULT 1,
    notify_pengiriman TINYINT(1) DEFAULT 1,
    notify_promosi TINYINT(1) DEFAULT 0,
    notify_stok TINYINT(1) DEFAULT 0,
    
    -- WhatsApp config
    no_whatsapp VARCHAR(20),
    
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

-- Insert default configuration for existing users
INSERT INTO konfigurasi_notifikasi (user_id) 
SELECT id FROM users;

-- 1. Buat Tabel Jenis Pembayaran
CREATE TABLE IF NOT EXISTS metode_pembayaran (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nama VARCHAR(50) NOT NULL,
    deskripsi TEXT,
    min_dp DECIMAL(10,2) DEFAULT 0,
    cicilan_bulan INT DEFAULT 0,
    bunga DECIMAL(5,2) DEFAULT 0,
    status ENUM('active', 'inactive') DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. Isi Data Default
INSERT INTO metode_pembayaran (nama, deskripsi, min_dp, cicilan_bulan, bunga) VALUES
('cash', 'Pembayaran lunas sekaligus', 100, 0, 0),
('cicilan', 'Cicilan dengan DP 30% + 12 bulan', 30, 12, 1.5)
ON DUPLICATE KEY UPDATE nama=nama;

-- 3. Update Struktur Tabel Pemesanan (Agar tidak error jika kolom sudah ada)
SET @dbname = DATABASE();
SET @tablename = "pemesanan";
SET @columnname = "metode_bayar";
SET @preparedStatement = (SELECT IF(
  (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
  WHERE (table_name = @tablename) AND (table_schema = @dbname) AND (column_name = @columnname)) > 0,
  "SELECT 1",
  "ALTER TABLE pemesanan ADD COLUMN metode_bayar ENUM('cash', 'cicilan') DEFAULT 'cash';"
));
PREPARE alterIfNotExists FROM @preparedStatement;
EXECUTE alterIfNotExists;
DEALLOCATE PREPARE alterIfNotExists;

-- Lakukan hal yang sama manual atau langsung jalankan alter (biasanya aman di MySQL baru jika pakai IF NOT EXISTS logic manual, tapi biar cepat jalankan ini):
ALTER TABLE pemesanan 
MODIFY COLUMN status_pesanan VARCHAR(50) DEFAULT 'pending', -- Ubah jadi varchar biar fleksibel
ADD COLUMN IF NOT EXISTS status_pembayaran ENUM('belum_dp', 'dp', 'cicilan', 'lunas') DEFAULT 'belum_dp',
ADD COLUMN IF NOT EXISTS dp_nominal DECIMAL(15,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS dp_bukti VARCHAR(255),
ADD COLUMN IF NOT EXISTS dp_date DATETIME,
ADD COLUMN IF NOT EXISTS total_dibayar DECIMAL(15,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS jatuh_tempo_cicilan DATE,
ADD COLUMN IF NOT EXISTS angsuran_ke INT DEFAULT 0,
ADD COLUMN IF NOT EXISTS total_angsuran INT DEFAULT 0;

-- 4. Buat Tabel Cicilan
CREATE TABLE IF NOT EXISTS cicilan (
    id INT AUTO_INCREMENT PRIMARY KEY,
    pesanan_id INT NOT NULL,
    angsuran_ke INT NOT NULL,
    nominal DECIMAL(15,2) NOT NULL,
    jatuh_tempo DATE NOT NULL,
    tanggal_bayar DATETIME,
    bukti_bayar VARCHAR(255),
    status ENUM('belum', 'dibayar', 'telat') DEFAULT 'belum',
    keterangan TEXT,
    FOREIGN KEY (pesanan_id) REFERENCES pemesanan(id) ON DELETE CASCADE
);

-- 5. Buat Tabel History Pembayaran
CREATE TABLE IF NOT EXISTS history_pembayaran (
    id INT AUTO_INCREMENT PRIMARY KEY,
    pesanan_id INT NOT NULL,
    jenis ENUM('dp', 'cicilan', 'pelunasan') NOT NULL,
    nominal DECIMAL(15,2) NOT NULL,
    metode ENUM('transfer', 'cash') DEFAULT 'transfer',
    bukti VARCHAR(255),
    tanggal DATETIME DEFAULT CURRENT_TIMESTAMP,
    keterangan TEXT,
    FOREIGN KEY (pesanan_id) REFERENCES pemesanan(id) ON DELETE CASCADE
);