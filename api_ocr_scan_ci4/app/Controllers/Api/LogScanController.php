<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;

class LogScanController extends BaseController
{
    public function create()
    {
        $payload = $this->request->getJSON(true);
        if (! is_array($payload)) {
            return $this->response->setStatusCode(400)->setJSON([
                'status' => false, 'message' => 'Body harus berupa JSON.',
            ]);
        }
        $nim = trim((string) ($payload['nim'] ?? ''));
        $session = trim((string) ($payload['nama_sesi'] ?? ''));
        if (! preg_match('/^\d{8,15}$/', $nim) || $session === '' || mb_strlen($session) > 100) {
            return $this->response->setStatusCode(422)->setJSON([
                'status' => false, 'message' => 'NIM atau nama_sesi tidak valid.',
            ]);
        }
        $db = db_connect();
        if (! $db->table('mahasiswa')->where('nim', $nim)->countAllResults()) {
            return $this->response->setStatusCode(404)->setJSON([
                'status' => false, 'message' => 'NIM tidak terdaftar dalam database.',
            ]);
        }
        $db->table('riwayat_scan')->insert(['nim' => $nim, 'nama_sesi' => $session]);
        return $this->response->setStatusCode(201)->setJSON([
            'status' => true, 'message' => 'Riwayat pemindaian berhasil disimpan',
        ]);
    }

    public function index()
    {
        $builder = db_connect()->table('riwayat_scan r')
            ->select('r.id, r.nim, m.nama_lengkap, m.prodi, r.nama_sesi, r.waktu_scan')
            ->join('mahasiswa m', 'm.nim = r.nim');
        $session = trim((string) $this->request->getGet('sesi'));
        if ($session !== '') $builder->where('r.nama_sesi', $session);
        $rows = $builder->orderBy('r.waktu_scan', 'DESC')->get()->getResultArray();
        return $this->response->setJSON([
            'status' => true, 'message' => 'Data riwayat ditemukan', 'data' => $rows,
        ]);
    }
}
