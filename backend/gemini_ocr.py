import base64
import io
import json
import os
import re

import requests
from PIL import Image


GEMINI_API_KEY = os.environ.get("GEMINI_API_KEY", "")
GEMINI_MODEL = "gemini-2.5-flash"
GEMINI_URL = (
    "https://generativelanguage.googleapis.com/v1beta"
    f"/models/{GEMINI_MODEL}:generateContent"
    f"?key={GEMINI_API_KEY}"
)

RECEIPT_PROMPT = """
You are a receipt data extractor for a Pakistani finance app.
Your only job is to read this receipt image and extract data.
You do NOT categorize. You do NOT give advice.

STRICT OUTPUT RULE:
Return ONLY a valid JSON object.
No explanation. No markdown. No extra text before or after.
Start your response with { and end with }

EXTRACTION RULES:

1. merchant
   The business or shop name from the top of the receipt.
   Just the name. No address, no phone, no NTN, no STN.
   If unclear or not found return null.

2. items
   List of purchased products or services only.
   Include item names as written on the receipt.
   EXCLUDE: tax lines, GST, discount lines, receipt number,
   date, time, cashier name, table number, loyalty points,
   subtotal lines, total lines.
   If no items found return empty list [].

3. total_amount
   The FINAL amount the customer paid.
   Look for these keywords (English or Urdu):
   Total, Grand Total, Net Amount, Amount Due,
   Net Payable, Payable, Kul Raqam, Kul, Jama,
   Amount Payable
   Return as a plain number only.
   No currency symbol. No commas. No spaces.
   Example: 1250.50 not Rs.1,250.50
   If not found return null.

4. extraction_confidence
   high   — receipt is clear and all fields found
   medium — receipt is partially readable
   low    — receipt is blurry, cut off, or unreadable

Handle these cases:
- Urdu text mixed with English: read both scripts
- Thermal printer receipts: handle faded text
- Handwritten amounts: read carefully
- Columnar format (Item, Qty, Price): read the total row
- Multiple receipts in one image: use the first receipt

Return ONLY this exact JSON:
{
  "merchant": "business name or null",
  "items": ["item1", "item2"],
  "total_amount": 0.0,
  "extraction_confidence": "high/medium/low"
}
"""


def _resize_and_compress(image_bytes: bytes) -> bytes:
    try:
        with Image.open(io.BytesIO(image_bytes)) as image:
            if image.mode in ("RGBA", "P"):
                image = image.convert("RGB")
            elif image.mode != "RGB":
                image = image.convert("RGB")

            max_side = max(image.size)
            if max_side > 1200:
                scale = 1200 / float(max_side)
                new_size = (
                    max(1, int(image.width * scale)),
                    max(1, int(image.height * scale)),
                )
                image = image.resize(new_size, Image.Resampling.LANCZOS)

            quality = 85
            while quality >= 40:
                output = io.BytesIO()
                image.save(output, format="JPEG", quality=quality, optimize=True)
                compressed_bytes = output.getvalue()
                if len(compressed_bytes) <= 512 * 1024 or quality == 40:
                    return compressed_bytes
                quality -= 10
    except Exception:
        return image_bytes

    return image_bytes


def _call_gemini(image_bytes: bytes):
    if not GEMINI_API_KEY:
        return None

    try:
        compressed_bytes = _resize_and_compress(image_bytes)
        base64_string = base64.b64encode(compressed_bytes).decode("utf-8")
        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": RECEIPT_PROMPT},
                        {
                            "inline_data": {
                                "mime_type": "image/jpeg",
                                "data": base64_string,
                            }
                        },
                    ]
                }
            ],
            "generationConfig": {
                "temperature": 0.1,
                "maxOutputTokens": 300,
            },
        }
        response = requests.post(GEMINI_URL, json=payload, timeout=15)
        response.raise_for_status()
        data = response.json()
        return data["candidates"][0]["content"]["parts"][0]["text"]
    except Exception:
        return None


def _parse_gemini_response(raw_text: str):
    if not raw_text:
        return None

    text = raw_text.strip()
    text = text.replace("```json", "").replace("```", "").strip()

    start = text.find("{")
    end = text.rfind("}")
    if start == -1 or end == -1 or end < start:
        return None

    text = text[start : end + 1]

    try:
        return json.loads(text)
    except json.JSONDecodeError:
        pass

    cleaned_text = re.sub(r",\s*}", "}", text)
    cleaned_text = re.sub(r",\s*]", "]", cleaned_text)

    try:
        return json.loads(cleaned_text)
    except json.JSONDecodeError:
        return None


def _validate_and_clean(raw_dict: dict):
    merchant = raw_dict.get("merchant")
    if isinstance(merchant, str):
        merchant = merchant.strip()[:100]
    if not merchant:
        merchant = "unknown"

    raw_items = raw_dict.get("items")
    items = []
    if isinstance(raw_items, list):
        for raw_item in raw_items:
            if isinstance(raw_item, str):
                item = raw_item.strip()
                if item:
                    items.append(item)
            if len(items) >= 10:
                break

    item = ", ".join(items) if items else "unknown"

    total_amount = raw_dict.get("total_amount")
    try:
        total_amount = float(total_amount)
        if not 10 <= total_amount <= 10_000_000:
            total_amount = 0.0
    except (TypeError, ValueError):
        total_amount = 0.0

    extraction_confidence = raw_dict.get("extraction_confidence")
    if extraction_confidence not in {"high", "medium", "low"}:
        extraction_confidence = "medium"

    return {
        "merchant": merchant,
        "items": items,
        "item": item,
        "total_amount": total_amount,
        "extraction_confidence": extraction_confidence,
    }


def extract_receipt_with_gemini(image_bytes: bytes):
    raw_text = _call_gemini(image_bytes)
    if raw_text is None:
        return None
    parsed = _parse_gemini_response(raw_text)
    if parsed is None:
        return None
    return _validate_and_clean(parsed)
