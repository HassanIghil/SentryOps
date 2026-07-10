<?php

namespace App\Http\Controllers;

use App\Models\Server;

class ServerController extends Controller
{
    public function index()
    {
        return Server::all();
    }

    public function show($id)
    {
        $server = Server::with('syncLogs')->findOrFail($id);

        return $server;
    }
}
