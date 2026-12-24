#!/usr/bin/env python3
"""Export the Maia-2 rapid model (CSSLab, MIT) to ONNX for practice opponents.

Writes to OUT_DIR (default build/maia2):
  maia2-rapid.onnx       transformer weights int8-quantized (the release asset)
  maia2-rapid-fp32.onnx  full-precision model, for comparison only
and to the repo:
  assets/maia/moves.json             the model's move index (python-chess order)
  test/fixtures/maia2_reference.json reference encodings and top moves for tests

The model takes boards [N, 18, 8, 8] float32 (always from the side to move,
black positions mirrored), elo_self [N] int64 and elo_oppo [N] int64 (rating
buckets, see maia2.utils.create_elo_dict), and returns policy logits
[N, moves] and a value in [-1, 1] for the side to move.

Usage (in a venv):
  pip install maia2 onnx onnxruntime
  python3 tool/export_maia2_onnx.py [OUT_DIR]
"""

import hashlib
import json
import os
import sys

import chess
import numpy as np
import onnxruntime as ort
import torch
from maia2 import inference, model as maia_model
from maia2.utils import board_to_tensor, create_elo_dict, get_all_possible_moves
from onnxruntime.quantization import QuantType, quantize_dynamic

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FIXTURE_FENS = [
    chess.STARTING_FEN,
    "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2",
    "r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3",
    "rnbqkb1r/pp2pppp/3p1n2/8/3NP3/8/PPP2PPP/RNBQKB1R w KQkq - 1 5",
    "r1bq1rk1/ppp2ppp/2np1n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 b - - 0 7",
    "8/5pk1/6p1/8/3R4/6P1/5PKP/1r6 b - - 3 41",
    "rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3",
    "8/P7/8/8/8/2k5/8/4K3 w - - 0 60",
]
FIXTURE_ELOS = [(1100, 1100), (1500, 1500), (1900, 1800)]


class PolicyValue(torch.nn.Module):
    def __init__(self, inner):
        super().__init__()
        self.inner = inner

    def forward(self, boards, elo_self, elo_oppo):
        logits, _, value = self.inner(boards, elo_self, elo_oppo)
        return logits, value


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "maia2")
    os.makedirs(out_dir, exist_ok=True)

    net = maia_model.from_pretrained("rapid", device="cpu", save_root=os.path.join(out_dir, "weights"))
    net.eval()
    wrapped = PolicyValue(net).eval()

    fp32 = os.path.join(out_dir, "maia2-rapid-fp32.onnx")
    int8 = os.path.join(out_dir, "maia2-rapid.onnx")
    dummy = (
        torch.zeros(1, 18, 8, 8),
        torch.zeros(1, dtype=torch.long),
        torch.zeros(1, dtype=torch.long),
    )
    torch.onnx.export(
        wrapped,
        dummy,
        fp32,
        input_names=["boards", "elo_self", "elo_oppo"],
        output_names=["logits", "value"],
        dynamic_axes={
            "boards": {0: "n"},
            "elo_self": {0: "n"},
            "elo_oppo": {0: "n"},
            "logits": {0: "n"},
            "value": {0: "n"},
        },
        opset_version=17,
        dynamo=False,
    )
    # Quantizing the convolutions too halves the file again but moves up to a
    # third of the probability mass between moves; the transformer alone
    # stays within about 1% of fp32.
    quantize_dynamic(
        fp32,
        int8,
        weight_type=QuantType.QInt8,
        per_channel=True,
        op_types_to_quantize=["MatMul", "Gemm"],
    )

    moves = get_all_possible_moves()
    move_index = {m: i for i, m in enumerate(moves)}
    elo_dict = create_elo_dict()
    os.makedirs(os.path.join(ROOT, "assets", "maia"), exist_ok=True)
    with open(os.path.join(ROOT, "assets", "maia", "moves.json"), "w") as f:
        json.dump(moves, f, separators=(",", ":"))

    sessions = {
        "fp32": ort.InferenceSession(fp32, providers=["CPUExecutionProvider"]),
        "int8": ort.InferenceSession(int8, providers=["CPUExecutionProvider"]),
    }
    prepared = inference.prepare()
    fixtures = []
    drift = 0.0
    for fen in FIXTURE_FENS:
        board = chess.Board(fen)
        mirrored = board if board.turn == chess.WHITE else board.mirror()
        tensor = board_to_tensor(mirrored).numpy()
        planes = [int(i) for i in np.flatnonzero(tensor.reshape(-1))]
        for elo_self, elo_oppo in FIXTURE_ELOS:
            ref, _ = inference.inference_each(net, prepared, fen, elo_self, elo_oppo)
            es = inference.map_to_category(elo_self, elo_dict)
            eo = inference.map_to_category(elo_oppo, elo_dict)
            feeds = {
                "boards": tensor[None].astype(np.float32),
                "elo_self": np.array([es], dtype=np.int64),
                "elo_oppo": np.array([eo], dtype=np.int64),
            }
            legal = [move_index[m.uci()] for m in mirrored.legal_moves]
            probs = []
            for name in ("fp32", "int8"):
                logits = sessions[name].run(["logits"], feeds)[0][0][legal]
                p = np.exp(logits - logits.max())
                probs.append(p / p.sum())
            drift = max(drift, 0.5 * float(np.abs(probs[0] - probs[1]).sum()))
            fixtures.append(
                {
                    "fen": fen,
                    "elo_self": elo_self,
                    "elo_oppo": elo_oppo,
                    "elo_self_bucket": es,
                    "elo_oppo_bucket": eo,
                    "planes": planes,
                    "legal_indices": sorted(legal),
                    "top_moves": list(ref)[:3],
                }
            )
    with open(os.path.join(ROOT, "test", "fixtures", "maia2_reference.json"), "w") as f:
        json.dump(fixtures, f, indent=1)

    for name, path in (("fp32", fp32), ("int8", int8)):
        print(f"{name}: {os.path.getsize(path) / 1e6:.1f} MB  sha256 {sha256(path)}")
    print(f"largest int8 vs fp32 policy difference (total variation): {drift:.3f}")


if __name__ == "__main__":
    main()
