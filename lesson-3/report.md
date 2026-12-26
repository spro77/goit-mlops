# Report: fat vs slim Docker image

Both images run the same `app/inference.py` with the same `model/model.pt` (MobileNetV2, TorchScript). The numbers below were measured by `scripts/compare_images.sh`; its raw output is in `results/`.

## Comparison

<!-- metrics:start -->
| Metric | Fat image | Slim image |
| --- | --- | --- |
| Image size (`docker images`) | 2.82GB | 960MB |
| Unpacked size (sum of layers) | 2,083 MB | 752 MB |
| Number of layers | 14 | 9 |
| Build time (`--no-cache`) | 44 s | 36 s |
| Inference result | top-3 matches | top-3 matches |
| Build tools left inside | gcc g++ make git curl | none |

Largest confidence difference: 0.000000. Measured on Docker 28.4.0, linux/arm64.
<!-- metrics:end -->

The base images were pulled before the timed builds, so build time covers only the steps in each Dockerfile.

The two size rows differ because Docker's containerd image store also counts the compressed layers in `docker images`. The sum of layers from `docker history` is the size of the files themselves. By that measure the slim image is 64% smaller (1,331 MB less).

## Heaviest layers

<!-- layers:start -->
| Image | Size | Created by |
| --- | --- | --- |
| fat | 838MB | `RUN pip install -r requirements.txt` |
| fat | 681MB | `RUN set -ex; apt-get update; apt-get install -y --no-install-recommends autoconf automake ` |
| fat | 209MB | `RUN set -eux; apt-get update; apt-get install -y --no-install-recommends git mercurial ope` |
| slim | 579MB | `COPY /install /usr/local` |
| slim | 110MB | `# debian.sh --arch 'arm64' out/ 'trixie' '@1797552000'` |
| slim | 43.8MB | `RUN set -eux; savedAptMark="$(apt-mark showmanual)"; apt-get update; apt-get install -y --` |
<!-- layers:end -->

- Fat: the heaviest layer is PyTorch with its dependencies (838 MB). The next two come from the `python:3.13` base: compilers with development libraries (681 MB) and version control tools (209 MB).
- Slim: the Python packages take 579 MB, or 77% of the image. The rest is mostly the minimal Debian system (110 MB) and Python itself (43.8 MB).

## What was unnecessary in the fat image

- **Full Debian base.** `python:3.13` ships compilers, development headers and version control tools. Inference uses none of them. The base accounts for about 1,208 MB, against 159 MB for `python:3.13-slim`, which is most of the difference between the images.
- **`build-essential`, `git`, `curl`.** All Python dependencies are installed from prebuilt wheels, so nothing is compiled. This step added only 1.4 MB, because the full base already contains these tools.
- **apt package lists and the pip cache.** They stay in the layers because the cleanup is missing. The lists alone take 21 MB. Deleting them in a later `RUN` would not help: a layer cannot shrink the previous ones.
- **C++ headers, CMake files and test suites** inside the Python packages. Together with the pip cache they explain the 259 MB difference between the two dependency layers.

## What changed in the slim image

- The base is `python:3.13-slim`.
- The build has two stages. The builder installs the packages into `/install`, and the runtime copies only that directory, the script and the model.
- Installation and cleanup happen in the builder, so neither pip's cache nor the deleted files reach the final image.
- PyTorch comes from the CPU-only index. On amd64 this avoids several gigabytes of CUDA libraries; on arm64 the default Linux wheel is already CPU-only, so in this measurement the gain comes from the other steps.
- The container runs as a non-root user.

The model itself is about 14 MB. Most of the slim image is PyTorch and its dependencies.

## Did inference change?

No. Both images return the same classes with the same confidence to six decimals: 285 Egyptian cat (0.214574), 282 tiger cat (0.156309), 281 tabby (0.139924). This is expected: the pinned package versions, the model file and the preprocessing (`weights.transforms()`) are identical, and only files that inference never reads were removed.

## Further optimization

1. Export the model to ONNX and run it with ONNX Runtime. This removes PyTorch, the heaviest dependency, from the runtime image.
2. Replace `weights.transforms()` with the same steps in Pillow and NumPy, which removes torchvision.
3. Move from TorchScript to `torch.export`, which PyTorch now recommends for new projects.
4. Quantize the model to INT8 to reduce its size and speed up CPU inference, after checking the accuracy.
5. Pin the base images by digest and scan them for vulnerabilities in CI.

## Conclusion

The slim image is 64% smaller, builds slightly faster (36 s against 44 s) and gives the same predictions. The fat image is easy to write but carries tools and caches that only the build needs. Separating build and runtime removes them without touching the application code or its predictions. What remains is dominated by PyTorch, so the next meaningful reduction requires a lighter inference runtime, not more Dockerfile cleanup.
