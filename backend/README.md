# FinWise Heroku API

This folder is a ready-to-push Heroku deployment for the FinWise OCR/VTT transaction categorizer.

## Included artifacts

- `serve_finwise_categorizer.py`
- `model_linearsvc.pkl`
- `label_mapping.json`
- `item_word_vectorizer.pkl`
- `item_char_vectorizer.pkl`
- `merch_char_vectorizer.pkl`
- `combined_word_vectorizer.pkl`
- `amount_scaler.pkl`
- `merchant_dict.json`

The active Heroku deploy files now use the current OCR/VTT artifact bundle copied from `lib/data/ocrvtt`.

## Deploy

```bash
cd /Users/farzam/StudioProjects/finwise-main/finwise-heroku-api
git init
git add .
git commit -m "Deploy FinWise model API"
heroku login
heroku create your-finwise-model-api
git push heroku main
```

If your local Git default branch is `master`, use:

```bash
git push heroku master:main
```

## Test

```bash
curl -X POST https://your-finwise-model-api.herokuapp.com/api/ai/categorize/ \
  -H "Content-Type: application/json" \
  -d '{"merchant":"kfc","item":"zinger burger","amount":850,"merch_type":"single","source":"voice"}'
```

## Flutter app

Point the app at Heroku with:

```bash
flutter run --dart-define=TRANSACTION_CATEGORIZER_URL=https://your-finwise-model-api.herokuapp.com/api/ai/categorize/
```
