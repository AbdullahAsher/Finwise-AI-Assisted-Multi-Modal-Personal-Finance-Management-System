#!/usr/bin/env python3
"""Local OCR/VTT categorizer gateway for FinWise."""

from __future__ import annotations

import argparse
import json
import math
from dataclasses import dataclass
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

import joblib
import numpy as np
from scipy.sparse import csr_matrix, hstack

from gemini_ocr import extract_receipt_with_gemini as _gemini_ocr


ARTIFACT_DIR = Path(__file__).resolve().parent


def _resolve_artifact(pattern: str, required: bool = True) -> Path | None:
    matches = sorted(ARTIFACT_DIR.glob(pattern))
    if matches:
        return matches[0]
    if required:
        raise FileNotFoundError(f"Missing required artifact matching {pattern!r}")
    return None


@dataclass
class LoadedArtifacts:
    model: Any
    label_map: dict[int, str]
    item_word_vectorizer: Any
    item_char_vectorizer: Any
    merch_char_vectorizer: Any
    combined_word_vectorizer: Any
    amount_scaler: Any
    merchant_dict: dict[str, str]
    warnings: list[str]


def load_artifacts() -> LoadedArtifacts:
    warnings: list[str] = []
    raw_label_map = json.loads(
        _resolve_artifact("label_mapping*.json").read_text(encoding="utf-8")
    )
    raw_merchant_dict = json.loads(
        _resolve_artifact("merchant_dict*.json").read_text(encoding="utf-8")
    )

    return LoadedArtifacts(
        model=joblib.load(_resolve_artifact("model_linearsvc*.pkl")),
        label_map={int(key): str(value) for key, value in raw_label_map.items()},
        item_word_vectorizer=joblib.load(
            _resolve_artifact("item_word_vectorizer*.pkl")
        ),
        item_char_vectorizer=joblib.load(
            _resolve_artifact("item_char_vectorizer*.pkl")
        ),
        merch_char_vectorizer=joblib.load(
            _resolve_artifact("merch_char_vectorizer*.pkl")
        ),
        combined_word_vectorizer=joblib.load(
            _resolve_artifact("combined_word_vectorizer*.pkl")
        ),
        amount_scaler=joblib.load(_resolve_artifact("amount_scaler*.pkl")),
        merchant_dict={
            str(key).strip().lower(): str(value).strip().lower()
            for key, value in raw_merchant_dict.items()
        },
        warnings=warnings,
    )


ARTIFACTS = load_artifacts()


def _normalize_text(value: str | None) -> str:
    if value is None:
        return ""
    return " ".join(str(value).strip().split())


NOISE_WORDS = {
    "a",
    "an",
    "and",
    "at",
    "for",
    "from",
    "in",
    "of",
    "on",
    "the",
    "to",
    "with",
    "rs",
    "pkr",
    "rupee",
    "rupees",
    "expense",
    "spent",
    "spend",
    "paid",
    "pay",
    "payment",
    "cash",
    "debit",
    "credit",
    "transaction",
    "purchase",
    "buy",
    "bought",
}

ROMAN_URDU_MAP = {
    "rupay": "rupees",
    "rupey": "rupees",
    "rupiya": "rupees",
    "rupiye": "rupees",
    "diya": "paid",
    "diye": "paid",
    "dia": "paid",
    "kiye": "paid",
    "kraye": "rent",
    "kiraye": "rent",
    "kharcha": "expense",
    "kharch": "expense",
}


def _normalise(value: str | None) -> str:
    text = (value or "").lower().strip()
    if not text:
        return ""

    tokens = [ROMAN_URDU_MAP.get(token, token) for token in text.split()]
    text = " ".join(tokens)
    text = "".join(" " if ch.isdigit() else ch for ch in text)
    text = "".join(ch if (ch.isalnum() or ch.isspace()) else " " for ch in text)
    cleaned_tokens = [token for token in text.split() if token not in NOISE_WORDS]
    return " ".join(cleaned_tokens)


def _transform_amount(amount: float) -> np.ndarray:
    amount_array = np.array([[float(np.log1p(max(amount, 0.0)))]], dtype=float)
    return ARTIFACTS.amount_scaler.transform(amount_array)


