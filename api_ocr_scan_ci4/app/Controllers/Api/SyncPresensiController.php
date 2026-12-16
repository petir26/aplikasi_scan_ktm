<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;
use DateTimeImmutable;

class SyncPresensiController extends BaseController
{
    public function index()
    {
        $sessionId = trim((string) $this->request->getGet('session_id'));
        if ($sessionId !== '' && ! preg_match('/^[a-f0-9-]{36}$/i', $sessionId)) {
            return $this->response->setStatusCode(400)->setJSON([
                'status' => false, 'message' => 'ID sesi tidak valid.', 'data' => null,
            ]);
        }

        $builder = db_connect()->table('presensi_sesi')
            ->select('local_id, nama_kelas, waktu_mulai, waktu_selesai, created_at');
        if ($sessionId !== '') $builder->where('local_id', $sessionId);
        $sessions = $builder->orderBy('waktu_mulai', 'DESC')->get()->getResultArray();

        foreach ($sessions as &$session) {
            $session['records'] = db_connect()->table('presensi_kehadiran a')
                ->select('a.local_id, a.nim, m.nama_lengkap, a.waktu_scan, a.is_verified, a.verified_at')
                ->join('mahasiswa m', 'm.nim = a.nim', 'left')
                ->where('a.session_local_id', $session['local_id'])
                ->orderBy('a.waktu_scan', 'ASC')
                ->get()->getResultArray();
        }
        unset($session);

        return $this->response->setJSON([
            'status' => true, 'message' => 'Data presensi ditemukan.', 'data' => $sessions,
        ]);
    }

