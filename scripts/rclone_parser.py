import re
from typing import Dict, Union


def parse_rclone_output(text: str) -> Dict[str, Union[str, int, float]]:
    result = {
        "status": "success",
        "volume_copied_bytes": 0,
        "duration_seconds": 0.0,
        "files_transferred": 0,
        "bandwidth_bps": 0.0,
        "error_message": "",
    }

    if not text or not text.strip():
        return result

    lines = text.splitlines()

    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue

        _detect_error(line, result)
        _parse_transferred_bytes(line, result)
        _parse_transferred_files(line, result)
        _parse_elapsed_time(line, result)

    return result


def _detect_error(line: str, result: dict) -> None:
    m = re.search(r'(?:^|\s)(ERROR|FAILED)\s*:\s*(.*)', line)
    if not m:
        return
    if re.search(r'INFO\s*:', line):
        return
    result["status"] = "failed"
    msg = m.group(2).strip()
    if msg:
        result["error_message"] = msg


def _parse_transferred_bytes(line: str, result: dict) -> None:
    m = re.match(
        r'^\s*Transferred:\s+'
        r'([\d.]+)\s+(Bytes|[KMGT]iB)\s*/\s*'
        r'[\d.]+\s+(?:Bytes|[KMGT]iB)',
        line,
    )
    if not m:
        return
    result["volume_copied_bytes"] = _to_bytes(float(m.group(1)), m.group(2))

    bw = re.search(r'([\d.]+)\s+(Bytes|[KMGT]iB)/s', line)
    if bw:
        bw_bytes = _to_bytes(float(bw.group(1)), bw.group(2))
        result["bandwidth_bps"] = round(float(bw_bytes) * 8, 2)


def _parse_transferred_files(line: str, result: dict) -> None:
    if re.search(r'(Bytes|[KMGT]iB)', line):
        return

    m = re.match(r'^\s*Transferred:\s+(\d+)\s*/\s*(\d+)', line)
    if m:
        result["files_transferred"] = int(m.group(1))
        return

    m = re.match(r'^\s*Transferred:\s+(\d+)\s*$', line)
    if m:
        result["files_transferred"] = int(m.group(1))


def _parse_elapsed_time(line: str, result: dict) -> None:
    m = re.match(r'^\s*Elapsed time:\s+(.+)', line)
    if m:
        result["duration_seconds"] = _parse_duration(m.group(1).strip())


_UNIT_MAP = {
    "Bytes": 1,
    "KiB": 1024,
    "MiB": 1024 * 1024,
    "GiB": 1024 * 1024 * 1024,
    "TiB": 1024 * 1024 * 1024 * 1024,
}


def _to_bytes(value: float, unit: str) -> int:
    return int(value * _UNIT_MAP.get(unit, 1))


def _parse_duration(dur: str) -> float:
    total = 0.0
    m = re.search(r'(\d+)h', dur)
    if m:
        total += int(m.group(1)) * 3600
    m = re.search(r'(\d+)m', dur)
    if m:
        total += int(m.group(1)) * 60
    m = re.search(r'([\d.]+)s', dur)
    if m:
        total += float(m.group(1))
    return total
