<?php

namespace App\Http\Controllers;

use App\Models\AlertThreshold;
use Illuminate\Http\Request;

class AlertThresholdController extends Controller
{
    public function index()
    {
        return AlertThreshold::with('server')->get();
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'server_id' => ['required', 'exists:servers,id'],
            'metric' => ['required', 'string', 'max:255'],
            'operator' => ['required', 'string', 'max:10'],
            'value' => ['required', 'numeric'],
            'ai_recommended' => ['boolean'],
            'is_active' => ['boolean'],
        ]);

        $threshold = AlertThreshold::create($data);

        return response()->json($threshold, 201);
    }

    public function show($id)
    {
        return AlertThreshold::with('server')->findOrFail($id);
    }

    public function update(Request $request, $id)
    {
        $threshold = AlertThreshold::findOrFail($id);

        $data = $request->validate([
            'server_id' => ['exists:servers,id'],
            'metric' => ['string', 'max:255'],
            'operator' => ['string', 'max:10'],
            'value' => ['numeric'],
            'ai_recommended' => ['boolean'],
            'is_active' => ['boolean'],
        ]);

        $threshold->update($data);

        return response()->json($threshold);
    }

    public function destroy($id)
    {
        $threshold = AlertThreshold::findOrFail($id);
        $threshold->delete();

        return response()->noContent();
    }
}
