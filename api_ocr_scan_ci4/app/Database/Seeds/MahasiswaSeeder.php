<?php

namespace App\Database\Seeds;

use CodeIgniter\Database\Seeder;

class MahasiswaSeeder extends Seeder
{
    public function run()
    {
        $rows = [
            ['nim' => '2411016210011', 'nama_lengkap' => 'Ahmad Fauzan', 'prodi' => 'Ilmu Komputer', 'fakultas' => 'Matematika dan Ilmu Pengetahuan Alam', 'angkatan' => 2024, 'status' => 'Aktif'],
            ['nim' => '2311016120005', 'nama_lengkap' => 'Siti Rahmawati', 'prodi' => 'Sistem Informasi', 'fakultas' => 'Matematika dan Ilmu Pengetahuan Alam', 'angkatan' => 2023, 'status' => 'Aktif'],
        ];
        foreach ($rows as $row) {
            if (! $this->db->table('mahasiswa')->where('nim', $row['nim'])->countAllResults()) {
                $this->db->table('mahasiswa')->insert($row);
            }
        }
    }
}
