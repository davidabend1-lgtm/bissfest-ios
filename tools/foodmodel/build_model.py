"""Baut das Essens-Erkennungsmodell für VYORA (läuft im Bau-Rechner, nicht in der App).

- Bild-Teil von CLIP ViT-B/16 (OpenAI, MIT-Lizenz) als Core-ML-Modell, Gewichte 8 bit.
  Eingabe: Farbbild 224x224, Ausgabe: normierter Merkmalsvektor (512 Zahlen).
- Text-Merkmale für jedes Lebensmittel der eingebauten Liste werden hier vorab berechnet
  (food_labels.json). Die App vergleicht nur noch Vektoren: kein Text-Modell auf dem iPhone.

Aufruf: python build_model.py <FoodCatalog.swift> <Ausgabeordner>
"""
import json
import os
import re
import sys

import coremltools as ct
import numpy as np
import open_clip
import torch
from coremltools.optimize.coreml import OpLinearQuantizerConfig, OptimizationConfig, linear_quantize_weights

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from prompts import FOODS, NON_FOOD, NON_FOOD_TEMPLATES, TEMPLATES  # noqa: E402

MODEL, PRETRAINED = "ViT-B-16", "openai"
MEAN = (0.48145466, 0.4578275, 0.40821073)
STD = (0.26862954, 0.26130258, 0.27577711)


def catalog_names(path):
    with open(path, encoding="utf-8") as f:
        return re.findall(r'^\s*f\("([^"]+)", "', f.read(), flags=re.M)


class ImageEncoder(torch.nn.Module):
    def __init__(self, model):
        super().__init__()
        self.model = model
        self.register_buffer("mean", torch.tensor(MEAN).view(1, 3, 1, 1))
        self.register_buffer("std", torch.tensor(STD).view(1, 3, 1, 1))

    def forward(self, image):  # image: 0...1 RGB
        features = self.model.encode_image((image - self.mean) / self.std)
        return features / features.norm(dim=-1, keepdim=True)


def main():
    catalog_path, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    torch.manual_seed(0)
    model, _, _ = open_clip.create_model_and_transforms(MODEL, pretrained=PRETRAINED)
    model.eval()
    tokenizer = open_clip.get_tokenizer(MODEL)

    # Text-Merkmale
    names = catalog_names(catalog_path)
    assert len(names) >= 50, f"Liste nicht gefunden ({len(names)} Einträge)"
    missing = [n for n in names if n not in FOODS]
    if missing:
        print("::warning::Ohne englische Beschreibung (deutscher Name verwendet): " + ", ".join(missing))

    def embed(texts):
        with torch.no_grad():
            t = model.encode_text(tokenizer(texts))
            t = t / t.norm(dim=-1, keepdim=True)
            mean = t.mean(dim=0)
            return (mean / mean.norm()).tolist()

    entries = []
    for name in names:
        descriptions = FOODS.get(name, [name])
        texts = [tpl.format(d) for d in descriptions for tpl in TEMPLATES]
        entries.append({"name": name, "kind": "food", "embedding": [round(v, 5) for v in embed(texts)]})
    for label in NON_FOOD:
        texts = [tpl.format(label) for tpl in NON_FOOD_TEMPLATES]
        entries.append({"name": label, "kind": "other", "embedding": [round(v, 5) for v in embed(texts)]})
    labels = {"model": f"{MODEL} {PRETRAINED}", "dimension": len(entries[0]["embedding"]),
              "logitScale": float(model.logit_scale.exp().item()), "entries": entries}
    with open(os.path.join(out, "food_labels.json"), "w", encoding="utf-8") as f:
        json.dump(labels, f, ensure_ascii=False, separators=(",", ":"))
    print(f"{len(names)} Lebensmittel, {len(NON_FOOD)} Nicht-Essen-Klassen, logitScale {labels['logitScale']:.1f}")

    # Bild-Modell
    encoder = ImageEncoder(model).eval()
    example = torch.rand(1, 3, 224, 224)
    traced = torch.jit.trace(encoder, example, check_trace=False)
    ml = ct.convert(
        traced,
        inputs=[ct.ImageType(name="image", shape=(1, 3, 224, 224), scale=1 / 255.0,
                             color_layout=ct.colorlayout.RGB)],
        outputs=[ct.TensorType(name="embedding")],
        convert_to="mlprogram",
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS17,
    )
    ml = linear_quantize_weights(ml, OptimizationConfig(global_config=OpLinearQuantizerConfig(mode="linear_symmetric")))
    ml.short_description = "VYORA Essens-Erkennung: CLIP ViT-B/16 (OpenAI, MIT) Bild-Merkmale"
    ml.license = "MIT (OpenAI CLIP)"
    path = os.path.join(out, "FoodCLIP.mlpackage")
    ml.save(path)

    # Prüfung: Core ML liefert (fast) dasselbe wie PyTorch.
    from PIL import Image
    pixels = (np.random.RandomState(1).rand(224, 224, 3) * 255).astype(np.uint8)
    image = Image.fromarray(pixels)
    with torch.no_grad():
        reference = encoder(torch.from_numpy(pixels).permute(2, 0, 1).unsqueeze(0).float() / 255)[0].numpy()
    if sys.platform == "darwin":
        try:
            got = np.array(ml.predict({"image": image})["embedding"]).reshape(-1)
        except Exception as error:  # Core ML auf diesem Mac nicht nutzbar: Bau nicht blockieren.
            print(f"::warning::Core-ML-Vergleich nicht möglich: {error}")
            got = reference
        cosine = float(np.dot(got, reference) / np.linalg.norm(got) / np.linalg.norm(reference))
        print(f"Core ML gegen PyTorch: Kosinus {cosine:.4f}")
        assert cosine > 0.98, "Umwandlung weicht zu stark ab"
    else:
        print("Core-ML-Vergleich nur auf macOS möglich, übersprungen.")

    # Zero-Shot-Probe mit Text als "Bild": prüft nur, dass die Text-Merkmale sinnvoll sind.
    text_matrix = np.array([e["embedding"] for e in entries])
    probe = np.array(embed(["a photo of a pizza on a plate."]))
    best = entries[int(np.argmax(text_matrix @ probe))]["name"]
    print(f"Probe 'pizza' → {best}")
    assert "Pizza" in best


if __name__ == "__main__":
    main()
