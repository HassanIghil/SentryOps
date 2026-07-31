"""Thread-safe in-memory TTL cache for expensive AI insight computations."""
from __future__ import annotations

import threading
import time
from functools import wraps
from typing import Any, Callable

_lock = threading.Lock()
_store: dict[str, tuple[float, Any]] = {}


def _key(name: str, *parts: Any) -> str:
    return f"{name}:{'|'.join(str(p) for p in parts)}"


def get(name: str, *parts: Any) -> Any:
    cache_key = _key(name, *parts)
    with _lock:
        entry = _store.get(cache_key)
        if entry is None:
            return None
        expires_at, value = entry
        if time.monotonic() > expires_at:
            _store.pop(cache_key, None)
            return None
        return value


def set(name: str, value: Any, ttl_seconds: int, *parts: Any) -> Any:
    cache_key = _key(name, *parts)
    with _lock:
        _store[cache_key] = (time.monotonic() + ttl_seconds, value)
    return value


def invalidate(name: str) -> None:
    prefix = f"{name}:"
    with _lock:
        for cache_key in list(_store):
            if cache_key.startswith(prefix):
                _store.pop(cache_key, None)


def cached(ttl_seconds: int, name: str):
    """Decorator that caches a callable's return value for ttl_seconds.

    All positional/keyword arguments are part of the cache key.
    """
    def decorator(fn: Callable[..., Any]) -> Callable[..., Any]:
        @wraps(fn)
        def wrapper(*args: Any, **kwargs: Any) -> Any:
            cache_key = _key(name, *args, *sorted(kwargs.items()))
            with _lock:
                entry = _store.get(cache_key)
                if entry is not None:
                    expires_at, value = entry
                    if time.monotonic() <= expires_at:
                        return value
                    _store.pop(cache_key, None)

            value = fn(*args, **kwargs)
            with _lock:
                _store[cache_key] = (time.monotonic() + ttl_seconds, value)
            return value

        return wrapper

    return decorator
