<?php

namespace App\Http\Controllers;

use App\Models\AiFeedback;
use App\Models\AiPerformance;
use App\Models\AiRecommendation;
use App\Models\AlertThreshold;
use App\Models\AnomalyWhitelist;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;

class AiRecommendationController extends Controller
{
    public function index(Request $request)
    {
        $query = AiRecommendation::with('server');

        if ($request->filled('server_id')) {
            $query->where('server_id', $request->integer('server_id'));
        }

        if ($request->filled('status')) {
            $query->where('status', $request->string('status'));
        }

        if ($request->filled('type')) {
            $query->where('recommendation_type', $request->string('type'));
        }

        return $query->orderBy('created_at', 'desc')->paginate(50);
    }

    public function apply($id)
    {
        $recommendation = $this->findByHash($id);

        abort_if($recommendation->status !== 'pending', 422, 'Recommendation already processed.');

        $metadata = $recommendation->metadata ?? [];

        if ($recommendation->recommendation_type === 'create_threshold') {
            $metric = $metadata['metric'] ?? null;

            if ($metric) {
                $exists = AlertThreshold::where('server_id', $recommendation->server_id)
                    ->where('metric', $metric)
                    ->exists();

                if (! $exists) {
                    AlertThreshold::create([
                        'server_id' => $recommendation->server_id,
                        'metric' => $metadata['metric'] ?? 'unknown',
                        'operator' => $metadata['operator'] ?? 'gt',
                        'value' => $metadata['value'] ?? 0,
                        'ai_recommended' => true,
                        'is_active' => true,
                    ]);
                }
            } else {
                AlertThreshold::create([
                    'server_id' => $recommendation->server_id,
                    'metric' => 'unknown',
                    'operator' => 'gt',
                    'value' => 0,
                    'ai_recommended' => true,
                    'is_active' => true,
                ]);
            }
        }

        $recommendation->update([
            'status' => 'applied',
            'applied_at' => now(),
            'applied_by' => Auth::id(),
        ]);

        return response()->json($recommendation->fresh()->load('server'));
    }

    public function ignore($id)
    {
        $recommendation = $this->findByHash($id);

        abort_if($recommendation->status !== 'pending', 422, 'Recommendation already processed.');

        $recommendation->update([
            'status' => 'ignored',
            'ignored_at' => now(),
        ]);

        return response()->json($recommendation->fresh()->load('server'));
    }

    public function feedback(Request $request, $id)
    {
        $recommendation = $this->findByHash($id);

        $data = $request->validate([
            'rating' => ['nullable', 'integer', 'min:1', 'max:5'],
            'comment' => ['nullable', 'string', 'max:1000'],
            'was_helpful' => ['nullable', 'boolean'],
        ]);

        $feedback = AiFeedback::updateOrCreate(
            [
                'recommendation_id' => $recommendation->id,
                'user_id' => Auth::id(),
            ],
            $data
        );

        return response()->json($feedback, 201);
    }

    public function performance()
    {
        return AiPerformance::orderBy('date', 'desc')->paginate(30);
    }

    public function whitelist(Request $request)
    {
        $data = $request->validate([
            'server_id' => ['required', 'exists:servers,id'],
            'metric' => ['required', 'string', 'max:255'],
            'operator' => ['required', 'string', 'max:10'],
            'value' => ['required', 'numeric'],
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        $entry = AnomalyWhitelist::create([
            'server_id' => $data['server_id'],
            'metric' => $data['metric'],
            'operator' => $data['operator'],
            'value' => $data['value'],
            'reason' => $data['reason'] ?? null,
            'created_by' => Auth::id(),
        ]);

        return response()->json($entry, 201);
    }

    public function removeWhitelist($id)
    {
        $entry = AnomalyWhitelist::findOrFail($id);
        $entry->delete();

        return response()->noContent();
    }

    private function findByHash(string $id): AiRecommendation
    {
        $rec = AiRecommendation::where('recommendation_hash', $id)->first();
        if ($rec) return $rec;
        return AiRecommendation::findOrFail($id);
    }
}
