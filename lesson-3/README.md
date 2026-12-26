# Lesson 3: Containerized TorchScript inference

A MobileNetV2 image classifier exported to TorchScript and packaged into two Docker images: a simple "fat" one and an optimized multi-stage "slim" one. Both print the top-3 ImageNet classes for an input image.

Branch: `https://github.com/spro77/goit-mlops/tree/lesson-3`

## Structure

```
lesson-3/
├── app/inference.py              # top-3 inference with model/model.pt
├── model/model.pt                # exported TorchScript model
├── scripts/install_dev_tools.sh  # environment check and setup
├── scripts/compare_images.sh     # builds both images and measures them
├── results/                      # raw output of compare_images.sh
├── export_model.py               # torchvision -> TorchScript
├── requirements.txt
├── Dockerfile.fat
├── Dockerfile.slim
├── .dockerignore
├── example.jpg
├── report.md                     # fat vs slim comparison
└── README.md
```

## Requirements

- Docker with Compose V2 (`docker compose version`)
- Python 3.13 (the pinned `torch==2.7.0` has no wheels for newer versions)
- macOS on Apple Silicon, or Linux

## Usage

Run all commands from `lesson-3/`.

**1. Prepare the environment.** The script checks Docker, Compose, Python and pip, creates `.venv`, installs the missing Python packages and logs to `install.log`. It can be run repeatedly.

```bash
bash scripts/install_dev_tools.sh
source .venv/bin/activate
```

**2. Export the model** to `model/model.pt`:

```bash
python3 export_model.py
```

**3. Run inference locally:**

```bash
python3 app/inference.py example.jpg
```

**4. Build the images:**

```bash
docker build -f Dockerfile.fat -t ml-infer-fat:1.0 .
docker build -f Dockerfile.slim -t ml-infer-slim:1.0 .
```

**5. Run inference in the containers.** The image is bind-mounted, not baked in:

```bash
docker run --rm -v "$PWD/example.jpg:/app/example.jpg:ro" ml-infer-fat:1.0 example.jpg
docker run --rm -v "$PWD/example.jpg:/app/example.jpg:ro" ml-infer-slim:1.0 example.jpg
```

**6. Compare the images.** This rebuilds both without cache, checks that the predictions match, and updates `results/`, `report.md` and the example output below:

```bash
bash scripts/compare_images.sh
docker images | grep ml-infer
docker history ml-infer-fat:1.0
docker history ml-infer-slim:1.0
```

## Example output

<!-- example:start -->
```
Top-3 predictions for example.jpg:
1. class_id=285 confidence=0.214574 label=Egyptian cat
2. class_id=282 confidence=0.156309 label=tiger cat
3. class_id=281 confidence=0.139924 label=tabby
```
<!-- example:end -->

## Fat vs slim

| | `Dockerfile.fat` | `Dockerfile.slim` |
| --- | --- | --- |
| Base | `python:3.13` | `python:3.13-slim` |
| Stages | 1 | 2 (builder, runtime) |
| Build tools | compilers, git, curl | none |
| pip and apt caches | left in the layers | not kept |
| PyTorch wheels | default from PyPI (with CUDA on amd64) | CPU-only |
| User | root | `appuser` |

Measurements and conclusions are in [report.md](report.md).

## Submission archive

From the repository root:

```bash
zip -r ДЗ3_Простов_Сергій.zip lesson-3/ -x '*/.venv/*' '*/__pycache__/*' '*.DS_Store'
unzip -l ДЗ3_Простов_Сергій.zip
```

## Image source

`example.jpg` is "Chelsea the cat" from the [scikit-image sample data](https://github.com/scikit-image/scikit-image/blob/v0.19.3/skimage/data/chelsea.png), released under CC0 by the photographer, Stefan van der Walt. Converted from PNG to JPEG.
