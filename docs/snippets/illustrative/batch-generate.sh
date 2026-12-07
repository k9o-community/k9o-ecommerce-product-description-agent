#!/bin/sh
# Generate descriptions for several products in one call (1 to 25).
# Fill in <gateway-url> and <project-slug>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_EDITOR role or higher.
set -eu
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"

curl --fail-with-body -sS -X POST \
  "<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api/descriptions/batch-generate" \
  -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "channel": "amazon",
    "tone": "casual",
    "products": [
      { "product_id": "sku-1001", "source": "shopify", "title": "Milano Slim Wallet", "brand": "Milano", "category": "accessories", "price_major_units": "189.00", "currency": "USD", "features": ["Full-grain leather", "Four card slots"] },
      { "product_id": "sku-1002", "source": "shopify", "title": "Milano Card Holder", "brand": "Milano", "category": "accessories", "price_major_units": "79.00", "currency": "USD", "features": [] }
    ]
  }'
