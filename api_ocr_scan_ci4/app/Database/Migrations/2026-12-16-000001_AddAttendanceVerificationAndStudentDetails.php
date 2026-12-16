<?php

namespace App\Database\Migrations;

use CodeIgniter\Database\Migration;

class AddAttendanceVerificationAndStudentDetails extends Migration
{
    public function up()
    {
        // The uploaded database dump already has these profile columns. Add
        // them for installations created only from the older migrations.
        if (! $this->db->fieldExists('tempat_lahir', 'mahasiswa')) {
            $this->forge->addColumn('mahasiswa', [
                'tempat_lahir' => ['type' => 'VARCHAR', 'constraint' => 100, 'null' => true],
                'tanggal_lahir' => ['type' => 'DATE', 'null' => true],
            ]);
        } elseif (! $this->db->fieldExists('tanggal_lahir', 'mahasiswa')) {
            $this->forge->addColumn('mahasiswa', [
                'tanggal_lahir' => ['type' => 'DATE', 'null' => true],
            ]);
        }

        if (! $this->db->fieldExists('is_verified', 'presensi_kehadiran')) {
            $this->forge->addColumn('presensi_kehadiran', [
                'is_verified' => [
                    'type' => 'TINYINT',
                    'constraint' => 1,
                    'unsigned' => true,
                    'default' => 0,
                ],
            ]);
        }
        if (! $this->db->fieldExists('verified_at', 'presensi_kehadiran')) {
            $this->forge->addColumn('presensi_kehadiran', [
                'verified_at' => ['type' => 'DATETIME', 'null' => true],
            ]);
        }
    }

    public function down()
    {
        // Keep profile columns because they may have existed in the imported
        // database before this migration was installed.
        foreach (['verified_at', 'is_verified'] as $column) {
            if ($this->db->fieldExists($column, 'presensi_kehadiran')) {
                $this->forge->dropColumn('presensi_kehadiran', $column);
            }
        }
    }
}
