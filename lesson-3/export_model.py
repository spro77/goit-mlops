"""Export a pretrained MobileNetV2 to TorchScript (model/model.pt)."""

from pathlib import Path

import torch
from torchvision.models import MobileNet_V2_Weights, mobilenet_v2

OUTPUT_PATH = Path(__file__).resolve().parent / "model" / "model.pt"


def main() -> None:
    weights = MobileNet_V2_Weights.IMAGENET1K_V2
    model = mobilenet_v2(weights=weights)
    model.eval()

    # One RGB image, 224x224: the size produced by weights.transforms().
    dummy_input = torch.randn(1, 3, 224, 224)

    with torch.inference_mode():
        traced = torch.jit.trace(model, dummy_input)
        max_diff = (traced(dummy_input) - model(dummy_input)).abs().max().item()

    if max_diff > 1e-4:
        raise RuntimeError(f"Traced model differs from the original: {max_diff:.2e}")

    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    traced.save(str(OUTPUT_PATH))

    size_mb = OUTPUT_PATH.stat().st_size / 1024**2
    print(f"Saved {OUTPUT_PATH} ({size_mb:.1f} MB), max diff vs original: {max_diff:.2e}")


if __name__ == "__main__":
    main()