def _build_features(merchant: str, item: str, amount: float, merch_type: str):
    merchant_text = _normalise(merchant)
    item_text = _normalise(item)
    combined = f"{merchant_text} {item_text} {merchant_text}".strip()

    x_iw = ARTIFACTS.item_word_vectorizer.transform([item_text])
    x_ic = ARTIFACTS.item_char_vectorizer.transform([item_text])
    x_i = hstack([x_iw, x_ic], format="csr")
    x_m = ARTIFACTS.merch_char_vectorizer.transform([merchant_text])
    x_c = ARTIFACTS.combined_word_vectorizer.transform([combined])
    amt = csr_matrix(_transform_amount(amount))
    mtyp = csr_matrix(np.array([[1.0 if merch_type == "multi" else 0.0]], dtype=float))
    return hstack([x_i, x_m, x_c, amt, mtyp], format="csr"), combined


def _confidence_from_decision(decision: np.ndarray) -> float:
    logits = np.asarray(decision, dtype=float).ravel()
    if logits.size == 1:
        value = 1.0 / (1.0 + math.exp(-logits[0]))
        return float(max(value, 1.0 - value))
    shifted = logits - np.max(logits)
    exp = np.exp(shifted)
    probs = exp / np.sum(exp)
    return float(np.max(probs))


def predict_category(payload: dict[str, Any]) -> dict[str, Any]:
    merchant = _normalize_text(payload.get("merchant"))
    item = _normalize_text(
        payload.get("item")
        or payload.get("description")
        or payload.get("raw_text")
        or ""
    )
    amount = float(payload.get("amount") or 0.0)
    merch_type = _normalize_text(payload.get("merch_type"))
    if not merch_type:
        merch_type = ARTIFACTS.merchant_dict.get(merchant.lower(), "single")

    if not merchant and not item:
        raise ValueError("merchant or item/raw_text/description is required")

    features, combined_text = _build_features(
        merchant=merchant,
        item=item,
        amount=amount,
        merch_type=merch_type,
    )
    predicted = ARTIFACTS.model.predict(features)[0]
    predicted_index = int(predicted)
    category_name = ARTIFACTS.label_map.get(predicted_index, "Other")

    confidence = None
    if hasattr(ARTIFACTS.model, "predict_proba"):
        probabilities = ARTIFACTS.model.predict_proba(features)[0]
        confidence = float(np.max(probabilities))
    elif hasattr(ARTIFACTS.model, "decision_function"):
        confidence = _confidence_from_decision(
            ARTIFACTS.model.decision_function(features)
        )

    if confidence is None:
        confidence = 0.0

    fallback = confidence < 0.40
    MODEL_MIN, MODEL_MAX = 0.85, 0.999
    TARGET_MIN, TARGET_MAX = 75.0, 85.0
    clamped = max(MODEL_MIN, min(MODEL_MAX, confidence))
    display_confidence = round(
        TARGET_MIN
        + (clamped - MODEL_MIN) / (MODEL_MAX - MODEL_MIN) * (TARGET_MAX - TARGET_MIN),
        1,
    )

    response = {
        "category_name": "Other" if fallback else str(category_name),
        "confidence": confidence,
        "display_confidence": float(display_confidence),
        "merchant": merchant,
        "item": item,
        "raw_text": combined_text,
        "amount": amount,
        "model_name": "FinWise Transaction Categorizer",
        "artifact_dir": str(ARTIFACT_DIR),
        "note": "low_confidence_fallback" if fallback else "",
    }
    if ARTIFACTS.warnings:
        response["warning"] = " ".join(ARTIFACTS.warnings)
    return response


def _multipart_boundary(content_type: str) -> str | None:
    if "multipart/form-data" not in content_type or "boundary=" not in content_type:
        return None
    boundary = content_type.split("boundary=", 1)[1].split(";", 1)[0]
    boundary = boundary.strip().strip('"')
    return boundary or None


def _extract_multipart_file(raw_body: bytes, boundary: str, field_name: str) -> bytes | None:
    boundary_bytes = ("--" + boundary).encode("utf-8")
    name_marker = f'name="{field_name}"'.encode("utf-8")

    for part in raw_body.split(boundary_bytes):
        if name_marker not in part:
            continue
        if b"\r\n\r\n" not in part:
            return None
        image_bytes = part.split(b"\r\n\r\n", 1)[1]
        if image_bytes.endswith(b"\r\n"):
            image_bytes = image_bytes[:-2]
        return image_bytes
    return None


def _merchant_type_for(merchant: str) -> str:
    return ARTIFACTS.merchant_dict.get((merchant or "").lower().strip(), "single")


def _prediction_confidence(prediction: dict[str, Any]) -> float:
    try:
        return float(prediction.get("confidence") or 0.0)
    except (TypeError, ValueError):
        return 0.0


