#!/bin/sh
# Propose an approved description as the `description` field of its product.
# Fill in <gateway-url>, <project-slug> and <description-id>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_EDITOR role or higher.
set -eu
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"

curl --fail-with-body -sS -X POST \
  "<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api/descriptions/<description-id>/apply" \
  -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}"
