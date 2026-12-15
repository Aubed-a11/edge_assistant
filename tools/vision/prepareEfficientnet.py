"""Préparation, téléchargement et vérification d'EfficientNet-Lite0 (float32 & int8).

Ce script :
1. Télécharge les modèles officiels Google MediaPipe EfficientNet-Lite0
   (classification ImageNet, entrée 224x224x3) :
   - `efficientnet_lite0_float32.tflite` (référence cloud)
   - `efficientnet_lite0_int8.tflite` (modèle mobile quantifié int8 sur ImageNet)
2. Extrait le fichier d'étiquettes embarqué dans les métadonnées TFLite vers
   `models/tflite/imagenet_labels.txt` (ou télécharge la liste ImageNet
   standard en secours) pour garantir l'alignement exact des indices.
3. Utilise les photos réelles en cache (`models/tflite/calibration_cache/val_sample/`
   ou `models/tflite/calibration_images/`) pour vérifier les deux fichiers `.tflite`.
4. Exécute une inférence de contrôle sur chaque modèle et affiche les types de
   tenseurs, paramètres de quantification, latence PC et prédiction top-1.
"""

from __future__ import annotations

import tarfile
import time
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
import tensorflow as tf
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
OUTPUT_DIR = REPO_ROOT / "models" / "tflite"
CUSTOM_CALIBRATION_DIR = OUTPUT_DIR / "calibration_images"
CACHE_DIR = OUTPUT_DIR / "calibration_cache"

EFFICIENTNET_LITE0_FP32_URL = (
    "https://storage.googleapis.com/mediapipe-models/"
    "image_classifier/efficientnet_lite0/float32/1/efficientnet_lite0.tflite"
)
EFFICIENTNET_LITE0_INT8_URL = (
    "https://storage.googleapis.com/mediapipe-models/"
    "image_classifier/efficientnet_lite0/int8/1/efficientnet_lite0.tflite"
)
IMAGENET_LABELS_URL = (
    "https://storage.googleapis.com/download.tensorflow.org/data/ImageNetLabels.txt"
)
IMAGENETTE_VAL_URL = "https://s3.amazonaws.com/fast-ai-imageclas/imagenette2-320.tgz"

INPUT_SIZE = (224, 224)
MAX_CALIBRATION_IMAGES = 100
IMAGES_PER_CLASS = 10
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}


def download_imagenet_labels(output_dir: Path) -> Path:
    """Télécharge et aligne les 1000 étiquettes ImageNet (sans 'background')."""
    labels_path = output_dir / "imagenet_labels.txt"
    if labels_path.exists() and labels_path.stat().st_size > 0:
        return labels_path

    print(f"[1/5] Téléchargement des étiquettes ImageNet (secours) -> {labels_path}")
    with urllib.request.urlopen(IMAGENET_LABELS_URL, timeout=30) as resp:
        raw_lines = [
            line.strip()
            for line in resp.read().decode("utf-8").splitlines()
            if line.strip()
        ]

    if len(raw_lines) == 1001 and raw_lines[0].lower() == "background":
        raw_lines = raw_lines[1:]

    labels_path.write_text("\n".join(raw_lines) + "\n", encoding="utf-8")
    return labels_path


def extract_embedded_labels(model_path: Path, output_path: Path) -> Path | None:
    """Extrait le fichier labels.txt embarqué dans les métadonnées TFLite si présent."""
    if not model_path.exists() or not zipfile.is_zipfile(model_path):
        return None

    with zipfile.ZipFile(model_path, "r") as zf:
        label_entries = [
            name
            for name in zf.namelist()
            if name.lower().endswith(".txt") and "label" in Path(name).name.lower()
        ]
        if not label_entries:
            return None

        raw_text = zf.read(label_entries[0]).decode("utf-8")
        lines = [line.strip() for line in raw_text.splitlines() if line.strip()]
        if not lines:
            return None

        output_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(
            f"[4/5] Étiquettes embarquées extraites ({len(lines)} classes) "
            f"depuis {model_path.name} -> {output_path}"
        )
        return output_path


def _collect_image_files(folder: Path) -> list[Path]:
    if not folder.exists():
        return []
    return sorted(
        p for p in folder.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_EXTENSIONS
    )


