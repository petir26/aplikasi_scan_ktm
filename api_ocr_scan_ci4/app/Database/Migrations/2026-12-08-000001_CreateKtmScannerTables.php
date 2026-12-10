<?php

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

class CreateKtmScannerTables extends Migration
{
    public function up()
    {
        $this->forge->addField([
            'nim' => ['type' => 'VARCHAR', 'constraint' => 20],
            'nama_lengkap' => ['type' => 'VARCHAR', 'constraint' => 100],
            'prodi' => ['type' => 'VARCHAR', 'constraint' => 100],
            'fakultas' => ['type' => 'VARCHAR', 'constraint' => 100],
            'angkatan' => ['type' => 'SMALLINT', 'unsigned' => true],
            'status' => ['type' => 'ENUM', 'constraint' => ['Aktif', 'Cuti', 'Lulus'], 'default' => 'Aktif'],
            'created_at' => ['type' => 'DATETIME', 'null' => true],
            'updated_at' => ['type' => 'DATETIME', 'null' => true],
        ]);
        $this->forge->addKey('nim', true);
        $this->forge->createTable('mahasiswa', true);

        $this->forge->addField([
            'id' => ['type' => 'INT', 'unsigned' => true, 'auto_increment' => true],
            'nim' => ['type' => 'VARCHAR', 'constraint' => 20],
            'nama_sesi' => ['type' => 'VARCHAR', 'constraint' => 100],
            'waktu_scan' => ['type' => 'DATETIME', 'null' => true, 'default' => null],
        ]);
        $this->forge->addKey('id', true);
        $this->forge->addForeignKey('nim', 'mahasiswa', 'nim', 'CASCADE', 'CASCADE');
        $this->forge->createTable('riwayat_scan', true);
    }

    public function down()
    {
        $this->forge->dropTable('riwayat_scan', true);
        $this->forge->dropTable('mahasiswa', true);
    }
}
