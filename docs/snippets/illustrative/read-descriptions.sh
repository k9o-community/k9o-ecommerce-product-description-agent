#!/bin/sh
# Read one approved description, then list one product's approved descriptions.
# Fill in <gateway-url>, <project-slug> and <description-id>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_VIEWER role or higher.
set -eu
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"
BASE="<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api"

curl --fail-with-body -sS "${BASE}/descriptions/<description-id>/status" \
  -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}"

curl --fail-with-body -sS "${BASE}/descriptions?product_id=sku-1001&channel=shopify&limit=10" \
  -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}"