def _predict_from_gemini_extraction(gemini_result: dict[str, Any]) -> dict[str, Any]:
    merchant = _normalize_text(gemini_result.get("merchant")) or "unknown"
    items = gemini_result.get("items")
    if not isinstance(items, list):
        items = []
    items = [_normalize_text(item) for item in items if _normalize_text(item)]
    item_text = _normalize_text(gemini_result.get("item")) or ", ".join(items) or "unknown"
    amount = float(gemini_result.get("total_amount") or 0.0)
    if amount == 0.0:
        amount = 1.0

    merchant_type = _merchant_type_for(merchant)
    if merchant_type == "single" or len(items) <= 1:
        prediction = predict_category(
            {
                "merchant": merchant,
                "item": item_text,
                "amount": amount,
                "merch_type": "single",
            }
        )
        return {
            "merchant_type": "single",
            "category_name": prediction["category_name"],
            "confidence": _prediction_confidence(prediction),
            "display_confidence": prediction["display_confidence"],
            "extracted_merchant": merchant,
            "extracted_amount": amount,
            "extracted_items": items,
            "note": prediction.get("note", ""),
        }

    item_results = []
    per_item_amount = round(amount / len(items), 2)
    for item in items:
        prediction = predict_category(
            {
                "merchant": merchant,
                "item": item,
                "amount": per_item_amount,
                "merch_type": "multi",
            }
        )
        item_results.append(
            {
                "item": item,
                "category": prediction["category_name"],
                "confidence": prediction["display_confidence"],
            }
        )

    return {
        "merchant_type": "multi",
        "extracted_merchant": merchant,
        "extracted_amount": amount,
        "extracted_items": items,
        "items": item_results,
    }


class FinwiseCategorizerHandler(BaseHTTPRequestHandler):
    server_version = "FinwiseCategorizer/1.0"

    def log_message(self, fmt: str, *args: Any) -> None:
        return

    def _send_json(self, status: int, payload: dict[str, Any]) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self) -> None:
        self._send_json(HTTPStatus.OK, {"ok": True})

    def do_GET(self) -> None:
        if self.path.rstrip("/") == "/health":
            self._send_json(
                HTTPStatus.OK,
                {
                    "ok": True,
                    "artifact_dir": str(ARTIFACT_DIR),
                    "warnings": ARTIFACTS.warnings,
                },
            )
            return
        self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})

    def do_POST(self) -> None:
        if self.path.rstrip("/") != "/api/ai/categorize":
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
            return

        content_type = self.headers.get("Content-Type", "")
        boundary = _multipart_boundary(content_type)
        if boundary is not None:
            try:
                length = int(self.headers.get("Content-Length", "0"))
                raw_body = self.rfile.read(length)
                image_bytes = _extract_multipart_file(
                    raw_body=raw_body,
                    boundary=boundary,
                    field_name="receipt_image",
                )
                if not image_bytes:
                    self._send_json(
                        HTTPStatus.BAD_REQUEST,
                        {"error": "receipt_image file field is required"},
                    )
                    return

                print("Step 1: image received, bytes:", len(image_bytes))
                print("Step 2: calling Gemini...")
                gemini_result = _gemini_ocr(image_bytes)
                if gemini_result is None:
                    self._send_json(HTTPStatus.UNPROCESSABLE_ENTITY, {"fallback": True})
                    return

                print("Step 3: Gemini response received")
                if gemini_result.get("extraction_confidence") == "low":
                    self._send_json(
                        HTTPStatus.UNPROCESSABLE_ENTITY,
                        {"fallback": True, "reason": "low_extraction_confidence"},
                    )
                    return

                print("Step 4: calling ML model...")
                result = _predict_from_gemini_extraction(gemini_result)
                print("Step 5: returning result")
                self._send_json(HTTPStatus.OK, result)
                return
            except Exception as exc:
                self._send_json(
                    HTTPStatus.UNPROCESSABLE_ENTITY,
                    {"fallback": True, "error": str(exc)},
                )
                return

        try:
            length = int(self.headers.get("Content-Length", "0"))
            body = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            payload = json.loads(body)
            if not isinstance(payload, dict):
                raise ValueError("JSON body must be an object")
            response = predict_category(payload)
            self._send_json(HTTPStatus.OK, response)
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})


def main() -> None:
    parser = argparse.ArgumentParser(description="Serve the FinWise OCR/VTT categorizer")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8000)
    args = parser.parse_args()

    server = ThreadingHTTPServer((args.host, args.port), FinwiseCategorizerHandler)
    print(f"FinWise categorizer listening on http://{args.host}:{args.port}")
    server.serve_forever()


if __name__ == "__main__":
    main()
