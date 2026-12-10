<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;
use DateTimeImmutable;

class SyncPresensiController extends BaseController
{
    public function create()
    {
        $payload = $this->request->getJSON(true);
        $sessions = is_array($payload) ? ($payload['sessions'] ?? null) : null;
        if (! is_array($sessions)) {
            return $this->response->setStatusCode(422)->setJSON([
                'status' => false, 'message' => 'Payload sessions harus berupa array.', 'data' => null,
            ]);
        }

        $db = db_connect();
        $sessionResults = [];
        $recordResults = [];
        $db->transBegin();
        try {
            foreach ($sessions as $session) {
                if (! is_array($session)) continue;
                $sessionId = trim((string) ($session['local_id'] ?? ''));
                $name = trim((string) ($session['nama_kelas'] ?? ''));
                if (! preg_match('/^[a-f0-9-]{36}$/i', $sessionId) || $name === '' || mb_strlen($name) > 100) {
                    throw new \InvalidArgumentException('ID atau nama sesi tidak valid.');
                }
                $start = $this->mysqlDate((string) ($session['waktu_mulai'] ?? ''));
                $endValue = $session['waktu_selesai'] ?? null;
                $end = $endValue === null || $endValue === '' ? null : $this->mysqlDate((string) $endValue);

                $existingSession = $db->table('presensi_sesi')->where('local_id', $sessionId)->get()->getRowArray();
                if ($existingSession === null) {
                    $db->table('presensi_sesi')->insert([
                        'local_id' => $sessionId, 'nama_kelas' => $name,
                        'waktu_mulai' => $start, 'waktu_selesai' => $end,
                    ]);
                } elseif ($end !== null && $existingSession['waktu_selesai'] === null) {
                    $db->table('presensi_sesi')->where('local_id', $sessionId)->update(['waktu_selesai' => $end]);
                }
                $sessionResults[] = ['local_id' => $sessionId, 'status' => 'synced'];

                foreach (($session['records'] ?? []) as $record) {
                    if (! is_array($record)) continue;
                    $recordId = trim((string) ($record['local_id'] ?? ''));
                    $nim = trim((string) ($record['nim'] ?? ''));
                    if (! preg_match('/^[a-f0-9-]{36}$/i', $recordId) || ! preg_match('/^\d{8,15}$/', $nim)) {
                        $recordResults[] = ['local_id' => $recordId, 'status' => 'rejected', 'message' => 'ID catatan atau format NIM tidak valid.'];
                        continue;
                    }
                    $scanTime = $this->mysqlDate((string) ($record['waktu_scan'] ?? ''));
                    $knownStudent = $db->table('mahasiswa')->where('nim', $nim)->countAllResults() > 0;
                    if (! $knownStudent) {
                        $recordResults[] = ['local_id' => $recordId, 'status' => 'rejected', 'message' => 'NIM tidak ditemukan pada data mahasiswa server.'];
                        continue;
                    }
                    $sameId = $db->table('presensi_kehadiran')->where('local_id', $recordId)->countAllResults() > 0;
                    $sameStudent = $db->table('presensi_kehadiran')->where(['session_local_id' => $sessionId, 'nim' => $nim])->countAllResults() > 0;
                    if (! $sameId && ! $sameStudent) {
                        $db->table('presensi_kehadiran')->insert([
                            'local_id' => $recordId, 'session_local_id' => $sessionId,
                            'nim' => $nim, 'waktu_scan' => $scanTime,
                        ]);
                    }
                    $recordResults[] = ['local_id' => $recordId, 'status' => 'synced', 'message' => null];
                }
            }
            if ($db->transStatus() === false) throw new \RuntimeException('Gagal menyimpan sinkronisasi presensi.');
            $db->transCommit();
        } catch (\Throwable $error) {
            $db->transRollback();
            return $this->response->setStatusCode($error instanceof \InvalidArgumentException ? 422 : 500)->setJSON([
                'status' => false, 'message' => $error->getMessage(), 'data' => null,
            ]);
        }

        return $this->response->setJSON([
            'status' => true, 'message' => 'Sinkronisasi presensi selesai.',
            'data' => ['sessions' => $sessionResults, 'records' => $recordResults],
        ]);
    }

    private function mysqlDate(string $value): string
    {
        try {
            return (new DateTimeImmutable($value))->format('Y-m-d H:i:s');
        } catch (\Throwable) {
            throw new \InvalidArgumentException('Waktu harus berupa tanggal ISO 8601 yang valid.');
        }
    }
}