def ensure_calibration_images() -> list[Path]:
    """Récupère des photos réelles pour la vérification et la calibration locale."""
    custom_images = _collect_image_files(CUSTOM_CALIBRATION_DIR)
    if custom_images:
        print(
            f"[2/5] Utilisation de {min(len(custom_images), MAX_CALIBRATION_IMAGES)} "
            f"images locales depuis {CUSTOM_CALIBRATION_DIR}"
        )
        return custom_images[:MAX_CALIBRATION_IMAGES]

    cached_dir = CACHE_DIR / "val_sample"
    cached_images = _collect_image_files(cached_dir)
    if len(cached_images) >= 20:
        print(
            f"[2/5] Réutilisation de {min(len(cached_images), MAX_CALIBRATION_IMAGES)} "
            f"images ImageNet en cache ({cached_dir})"
        )
        return cached_images[:MAX_CALIBRATION_IMAGES]

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    cached_dir.mkdir(parents=True, exist_ok=True)
    tgz_path = CACHE_DIR / "imagenette2-320.tgz"

    if not tgz_path.exists():
        print("[2/5] Téléchargement de l'échantillon ImageNet (imagenette2-320)...")
        urllib.request.urlretrieve(IMAGENETTE_VAL_URL, tgz_path)

    print("[2/5] Extraction de 100 photos de validation (10 par classe)...")
    per_class_counts: dict[str, int] = {}
    total = 0
    with tarfile.open(tgz_path, "r:gz") as tar:
        for member in tar.getmembers():
            if total >= MAX_CALIBRATION_IMAGES:
                break
            if not member.isfile():
                continue
            parts = Path(member.name).parts
            # Structure attendue : imagenette2-320/val/<classe>/<fichier>.JPEG
            if len(parts) < 4 or parts[1] != "val":
                continue
            suffix = Path(member.name).suffix.lower()
            if suffix not in IMAGE_EXTENSIONS:
                continue
            class_name = parts[2]
            if per_class_counts.get(class_name, 0) >= IMAGES_PER_CLASS:
                continue

            extracted = tar.extractfile(member)
            if extracted is None:
                continue
            target_file = cached_dir / f"{class_name}_{Path(member.name).name}"
            target_file.write_bytes(extracted.read())
            per_class_counts[class_name] = per_class_counts.get(class_name, 0) + 1
            total += 1

    return _collect_image_files(cached_dir)[:MAX_CALIBRATION_IMAGES]


def download_model(url: str, output_path: Path, label: str) -> Path:
    """Télécharge un modèle TFLite officiel si absent ou vide."""
    if output_path.exists() and output_path.stat().st_size > 0:
        size_mb = output_path.stat().st_size / (1024 * 1024)
        print(f"[3/5] Modèle {label} déjà présent ({size_mb:.2f} Mo) -> {output_path.name}")
        return output_path

    print(f"[3/5] Téléchargement du modèle {label} -> {output_path.name}")
    urllib.request.urlretrieve(url, output_path)
    size_mb = output_path.stat().st_size / (1024 * 1024)
    print(f"      Téléchargé ({size_mb:.2f} Mo)")
    return output_path


def load_image_uint8(image_path: Path) -> np.ndarray:
    """Charge et redimensionne une image en tenseur RGB uint8 [1, 224, 224, 3]."""
    with Image.open(image_path) as img:
        rgb = img.convert("RGB").resize(INPUT_SIZE, Image.Resampling.BILINEAR)
        arr_u8 = np.asarray(rgb, dtype=np.uint8)
    return np.expand_dims(arr_u8, axis=0)


def _prepare_input_tensor(sample_u8: np.ndarray, in_dtype: np.dtype) -> np.ndarray:
    """Adapte le tenseur uint8 [0..255] au dtype attendu par le modèle TFLite."""
    if in_dtype == np.uint8:
        return sample_u8
    if in_dtype == np.int8:
        return (sample_u8.astype(np.int32) - 128).astype(np.int8)
    # Normalisation standard EfficientNet-Lite float32 : [-1.0, 1.0].
    return (sample_u8.astype(np.float32) - 127.5) / 127.5


