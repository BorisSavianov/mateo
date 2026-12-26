"""Converts Maia-3's published weights to a Core ML model at half precision.

    python3 -m venv Vendor/venv
    Vendor/venv/bin/pip install torch==2.16.0 coremltools==9.0 chess==2.0.0
    Vendor/venv/bin/python Scripts/maia/convert.py

Reads Vendor/downloads/maia3-23m.pt, which Scripts/fetch-dependencies.sh fetches and checks.
"""
import pathlib
import sys
import warnings

import numpy as np

warnings.filterwarnings("ignore")
import coremltools as ct
import torch

from network import Maia

vendor = pathlib.Path(__file__).resolve().parents[2] / "Vendor"
source = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else vendor / "downloads/maia3-23m.pt"
target = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else vendor / "maia/Maia3.mlpackage"

model = Maia(source).eval()
example = (torch.rand(1, 64, 96), torch.tensor([1100.0]), torch.tensor([1200.0]))
with torch.no_grad():
    program = torch.export.export(model, example).run_decompositions({})
converted = ct.convert(
    program,
    convert_to="mlprogram",
    minimum_deployment_target=ct.target.iOS18,
    compute_precision=ct.precision.FLOAT16,
    inputs=[
        ct.TensorType("board", (1, 64, 96), dtype=np.float16),
        ct.TensorType("player", (1,), dtype=np.float32),
        ct.TensorType("opponent", (1,), dtype=np.float32),
    ],
    outputs=[ct.TensorType("moves", dtype=np.float32), ct.TensorType("result", dtype=np.float32)],
)
converted.short_description = "Maia-3, 23 million parameters, half precision"
converted.license = "AGPL v3"
target.parent.mkdir(parents=True, exist_ok=True)
converted.save(str(target))
print("Ready:", target)
