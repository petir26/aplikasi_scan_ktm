<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;

class MahasiswaController extends BaseController
{
    public function index()
    {
        $builder = db_connect()->table('mahasiswa')
            ->select('nim, nama_lengkap, prodi, fakultas, angkatan, status, updated_at');
        $updatedSince = trim((string) $this->request->getGet('updated_since'));
        if ($updatedSince !== '') {
            try {
                $since = new \DateTimeImmutable($updatedSince);
            } catch (\Throwable) {
                return $this->response->setStatusCode(400)->setJSON([
                    'status' => false, 'message' => 'Format updated_since harus berupa tanggal ISO 8601.', 'data' => null,
                ]);
            }
            $builder->where('updated_at >', $since->format('Y-m-d H:i:s'));
        }
        return $this->response->setJSON([
            'status' => true, 'message' => 'Data mahasiswa ditemukan', 'data' => $builder->orderBy('nim')->get()->getResultArray(),
        ]);
    }

    public function show(string $nim)
    {
        if (! preg_match('/^\d{8,15}$/', $nim)) {
            return $this->response->setStatusCode(400)->setJSON([
                'status' => false, 'message' => 'Format NIM tidak valid.', 'data' => null,
            ]);
        }

        $student = db_connect()->table('mahasiswa')
            ->select('nim, nama_lengkap, tempat_lahir, tanggal_lahir, prodi, fakultas, angkatan, status')
            ->where('nim', $nim)->get()->getRowArray();

        if ($student === null) {
            return $this->response->setStatusCode(404)->setJSON([
                'status' => false, 'message' => 'NIM tidak terdaftar dalam database', 'data' => null,
            ]);
        }

        return $this->response->setJSON([
            'status' => true, 'message' => 'Data mahasiswa ditemukan', 'data' => $student,
        ]);
    }
}
