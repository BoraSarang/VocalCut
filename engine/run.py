#!/usr/bin/env python3
"""VocalCut engine — demucs wrapper with NDJSON progress events.

stdout: one JSON object per line, nothing else.
  {"type":"start","file":...,"index":1,"total":3}
  {"type":"progress","file":...,"stage":"separating","pct":62,"eta":48}
  {"type":"done","file":...,"out":...,"stems":{...},"elapsed":123.4}
  {"type":"error","file":...,"message":...,"cancelled":false}
  {"type":"finished","ok":2,"failed":1,"elapsed":300.1}

stderr: demucs / afconvert logs (human-readable only).

Exit codes: 0 all ok, 1 some file failed, 2 bad usage, 130 cancelled.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import uuid
import wave
from datetime import date
from pathlib import Path

# 번들에 동봉한 정적 ffmpeg/ffprobe를 PATH 최우선으로 — Homebrew 없는 맥에서도 동작.
_BIN_DIR = Path(__file__).resolve().parent / "bin"
if _BIN_DIR.is_dir():
    os.environ["PATH"] = str(_BIN_DIR) + os.pathsep + os.environ.get("PATH", "")

import numpy as np

AUDIO_EXTS = {".mp3", ".wav", ".m4a", ".aac", ".flac", ".aiff", ".aif"}
STEMS = ("vocals", "drums", "bass", "other")
STEM_LABELS = {
    "vocals": "Vocals",
    "instrumental": "Instrumental",
    "drums": "Drums",
    "bass": "Bass",
    "other": "Other",
}
PRESETS = {"fast": 1, "standard": 2, "high": 4}
OVERLAP = 0.5
FORMATS = {
    "wav": {"ext": ".wav", "container": "WAVE", "data": "LEI{depth}"},
    "flac": {"ext": ".flac", "container": "flac", "data": "flac"},
    "alac": {"ext": ".m4a", "container": "m4af", "data": "alac"},
    "aac": {"ext": ".m4a", "container": "m4af", "data": "aac",
            "extra": ["-b", "256000", "-q", "127"]},
}
APP_SUPPORT = Path.home() / "Library" / "Application Support" / "VocalCut"
DEFAULT_MODEL_DIR = APP_SUPPORT / "models"

_cancelled = False
_child: subprocess.Popen | None = None


# ---------------------------------------------------------------- events

def emit(**kw) -> None:
    sys.stdout.write(json.dumps(kw, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def log(msg: str) -> None:
    sys.stderr.write(msg.rstrip() + "\n")
    sys.stderr.flush()


# ---------------------------------------------------------------- args

def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="vocalcut-engine", description="Local stem separation")
    p.add_argument("inputs", nargs="+", help="audio files or folders")
    p.add_argument("--out", default=str(Path.home() / "Music" / "VocalCut"))
    p.add_argument("--preset", choices=sorted(PRESETS), default="standard")
    p.add_argument("--model", default="htdemucs")
    p.add_argument("--stems", default="vocals,instrumental",
                   help="comma list of vocals,instrumental,drums,bass,other")
    p.add_argument("--format", choices=sorted(FORMATS), default="wav")
    p.add_argument("--depth", type=int, choices=(16, 24), default=16)
    p.add_argument("--rate", default="source", choices=("source", "44100", "48000", "96000"))
    p.add_argument("--normalize", dest="normalize", action="store_true", default=True)
    p.add_argument("--no-normalize", dest="normalize", action="store_false")
    p.add_argument("--name-pattern", default="{track} ({label})",
                   help="output path pattern; {track}, {stem}, {label} allowed")
    p.add_argument("--labels", default="",
                   help="file-name labels, e.g. vocals=보컬,instrumental=반주")
    p.add_argument("--overwrite", action="store_true",
                   help="overwrite existing output files instead of adding a (2) suffix")
    p.add_argument("--tmp", default=None, help="scratch dir (default: system temp)")
    p.add_argument("--keep-temp", action="store_true")
    p.add_argument("--bundled-models", default=None,
                   help="read-only model cache shipped inside the app; copied into --model-dir on first run")
    p.add_argument("--model-dir", default=str(DEFAULT_MODEL_DIR),
                   help="offline model directory (HF cache root)")
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--start", dest="trim_start", type=float, default=None,
                   help="trim start in seconds (inclusive)")
    p.add_argument("--end", dest="trim_end", type=float, default=None,
                   help="trim end in seconds (exclusive)")
    p.add_argument("--dry-run", action="store_true")
    return p


def resolve_inputs(raw: list[str]) -> list[Path]:
    files: list[Path] = []
    for item in raw:
        path = Path(item).expanduser()
        if path.is_dir():
            for child in sorted(path.rglob("*")):
                if child.suffix.lower() in AUDIO_EXTS and not child.name.startswith("."):
                    files.append(child)
        elif path.is_file() and path.suffix.lower() in AUDIO_EXTS:
            files.append(path)
        else:
            raise SystemExit(f"not an audio file: {item}")
    return files


def parse_stems(raw: str) -> list[str]:
    wanted = [s.strip().lower() for s in raw.split(",") if s.strip()]
    unknown = set(wanted) - set(STEMS) - {"instrumental"}
    if unknown:
        raise SystemExit(f"unknown stems: {', '.join(sorted(unknown))}")
    if not wanted:
        raise SystemExit("no stems selected")
    return wanted


def parse_labels(raw: str) -> dict[str, str]:
    labels = dict(STEM_LABELS)
    for item in raw.split(","):
        name, sep, label = item.partition("=")
        name, label = name.strip().lower(), label.strip()
        if sep and name in labels and label:
            labels[name] = label
    return labels


def safe_part(text: str) -> str:
    """Keep a single file-name component safe (no path separators or nulls)."""
    text = text.replace("/", "-").replace("\0", "").strip()
    return text or "audio"


# APFS allows 255 UTF-16 code units per name; keep room for " (12)" and the extension.
MAX_NAME_UNITS = 240


def name_units(text: str) -> int:
    """Length as the filesystem counts it (UTF-16 code units)."""
    return len(text.encode("utf-16-le")) // 2


def clamp_name(text: str, limit: int = MAX_NAME_UNITS) -> str:
    """Trim a file name to fit the filesystem limit without splitting characters."""
    if name_units(text) <= limit:
        return text
    kept, units = [], 0
    for char in text:
        width = len(char.encode("utf-16-le")) // 2
        if units + width > limit:
            break
        kept.append(char)
        units += width
    return "".join(kept).rstrip()


# ---------------------------------------------------------------- demucs

PROGRESS_RE = re.compile(r"(\d+)%\|")


def stderr_segments(stream) -> Iterator[str]:
    """Yield stderr text split on CR or LF (tqdm redraws one line with \\r)."""
    buffer = ""
    while True:
        chunk = stream.read(4096)
        if not chunk:
            break
        buffer += chunk.decode("utf-8", "replace")
        parts = re.split(r"[\r\n]", buffer)
        buffer = parts.pop()
        for part in parts:
            if part:
                yield part
    if buffer.strip():
        yield buffer


def run_demucs(src: Path, track_dir: Path, args, total_pct: float | None = None) -> None:
    """Run demucs for one file. Emits progress; raises RuntimeError on failure."""
    global _child

    cmd = [
        sys.executable, "-m", "demucs.separate",
        "-n", args.model,
        "--shifts", str(PRESETS[args.preset]),
        "--overlap", str(OVERLAP),
        "-j", str(args.jobs),
        "-o", str(track_dir),
        "--filename", "{track}/{stem}.wav",
    ]
    cmd += ["--int24", "--clip-mode", "clamp", str(src)]

    env = os.environ.copy()
    env["PYTHONUNBUFFERED"] = "1"
    env["PYTHONWARNINGS"] = "ignore"
    model_dir = Path(args.model_dir).expanduser()
    if not model_dir.is_dir():
        raise RuntimeError(f"model directory not found: {model_dir}")
    env["HF_HOME"] = str(model_dir)
    env["HF_HUB_OFFLINE"] = "1"

    log(f"demucs: {' '.join(cmd[:-1])} {src.name}")
    _child = subprocess.Popen(
        cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, bufsize=0, env=env,
    )

    started = time.monotonic()
    last_pct = -1.0
    last_emit = 0.0
    stage = "separating"

    assert _child.stderr is not None
    for line in stderr_segments(_child.stderr):
        if _cancelled:
            break
        log(line)
        match = PROGRESS_RE.search(line)
        if not match:
            continue
        pct = float(match.group(1))
        if pct <= last_pct:
            continue  # tqdm restarts per chunk; keep it monotonic
        last_pct = pct
        now = time.monotonic()
        if now - last_emit < 0.4 and pct < 100:
            continue
        last_emit = now
        elapsed = now - started
        eta = int(elapsed * (100 - pct) / pct) if pct > 0 else None
        emit(type="progress", file=str(src), stage=stage, pct=round(pct, 1), eta=eta)

    code = _child.wait()
    _child = None
    if _cancelled:
        raise KeyboardInterrupt
    if code != 0:
        raise RuntimeError(f"demucs exited with {code}")


def find_stem_files(track_dir: Path, model: str, src: Path) -> dict[str, Path]:
    root = track_dir / model / src.stem
    if not root.is_dir():
        candidates = list((track_dir / model).glob("*"))
        if not candidates:
            raise RuntimeError("demucs produced no output")
        root = candidates[0]
    files: dict[str, Path] = {}
    for stem in STEMS:
        candidate = root / f"{stem}.wav"
        if candidate.exists():
            files[stem] = candidate
    return files


# ---------------------------------------------------------------- wav io

def read_wav(path: Path) -> tuple[np.ndarray, int]:
    """Return (frames [n, channels] as float32 in -1..1, sample_rate)."""
    with wave.open(str(path), "rb") as w:
        channels = w.getnchannels()
        width = w.getsampwidth()
        rate = w.getframerate()
        raw = w.readframes(w.getnframes())

    if width == 4:
        data = np.frombuffer(raw, dtype="<f4")
    elif width == 2:
        data = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    elif width == 3:
        triplets = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3).astype(np.int32)
        value = triplets[:, 0] | (triplets[:, 1] << 8) | (triplets[:, 2] << 16)
        value = np.where(value & 0x800000, value - 0x1000000, value)
        data = value.astype(np.float32) / 8388608.0
    else:
        raise RuntimeError(f"unsupported wav sample width: {width}")

    return data.reshape(-1, channels), rate


def write_wav(path: Path, data: np.ndarray, rate: int, depth: int = 24) -> None:
    """Write integer PCM; 16/24-bit keeps afconvert and ALAC/FLAC at the chosen depth."""
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(data, -1.0, 1.0)
    if depth == 16:
        frames = np.round(clipped * 32767.0).astype("<i2").tobytes()
        width = 2
    elif depth == 24:
        ints = np.round(clipped * 8388607.0).astype("<i4")
        frames = ints.view(np.uint8).reshape(-1, 4)[:, :3].tobytes()
        width = 3
    else:
        raise RuntimeError(f"unsupported depth: {depth}")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(data.shape[1])
        w.setsampwidth(width)
        w.setframerate(rate)
        w.writeframes(frames)


def mix_stems(paths: list[Path]) -> tuple[np.ndarray, int]:
    mixed: np.ndarray | None = None
    rate = 0
    for path in paths:
        data, sample_rate = read_wav(path)
        if mixed is None:
            mixed = data.copy()
            rate = sample_rate
        else:
            if data.shape != mixed.shape:
                raise RuntimeError("stem length mismatch")
            mixed += data
    if mixed is None:
        raise RuntimeError("no stems to mix")
    return mixed, rate


def normalize_peak(data: np.ndarray, target: float = 0.999) -> np.ndarray:
    peak = float(np.max(np.abs(data))) if data.size else 0.0
    if peak > target:
        data = data * (target / peak)
    return data


# ---------------------------------------------------------------- convert

def convert_audio(src: Path, dst: Path, fmt: str, depth: int, rate: str) -> None:
    """Transcode the integer PCM render to the requested container/codec."""
    spec = FORMATS.get(fmt)
    if spec is None:
        raise RuntimeError(f"unknown format: {fmt}")
    dst.parent.mkdir(parents=True, exist_ok=True)
    data_fmt = spec["data"].format(depth=depth)
    if rate != "source":
        data_fmt += f"@{rate}"
    cmd = ["afconvert", "-f", spec["container"], "-d", data_fmt]
    cmd += spec.get("extra", [])
    cmd += [str(src), str(dst)]
    log(f"afconvert: {src.name} -> {dst.name} ({fmt}/{depth}-bit)")
    result = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"afconvert failed: {result.stderr.strip()}")


# ---------------------------------------------------------------- trim

def trim_source(src: Path, workdir: Path, args) -> Path:
    """Extract the requested seconds into a temp WAV. Output names stay on `src`."""
    start = getattr(args, "trim_start", None)
    end = getattr(args, "trim_end", None)
    if start is None and end is None:
        return src

    global _child
    start = max(0.0, float(start or 0.0))
    if end is not None and float(end) <= start:
        raise RuntimeError(f"trim end ({end}s) must be after start ({start}s)")

    target = workdir / "trim" / f"{src.stem}.wav"
    target.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
           "-ss", f"{start:.3f}", "-i", str(src)]
    if end is not None:
        cmd += ["-t", f"{float(end) - start:.3f}"]
    cmd += ["-vn", "-map_metadata", "-1", "-c:a", "pcm_s24le", str(target)]

    span = "end" if end is None else f"{float(end):.2f}s"
    log(f"ffmpeg trim: {src.name} {start:.2f}s..{span}")
    emit(type="progress", file=str(src), stage="trimming", pct=0.0, eta=None)
    _child = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    stderr = _child.stderr.read() if _child.stderr is not None else ""
    code = _child.wait()
    _child = None
    if _cancelled:
        raise KeyboardInterrupt
    if code != 0:
        raise RuntimeError(f"ffmpeg trim failed: {stderr.strip()}")
    emit(type="progress", file=str(src), stage="trimming", pct=100.0, eta=0)
    return target


# ---------------------------------------------------------------- process

def signal_handler(signum, frame) -> None:
    global _cancelled
    _cancelled = True
    child = _child
    if child is not None and child.poll() is None:
        child.terminate()


def output_path(args, src: Path, stem: str) -> Path:
    labels = getattr(args, "stem_labels", STEM_LABELS)
    label = safe_part(labels.get(stem, stem))
    track = safe_part(src.stem)

    def render(name: str) -> str:
        return args.name_pattern.format(track=name, stem=stem, label=label)

    rel = render(track)
    excess = name_units(rel) - MAX_NAME_UNITS
    if excess > 0:
        # Trim the track title first so the stem label stays readable.
        rel = render(clamp_name(track, max(1, name_units(track) - excess)))
    return Path(args.out).expanduser() / f"{clamp_name(rel)}{FORMATS[args.format]['ext']}"


def unique_output_path(path: Path, reserved: set[Path], overwrite: bool) -> Path:
    """Avoid clobbering an earlier render, e.g. when the same track is re-run."""
    if overwrite:
        reserved.add(path)
        return path

    candidate = path
    index = 2
    while candidate.exists() or candidate in reserved:
        candidate = path.with_name(f"{path.stem} ({index}){path.suffix}")
        index += 1
    reserved.add(candidate)
    return candidate


def render_stem(name: str, files: dict[str, Path], workdir: Path, normalize: bool,
                depth: int = 24) -> Path:
    if name == "instrumental":
        parts = [files[s] for s in ("drums", "bass", "other") if s in files]
        if len(parts) != 3:
            raise RuntimeError("instrumental needs drums, bass and other stems")
        data, rate = mix_stems(parts)
    else:
        if name not in files:
            raise RuntimeError(f"missing stem: {name}")
        data, rate = read_wav(files[name])

    if normalize:
        data = normalize_peak(data)
    target = workdir / f"_out_{name}.wav"
    write_wav(target, data, rate, depth)
    return target


def process_file(src: Path, index: int, total: int, args) -> dict[str, str]:
    started = time.monotonic()
    emit(type="start", file=str(src), index=index, total=total)
    wanted = parse_stems(args.stems)
    if args.tmp:
        Path(args.tmp).mkdir(parents=True, exist_ok=True)
    workdir = Path(tempfile.mkdtemp(prefix="vocalcut-", dir=args.tmp))

    try:
        source = trim_source(src, workdir, args)
        run_demucs(source, workdir, args)
        files = find_stem_files(workdir, args.model, source)
        out: dict[str, str] = {}
        reserved: set[Path] = set()

        for name in wanted:
            rendered = render_stem(name, files, workdir, args.normalize, args.depth)
            dst = unique_output_path(output_path(args, src, name), reserved, args.overwrite)
            convert_audio(rendered, dst, args.format, args.depth, args.rate)
            out[name] = str(dst)

        elapsed = round(time.monotonic() - started, 1)
        emit(type="done", file=str(src), out=next(iter(out.values()), ""), stems=out, elapsed=elapsed)
        return out
    finally:
        if args.keep_temp:
            log(f"kept temp dir: {workdir}")
        else:
            shutil.rmtree(workdir, ignore_errors=True)


def ensure_models(args) -> None:
    """Stage bundled weights into the writable model dir on first run."""
    raw = getattr(args, "bundled_models", None)
    if not raw:
        return
    source = Path(raw).expanduser()
    target = Path(args.model_dir).expanduser()
    marker = target / "hub" / "models--adefossez--HTDemucs"
    if marker.exists() or not source.is_dir():
        return
    log(f"staging models: {source} -> {target}")
    target.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, target, dirs_exist_ok=True, symlinks=True)


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    args.stem_labels = parse_labels(args.labels)
    files = resolve_inputs(args.inputs)
    if not files:
        log("no audio files found")
        return 2

    signal.signal(signal.SIGINT, signal_handler)
    signal.signal(signal.SIGTERM, signal_handler)

    if args.dry_run:
        reserved: set[Path] = set()
        for index, src in enumerate(files, 1):
            plan = {
                name: str(unique_output_path(output_path(args, src, name), reserved, args.overwrite))
                for name in parse_stems(args.stems)
            }
            emit(type="plan", file=str(src), index=index, total=len(files), stems=plan)
        emit(type="finished", ok=len(files), failed=0, elapsed=0.0)
        return 0

    ensure_models(args)

    ok = 0
    failed = 0
    started = time.monotonic()
    for index, src in enumerate(files, 1):
        if _cancelled:
            break
        try:
            process_file(src, index, len(files), args)
            ok += 1
        except KeyboardInterrupt:
            emit(type="error", file=str(src), message="cancelled", cancelled=True)
            break
        except Exception as exc:  # noqa: BLE001 - report and continue with next file
            failed += 1
            emit(type="error", file=str(src), message=str(exc), cancelled=False)
            log(f"failed: {src.name}: {exc}")

    elapsed = round(time.monotonic() - started, 1)
    emit(type="finished", ok=ok, failed=failed, elapsed=elapsed)
    if _cancelled:
        return 130
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
