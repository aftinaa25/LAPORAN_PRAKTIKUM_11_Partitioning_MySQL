-- PRAKTIKUM PARTISI, database siteko
-- Jalankan per blok di Shell XAMPP, screenshot sesuai label SS.
-- Semua percobaan memakai tabel salinan berawalan part_ (tabel asli tidak diubah).
use siteko;

-- SS1: kondisi awal
show tables;
select plugin_name, plugin_status from information_schema.plugins where plugin_name='partition';
show create table arsip_service\G

-- SS2: RANGE
create table part_service_range (
  id_service int auto_increment,
  no_nota varchar(20) not null,
  id_pelanggan int not null,
  total_biaya decimal(12,2) default 0,
  tanggal_masuk date not null,
  primary key (id_service, tanggal_masuk)
)
partition by range (year(tanggal_masuk)) (
  partition p2024 values less than (2025),
  partition p2025 values less than (2026),
  partition p2026 values less than (2027),
  partition pmax values less than maxvalue
);
insert into part_service_range
select id_service,no_nota,id_pelanggan,total_biaya,tanggal_masuk from service where tanggal_masuk is not null;
-- data contoh supaya tiap partisi terisi
insert into part_service_range values
(901,'CTH-901',1,100000,'2024-05-10'),(902,'CTH-902',1,150000,'2025-08-17'),
(903,'CTH-903',1,200000,'2026-12-20'),(904,'CTH-904',1,250000,'2027-01-05');
select * from part_service_range partition (p2026);

-- SS3: LIST COLUMNS
create table part_service_list (
  id_service int not null,
  no_nota varchar(20) not null,
  status varchar(20) not null,
  primary key (id_service, status)
)
partition by list columns (status) (
  partition p_proses values in ('diterima','diproses'),
  partition p_selesai values in ('selesai')
);
insert into part_service_list
select id_service,no_nota,status from service where status in ('diterima','diproses','selesai');
insert into part_service_list values (901,'CTH-901','diterima'),(902,'CTH-902','selesai');
select * from part_service_list partition (p_selesai);

-- SS4: RANGE COLUMNS
create table part_pembayaran_range (
  id_pembayaran int not null,
  id_service int not null,
  jumlah_bayar decimal(12,2) default 0,
  tanggal_bayar date not null,
  primary key (id_pembayaran, tanggal_bayar)
)
partition by range columns (tanggal_bayar) (
  partition p_lama values less than ('2026-12-01'),
  partition p_des values less than ('2027-01-01'),
  partition p_next values less than (maxvalue)
);
insert into part_pembayaran_range
select id_pembayaran,id_service,jumlah_bayar,tanggal_bayar from pembayaran where tanggal_bayar is not null;
insert into part_pembayaran_range values (901,901,100000,'2026-11-10'),(902,902,150000,'2026-12-20');
select * from part_pembayaran_range partition (p_des);

-- SS5: HASH dan LINEAR HASH
create table part_service_hash (
  id_service int not null,
  no_nota varchar(20) not null,
  id_teknisi int not null,
  primary key (id_service, id_teknisi)
) partition by hash (id_teknisi) partitions 4;
insert into part_service_hash select id_service,no_nota,id_teknisi from service;
insert into part_service_hash values (901,'CTH-901',1),(902,'CTH-902',2),(903,'CTH-903',3);
create table part_service_linear like part_service_hash;
insert into part_service_linear select * from part_service_hash;
alter table part_service_linear partition by linear hash (id_teknisi) partitions 4;
show create table part_service_linear\G

-- SS6: KEY
create table part_service_key (
  id_service int not null,
  no_nota varchar(20) not null,
  primary key (id_service, no_nota),
  unique (no_nota)
) partition by key (no_nota) partitions 3;
insert into part_service_key select id_service,no_nota from service;
insert into part_service_key values (901,'CTH-901'),(902,'CTH-902'),(903,'CTH-903');
select partition_name, table_rows from information_schema.partitions
where table_schema='siteko' and table_name='part_service_key';

-- SS7: SUBPARTITION
create table part_service_sub (
  id_service int not null,
  no_nota varchar(20) not null,
  tanggal_masuk date not null,
  primary key (id_service, tanggal_masuk)
)
partition by range (year(tanggal_masuk))
subpartition by hash (month(tanggal_masuk)) subpartitions 2 (
  partition p2026 values less than (2027),
  partition pmax values less than maxvalue
);
insert into part_service_sub
select id_service,no_nota,tanggal_masuk from service where tanggal_masuk is not null;
insert into part_service_sub values (901,'CTH-901','2026-11-10'),(902,'CTH-902','2026-12-20');
select partition_name, subpartition_name, table_rows from information_schema.partitions
where table_schema='siteko' and table_name='part_service_sub';

-- SS8: NULL masuk ke partisi paling bawah pada RANGE
create table part_uji_null (biaya int)
partition by range (biaya) (
  partition p0 values less than (100000),
  partition p1 values less than maxvalue
);
insert into part_uji_null values (null),(250000);
select * from part_uji_null partition (p0);

-- SS9: kelola partisi RANGE (pecah, hapus, kosongkan)
alter table part_service_range reorganize partition pmax into (
  partition p2027 values less than (2028),
  partition pmax values less than maxvalue
);
alter table part_service_range drop partition p2024;
alter table part_service_range truncate partition p2025;
show create table part_service_range\G

-- SS10: kelola LIST dan HASH
alter table part_service_list add partition (partition p_diambil values in ('diambil'));
insert into part_service_list select id_service,no_nota,status from service where status='diambil';
alter table part_service_hash add partition partitions 2;
alter table part_service_hash coalesce partition 3;
show create table part_service_list\G
show create table part_service_hash\G

-- SS11: tukar partisi dengan tabel biasa
create table part_arsip_2026 like part_service_range;
alter table part_arsip_2026 remove partitioning;
alter table part_service_range exchange partition p2026 with table part_arsip_2026;
select * from part_arsip_2026;
select * from part_service_range;

-- SS12: pemeliharaan
alter table part_service_range rebuild partition p2027;
alter table part_service_range analyze partition p2027;
alter table part_service_range check partition p2027;
alter table part_service_range optimize partition p2027;

-- SS13: informasi partisi
select table_name, partition_name, partition_method, table_rows
from information_schema.partitions
where table_schema='siteko' and partition_name is not null;

-- SS14: partition pruning (lihat kolom "partitions")
explain partitions select * from part_pembayaran_range where tanggal_bayar='2026-12-20';

-- SS15: batasan (dua perintah ini MEMANG harus error)
alter table service partition by hash (id_service) partitions 2;
create table part_uji_unik (id int primary key, no_nota varchar(20))
partition by key (no_nota) partitions 2;
