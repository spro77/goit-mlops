"""Classify an image with the TorchScript model and print the top-3 classes."""

import argparse
import sys
from pathlib import Path

import torch
from PIL import Image, UnidentifiedImageError
from torchvision.models import MobileNet_V2_Weights

MODEL_PATH = Path(__file__).resolve().parent.parent / "model" / "model.pt"
# Only the preprocessing and class names are used here; nothing is downloaded.
WEIGHTS = MobileNet_V2_Weights.IMAGENET1K_V2
TOP_K = 3


def predict(image_path: Path, model_path: Path) -> list[tuple[int, str, float]]:
    model = torch.jit.load(str(model_path), map_location="cpu")
    model.eval()

    with Image.open(image_path) as image:
        batch = WEIGHTS.transforms()(image.convert("RGB")).unsqueeze(0)

    with torch.inference_mode():
        probabilities = model(batch)[0].softmax(dim=0)

    confidences, class_ids = probabilities.topk(TOP_K)
    categories = WEIGHTS.meta["categories"]
    return [
        (class_id, categories[class_id], confidence)
        for class_id, confidence in zip(class_ids.tolist(), confidences.tolist())
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path, help="path to the input image")
    parser.add_argument("--model", type=Path, default=MODEL_PATH, help="path to model.pt")
    args = parser.parse_args()

    if not args.model.is_file():
        print(f"Model not found: {args.model}. Run: python3 export_model.py", file=sys.stderr)
        return 1

    try:
        predictions = predict(args.image, args.model)
    except (FileNotFoundError, IsADirectoryError, UnidentifiedImageError) as error:
        print(f"Cannot read image: {error}", file=sys.stderr)
        return 1

    print(f"Top-{TOP_K} predictions for {args.image.name}:")
    for rank, (class_id, label, confidence) in enumerate(predictions, start=1):
        print(f"{rank}. class_id={class_id} confidence={confidence:.6f} label={label}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
