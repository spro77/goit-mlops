#!/usr/bin/env bash
# Builds both images from scratch, runs inference in each, compares them and
# writes the measured numbers to results/, report.md and README.md.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
IMAGE_PATH="example.jpg"
RESULTS="results"
mkdir -p "$RESULTS"

[ -f model/model.pt ] || { echo "model/model.pt not found: run python3 export_model.py first" >&2; exit 1; }

# Pull the base images first, so that build time does not depend on the download.
docker pull python:3.13
docker pull python:3.13-slim

for kind in fat slim; do
    image="ml-infer-$kind:1.0"
    echo "=== Building $image ==="
    started=$(date +%s)
    docker build --no-cache -f "Dockerfile.$kind" -t "$image" .
    echo $(($(date +%s) - started)) >"$RESULTS/build_seconds_$kind.txt"

    echo "=== Running inference in $image ==="
    docker run --rm -v "$PWD/$IMAGE_PATH:/app/$IMAGE_PATH:ro" "$image" "$IMAGE_PATH" |
        tee "$RESULTS/inference_$kind.txt"

    docker history --no-trunc --format '{{.Size}}\t{{.CreatedBy}}' "$image" >"$RESULTS/history_$kind.txt"
    docker history --human=false --format '{{.Size}}' "$image" |
        awk '{ total += $1 } END { printf "%.0f\n", total }' >"$RESULTS/bytes_$kind.txt"
    docker images --format '{{.Size}}' "$image" >"$RESULTS/size_$kind.txt"
    docker image inspect --format '{{len .RootFS.Layers}}' "$image" >"$RESULTS/layers_$kind.txt"
    docker run --rm --entrypoint sh "$image" -c \
        'for tool in gcc g++ make git curl; do command -v "$tool" >/dev/null && printf "%s " "$tool"; done; true' \
        >"$RESULTS/tools_$kind.txt"
done

docker images | grep -E 'REPOSITORY|IMAGE|ml-infer' | tee "$RESULTS/docker_images.txt"
docker version --format 'Docker {{.Server.Version}}, {{.Server.Os}}/{{.Server.Arch}}' >"$RESULTS/platform.txt"

python3 - "$RESULTS" report.md <<'PY'
import re
import sys
from pathlib import Path

results, report = Path(sys.argv[1]), Path(sys.argv[2])
KINDS = ("fat", "slim")


def read(name):
    return (results / name).read_text(encoding="utf-8").strip()


def predictions(kind):
    found = re.findall(r"class_id=(\d+) confidence=([\d.]+)", read(f"inference_{kind}.txt"))
    return [(int(class_id), float(confidence)) for class_id, confidence in found]


fat, slim = predictions("fat"), predictions("slim")
if len(fat) != 3 or [p[0] for p in fat] != [p[0] for p in slim]:
    sys.exit("Top-3 classes differ between the fat and slim images")
max_diff = max(abs(a[1] - b[1]) for a, b in zip(fat, slim))
if max_diff > 1e-3:
    sys.exit(f"Confidence differs by {max_diff:.6f}")

rows = [
    ("Image size (`docker images`)", [read(f"size_{k}.txt") for k in KINDS]),
    ("Unpacked size (sum of layers)", [f"{int(read(f'bytes_{k}.txt')) / 1e6:,.0f} MB" for k in KINDS]),
    ("Number of layers", [read(f"layers_{k}.txt") for k in KINDS]),
    ("Build time (`--no-cache`)", [f"{int(read(f'build_seconds_{k}.txt'))} s" for k in KINDS]),
    ("Inference result", ["top-3 matches"] * 2),
    ("Build tools left inside", [read(f"tools_{k}.txt") or "none" for k in KINDS]),
]
table = ["| Metric | Fat image | Slim image |", "| --- | --- | --- |"]
table += [f"| {name} | {values[0]} | {values[1]} |" for name, values in rows]
table += ["", f"Largest confidence difference: {max_diff:.6f}. Measured on {read('platform.txt')}."]



def heaviest_layers(kind, limit=3):
    layers = []
    # A command may span several lines; the first one is enough to identify the layer.
    entries = re.findall(r"^(([\d.]+)([kKMG]?B))\t(.*)$", read(f"history_{kind}.txt"), flags=re.M)
    for size, number, unit, command in entries:
        size_bytes = float(number) * {"B": 1, "kB": 1e3, "KB": 1e3, "MB": 1e6, "GB": 1e9}[unit]
        command = re.sub(r"^RUN (\|\d+ \S+ )?/bin/sh -c ", "RUN ", command)
        command = re.sub(r"\s+", " ", command.replace("# buildkit", "")).strip()
        layers.append((size_bytes, size, command))
    layers.sort(key=lambda layer: layer[0], reverse=True)
    return [f"| {kind} | {size} | `{command[:90]}` |" for _, size, command in layers[:limit]]


layers = ["| Image | Size | Created by |", "| --- | --- | --- |"]
for kind in KINDS:
    layers += heaviest_layers(kind)


def replace_block(path, name, lines):
    text = path.read_text(encoding="utf-8")
    start, end = f"<!-- {name}:start -->", f"<!-- {name}:end -->"
    block = "\n".join([start, *lines, end])
    text, count = re.subn(f"{start}.*{end}", lambda _: block, text, flags=re.S)
    if count != 1:
        sys.exit(f"Markers for '{name}' not found in {path}")
    path.write_text(text, encoding="utf-8")


replace_block(report, "metrics", table)
replace_block(report, "layers", layers)
replace_block(Path("README.md"), "example", ["```", read("inference_slim.txt"), "```"])
print("\n".join(table))
PY
