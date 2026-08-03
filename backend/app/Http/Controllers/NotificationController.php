<?php

namespace App\Http\Controllers;

use App\Models\AppNotification;
use Illuminate\Http\Request;
use Inertia\Inertia;

class NotificationController extends Controller
{
    public function index(Request $request)
    {
        $notifications = AppNotification::with('server')
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->paginate(50)
            ->through(fn (AppNotification $n) => $this->payload($n));

        if ($request->wantsJson()) {
            return $notifications;
        }

        return Inertia::render('notifications', [
            'notifications' => $notifications,
            'unread_count' => AppNotification::where('is_read', false)->count(),
        ]);
    }

    public function markAllRead(Request $request)
    {
        AppNotification::query()->update(['is_read' => true]);

        return $this->respond($request);
    }

    public function clear(Request $request)
    {
        AppNotification::query()->delete();

        return $this->respond($request);
    }

    public function unreadCount()
    {
        return response()->json([
            'unread_count' => AppNotification::where('is_read', false)->count(),
        ]);
    }

    private function payload(AppNotification $n): array
    {
        return [
            'id' => $n->id,
            'type' => $n->type,
            'title' => $n->title,
            'body' => $n->body,
            'server_id' => $n->server_id,
            'hostname' => $n->server?->hostname,
            'run_id' => $n->run_id,
            'data' => $n->data,
            'is_read' => $n->is_read,
            'created_at' => $n->created_at?->toISOString(),
        ];
    }

    private function respond(Request $request)
    {
        if ($request->wantsJson()) {
            return response()->json(['ok' => true]);
        }

        return back();
    }
}
