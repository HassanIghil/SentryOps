import hashlib
import json


def make_recommendation_id(*parts):
    raw = json.dumps(list(parts), sort_keys=True)
    return hashlib.sha256(raw.encode()).hexdigest()[:16]
