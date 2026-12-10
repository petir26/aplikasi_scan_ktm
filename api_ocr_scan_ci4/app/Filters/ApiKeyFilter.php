<?php

namespace App\Filters;

use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

class ApiKeyFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        $expected = (string) env('API_KEY', 'dev-ktm-scanner-key');
        $provided = $request instanceof IncomingRequest ? (string) $request->getHeaderLine('X-API-KEY') : '';
        if ($expected === '' || ! hash_equals($expected, $provided)) {
            return service('response')->setStatusCode(401)->setJSON([
                'status' => false, 'message' => 'API key tidak valid.', 'data' => null,
            ]);
        }
        return null;
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
    }
}
