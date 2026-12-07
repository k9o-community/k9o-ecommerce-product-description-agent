#!/bin/sh
# Generate one product description and queue it for approval.
# Fill in <gateway-url> and <project-slug>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_EDITOR role or higher.
set -eu
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"

curl --fail-with-body -sS -X POST \
  "<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api/descriptions/generate" \
  -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "channel": "shopify",
    "product_id": "sku-1001",
    "source": "shopify",
    "title": "Milano Slim Wallet",
    "brand": "Milano",
    "category": "accessories",
    "price_major_units": "189.00",
    "currency": "USD",
    "features": ["Full-grain leather", "Four card slots", "ID window"],
    "materials": ["leather"],
    "forbidden_words": ["revolutionary"]
  }'
