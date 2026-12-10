<?php

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

class CreateOfflineAttendanceTables extends Migration
{
    public function up()
    {
        $this->forge->addField([
            'local_id' => ['type' => 'VARCHAR', 'constraint' => 36],
            'nama_kelas' => ['type' => 'VARCHAR', 'constraint' => 100],
            'waktu_mulai' => ['type' => 'DATETIME'],
            'waktu_selesai' => ['type' => 'DATETIME', 'null' => true],
            'created_at' => ['type' => 'DATETIME', 'null' => true],
        ]);
        $this->forge->addKey('local_id', true);
        $this->forge->createTable('presensi_sesi', true);

        $this->forge->addField([
            'local_id' => ['type' => 'VARCHAR', 'constraint' => 36],
            'session_local_id' => ['type' => 'VARCHAR', 'constraint' => 36],
            'nim' => ['type' => 'VARCHAR', 'constraint' => 20],
            'waktu_scan' => ['type' => 'DATETIME'],
            'created_at' => ['type' => 'DATETIME', 'null' => true],
        ]);
        $this->forge->addKey('local_id', true);
        $this->forge->addUniqueKey(['session_local_id', 'nim'], 'uq_presensi_sesi_nim');
        $this->forge->addForeignKey('session_local_id', 'presensi_sesi', 'local_id', 'CASCADE', 'CASCADE');
        $this->forge->createTable('presensi_kehadiran', true);
    }

    public function down()
    {
        $this->forge->dropTable('presensi_kehadiran', true);
        $this->forge->dropTable('presensi_sesi', true);
    }
}