    public function create()
    {
        $payload = $this->request->getJSON(true);
        $sessions = is_array($payload) ? ($payload['sessions'] ?? null) : null;
        if (! is_array($sessions)) {
            return $this->response->setStatusCode(422)->setJSON([
                'status' => false, 'message' => 'Payload sessions harus berupa array.', 'data' => null,
            ]);
        }
        if (isset($payload['mutations']) && ! is_array($payload['mutations'])) {
            return $this->response->setStatusCode(422)->setJSON([
                'status' => false, 'message' => 'Payload mutations harus berupa array.', 'data' => null,
            ]);
        }

        $db = db_connect();
        $sessionResults = [];
        $recordResults = [];
        $mutationResults = [];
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
                    $verificationProvided = array_key_exists('is_verified', $record);
                    $isVerified = filter_var($record['is_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
                    $verifiedAtValue = $record['verified_at'] ?? null;
                    $verifiedAt = $isVerified && is_string($verifiedAtValue) && $verifiedAtValue !== ''
                        ? $this->mysqlDate($verifiedAtValue)
                        : ($isVerified ? gmdate('Y-m-d H:i:s') : null);
                    $knownStudent = $db->table('mahasiswa')->where('nim', $nim)->countAllResults() > 0;
                    if (! $knownStudent) {
                        $recordResults[] = ['local_id' => $recordId, 'status' => 'rejected', 'message' => 'NIM tidak ditemukan pada data mahasiswa server.'];
                        continue;
                    }
                    $existingById = $db->table('presensi_kehadiran')->where('local_id', $recordId)->get()->getRowArray();
                    $existingByStudent = $db->table('presensi_kehadiran')
                        ->where(['session_local_id' => $sessionId, 'nim' => $nim])->get()->getRowArray();
                    if ($existingById !== null && $existingById['session_local_id'] !== $sessionId) {
                        $recordResults[] = ['local_id' => $recordId, 'status' => 'rejected', 'message' => 'ID catatan sudah digunakan pada sesi lain.'];
                        continue;
                    }
                    if ($existingById !== null) {
                        $update = ['nim' => $nim, 'waktu_scan' => $scanTime];
                        if ($verificationProvided) {
                            $update['is_verified'] = $isVerified ? 1 : 0;
                            $update['verified_at'] = $verifiedAt;
                        }
                        $db->table('presensi_kehadiran')->where('local_id', $recordId)->update($update);
                    } elseif ($existingByStudent === null) {
                        $db->table('presensi_kehadiran')->insert([
                            'local_id' => $recordId, 'session_local_id' => $sessionId,
                            'nim' => $nim, 'waktu_scan' => $scanTime,
                            'is_verified' => $isVerified ? 1 : 0,
                            'verified_at' => $verifiedAt,
                        ]);
                    } elseif ($verificationProvided) {
                        // Preserve the unique (session, NIM) key if a repeated
                        // local scan arrives with a regenerated record ID.
                        $db->table('presensi_kehadiran')
                            ->where('local_id', $existingByStudent['local_id'])
                            ->update([
                                'is_verified' => $isVerified ? 1 : 0,
                                'verified_at' => $verifiedAt,
                            ]);
                    }
                    $recordResults[] = ['local_id' => $recordId, 'status' => 'synced', 'message' => null];
                }
            }
            foreach (($payload['mutations'] ?? []) as $mutation) {
                if (! is_array($mutation)) continue;
                $operationId = trim((string) ($mutation['operation_id'] ?? ''));
                $entityType = (string) ($mutation['entity_type'] ?? '');
                $entityId = trim((string) ($mutation['entity_local_id'] ?? ''));
                $operation = (string) ($mutation['operation'] ?? '');
                $values = $mutation['payload'] ?? null;
                $result = [
                    'operation_id' => $operationId,
                    'entity_type' => $entityType,
                    'entity_local_id' => $entityId,
                    'operation' => $operation,
                ];

                if (! preg_match('/^[a-f0-9-]{36}$/i', $operationId)
                    || ! preg_match('/^[a-f0-9-]{36}$/i', $entityId)
                    || ! is_array($values)) {
                    $mutationResults[] = $result + [
                        'status' => 'rejected', 'message' => 'Data perubahan tidak valid.',
                    ];
                    continue;
                }

                if ($operation === 'update_session' && $entityType === 'session') {
                    $name = trim((string) ($values['nama_kelas'] ?? ''));
                    if ($name === '' || mb_strlen($name) > 100) {
                        $mutationResults[] = $result + [
                            'status' => 'rejected', 'message' => 'Nama sesi harus diisi (maksimal 100 karakter).',
                        ];
                        continue;
                    }
                    $endValue = $values['waktu_selesai'] ?? null;
                    try {
                        $end = $endValue === null || $endValue === ''
                            ? null
                            : $this->mysqlDate((string) $endValue);
                    } catch (\InvalidArgumentException $error) {
                        $mutationResults[] = $result + [
                            'status' => 'rejected', 'message' => $error->getMessage(),
                        ];
                        continue;
                    }
                    $db->table('presensi_sesi')->where('local_id', $entityId)
                        ->update(['nama_kelas' => $name, 'waktu_selesai' => $end]);
                    $exists = $db->table('presensi_sesi')->where('local_id', $entityId)->countAllResults() > 0;
                    $mutationResults[] = $result + ($exists
                        ? ['status' => 'synced', 'message' => null]
                        : ['status' => 'rejected', 'message' => 'Sesi presensi tidak ditemukan di server.']);
                    continue;
                }

                if ($operation === 'delete_session' && $entityType === 'session') {
                    // Deleting an already absent session is treated as success so
                    // retrying a previously accepted request stays idempotent.
                    $db->table('presensi_sesi')->where('local_id', $entityId)->delete();
                    $mutationResults[] = $result + ['status' => 'synced', 'message' => null];
                    continue;
                }

                if ($operation === 'delete_attendance' && $entityType === 'attendance') {
                    $sessionId = trim((string) ($mutation['session_local_id'] ?? ''));
                    $attendance = $db->table('presensi_kehadiran')
                        ->where(['local_id' => $entityId, 'session_local_id' => $sessionId])
                        ->get()->getRowArray();
                    if ($attendance !== null) {
                        $db->table('presensi_kehadiran')->where('local_id', $entityId)->delete();
                    }
                    $mutationResults[] = $result + ['status' => 'synced', 'message' => null];
                    continue;
                }

                $mutationResults[] = $result + [
                    'status' => 'rejected', 'message' => 'Jenis perubahan tidak didukung.',
                ];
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
            'data' => [
                'sessions' => $sessionResults,
                'records' => $recordResults,
                'mutations' => $mutationResults,
            ],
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