def _dequantize_output(raw_out: np.ndarray, out_details: dict) -> np.ndarray:
    """Convertit la sortie TFLite en float32 si le tenseur de sortie est quantifié."""
    out_dtype = out_details["dtype"]
    if out_dtype in (np.uint8, np.int8):
        scale, zero_point = out_details["quantization"]
        if scale and scale > 0:
            return (raw_out.astype(np.float32) - zero_point) * scale
    return raw_out.astype(np.float32)


def _softmax(logits: np.ndarray) -> np.ndarray:
    shifted = logits - np.max(logits)
    exps = np.exp(shifted)
    return exps / np.sum(exps)


def verify_tflite_models(
    sample_image: Path,
    labels: list[str],
    model_paths: list[Path],
) -> None:
    """Vérifie les tenseurs, la latence PC et le top-1 de chaque modèle TFLite."""
    print(f"\n[5/5] Vérification des modèles sur : {sample_image.name}")
    sample_u8 = load_image_uint8(sample_image)

    for model_path in model_paths:
        interpreter = tf.lite.Interpreter(model_path=str(model_path))
        interpreter.allocate_tensors()

        in_details = interpreter.get_input_details()[0]
        out_details = interpreter.get_output_details()[0]
        in_dtype = in_details["dtype"]
        out_dtype = out_details["dtype"]

        tensor_input = _prepare_input_tensor(sample_u8, in_dtype)
        interpreter.set_tensor(in_details["index"], tensor_input)

        t0 = time.perf_counter()
        interpreter.invoke()
        elapsed_ms = (time.perf_counter() - t0) * 1000.0

        raw_out = interpreter.get_tensor(out_details["index"])[0]
        scores = _dequantize_output(raw_out, out_details)
        score_sum = float(np.sum(scores))
        # Les modèles MediaPipe intègrent déjà une couche Softmax (la version int8
        # quantifiée en uint8 perd légèrement sur la somme à cause de l'arrondi 1/256).
        is_prob = bool(
            np.min(scores) >= 0.0
            and np.max(scores) <= 1.0 + 1e-4
            and 0.5 <= score_sum <= 1.05
        )
        probs = scores if is_prob else _softmax(scores)

        top_idx = int(np.argmax(probs))
        top_label = labels[top_idx] if top_idx < len(labels) else f"class_{top_idx}"
        size_mb = model_path.stat().st_size / (1024 * 1024)

        print(
            f"  - {model_path.name} ({size_mb:.2f} Mo)\n"
            f"      in : dtype={in_dtype.__name__}, shape={tuple(in_details['shape'])}, "
            f"quant={in_details['quantization']}\n"
            f"      out: dtype={out_dtype.__name__}, shape={tuple(out_details['shape'])}, "
            f"quant={out_details['quantization']}\n"
            f"      latence PC={elapsed_ms:.1f} ms | "
            f"top-1[{top_idx}]='{top_label}' ({probs[top_idx] * 100:.1f}%)"
        )


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    calibration_images = ensure_calibration_images()
    if not calibration_images:
        raise RuntimeError("Aucune image de test trouvée.")

    fp32_path = OUTPUT_DIR / "efficientnet_lite0_float32.tflite"
    int8_path = OUTPUT_DIR / "efficientnet_lite0_int8.tflite"

    download_model(EFFICIENTNET_LITE0_FP32_URL, fp32_path, "float32 (cloud)")
    download_model(EFFICIENTNET_LITE0_INT8_URL, int8_path, "int8 (mobile)")

    labels_path = OUTPUT_DIR / "imagenet_labels.txt"
    extracted = extract_embedded_labels(int8_path, labels_path) or extract_embedded_labels(
        fp32_path, labels_path
    )
    if extracted is None:
        labels_path = download_imagenet_labels(OUTPUT_DIR)

    labels = labels_path.read_text(encoding="utf-8").splitlines()

    verify_tflite_models(
        sample_image=calibration_images[0],
        labels=labels,
        model_paths=[fp32_path, int8_path],
    )
    print(f"\nTerminé. Fichiers prêts dans : {OUTPUT_DIR}")


if __name__ == "__main__":
    main()
