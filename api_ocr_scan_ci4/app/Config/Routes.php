<?php

use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */
$routes->get('/', 'Home::index');

$routes->group('api', ['filter' => 'apiKey'], static function ($routes): void {
    $routes->get('mahasiswa', 'Api\MahasiswaController::index');
    $routes->get('mahasiswa/(:segment)', 'Api\MahasiswaController::show/$1');
    $routes->get('log-scan', 'Api\LogScanController::index');
    $routes->post('log-scan', 'Api\LogScanController::create');
    $routes->get('presensi', 'Api\SyncPresensiController::index');
    $routes->post('presensi/sinkronisasi', 'Api\SyncPresensiController::create');
});
