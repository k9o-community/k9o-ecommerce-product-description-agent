# Usage guide: E-commerce Product Description Agent

For integrators and operators. Each task starts from a project with the extension installed and ends in a result you can check. Placeholders: `<gateway-url>`, `<project-slug>`, `<description-id>`, and the environment variable `K9O_OPERATOR_TOKEN` (an operator token). Routes, fields and errors are in the [API reference](api-reference.md).

Operators reach this extension only through the extension forwarder, signed in with a Console or CLI session. A personal access token is refused.

## Contents

0. [Create the collections](#create-the-collections)
1. [Send the first product and read the proposal](#1-send-the-first-product-and-read-the-proposal)
2. [Approve the proposal and read the record](#2-approve-the-proposal-and-read-the-record)
3. [Generate for a batch of products](#3-generate-for-a-batch-of-products)
4. [Change what the agent is told](#4-change-what-the-agent-is-told)
5. [Apply a description to its product](#5-apply-a-description-to-its-product)
6. [Erase a product's descriptions](#6-erase-a-products-descriptions)

A concept first: every result of this agent is a proposal. A proposal is a change waiting for an admin to approve it in the platform approval queue. Until then it is not stored, and the read routes do not return it.

## Create the collections

**Goal**: Have the two documents collections the agent uses in the project before the first call.

The agent does not create collections. An operator creates each one in the Console (Data > Collections) before first use:

| Collection | Used for |
|---|---|
| `product_descriptions` | The agent's own records: every generated description is proposed into it, and the read, list, apply and erase routes read it. |
| `products` | The merchant's products: the apply route proposes a change to the `description` field of one product here. Create it only if you use the apply route. |

A route that reaches a collection that does not exist answers 409 with the code `COLLECTION_MISSING` and the collection's name. Create that collection and send the call again.

## 1. Send the first product and read the proposal

**Goal**: Generate the copy for one product and see the proposal that waits for approval.

**Before you start**

- The extension is installed in the project.
- You hold an operator token with the `PROJECT_EDITOR` role or higher, in `K9O_OPERATOR_TOKEN`.
- An admin of the project can approve the proposal (task 2).

**Steps**

1. Call [`POST /descriptions/generate`](api-reference.md#post-descriptionsgenerate) with `channel` set to `shopify` and the required fields `product_id`, `source`, `title`, `brand`, `category`, `price_major_units`, `currency` and `features`. Add `forbidden_words` to keep a word out of every text. The call is shown in `snippets/illustrative/generate-description.sh` (curl twin: `snippets/illustrative/generate-description.sh`).
2. Read the answer: status 200 with `description_id`, `status`, `retry_count`, the descriptions, the SEO texts, `target_keywords` and `tone_classification`. The fields are in the [reference](api-reference.md#post-descriptionsgenerate).
3. Keep the `description_id`. `retry_count` is the number of extra model calls the agent made because a constraint was broken.

**Check**: `status` is `queued`. A proposal for the `product_descriptions` collection is waiting in Approvals. Reading `GET /descriptions/<description-id>/status` now answers 404, which is expected.

**When it goes wrong**

- 400 `K9O_VALIDATION_ERROR`: the text names the field, for example `price_major_units must be a decimal string such as 29.99`. Fix that field.
- 412 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_REQUIRED_ATTRIBUTE_MISSING`: with channel `amazon` the product needs a brand and a feature; with `ebay` a brand and a category.
- 422 `..._FORBIDDEN_WORD_MAX_RETRIES`: the model used a forbidden word on every attempt (3 by default). Remove a word or send again.

**Next**: approve the proposal (task 2).

## 2. Approve the proposal and read the record

**Goal**: Turn the proposal into a stored record and read it back.

**Before you start**: a proposal from task 1, and an admin of the project to approve it in the platform approval queue.

**Steps**

1. An admin opens Approvals in the Console and approves the proposal for `product_descriptions`.
2. Read the record with [`GET /descriptions/:description_id/status`](api-reference.md#get-descriptionsdescription_idstatus), using your `<description-id>` (snippet: `snippets/illustrative/read-descriptions.sh`, curl twin: `snippets/illustrative/read-descriptions.sh`). Before approval it answers 404 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND`. After approval it answers 200 with the record and `"status": "ready"`.

   `snippets/illustrative/read-descriptions.sh`

   Illustrative: shows the shape of the call. Replace the placeholders for your project.

   ```sh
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
   ```

3. List one product's records with `GET /descriptions?product_id=sku-1001&channel=shopify&limit=10`. The answer has `items`, the records without `status`, and `next_cursor` when more exist. Send `next_cursor` back as `cursor` for the next page.

**Check**: the status route answers 200 and `status` is `ready`.

**When it goes wrong**

- 404 after approval: the id is not the one `generate` returned, or the proposal was rejected. A rejected proposal never becomes a record; generate again.
- 502 `..._READ_FAILED`: send the read again.

**Next**: fill a catalogue (task 3).

## 3. Generate for a batch of products

**Goal**: Queue descriptions for up to 25 products in one call.

**Before you start**: the products' attributes. The call takes each product whole; it does not look products up by id.

**Steps**

1. Send `snippets/illustrative/batch-generate.sh` (curl twin: `snippets/illustrative/batch-generate.sh`). It sends two products with channel `amazon` and tone `casual`. The second has no features, which `amazon` requires.

   `snippets/illustrative/batch-generate.sh`

   Illustrative: shows the shape of the call. Replace the placeholders for your project.

   ```sh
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
   ```

2. Read the answer (status 200): `batch_id`, `product_count`, `succeeded`, `failed`, `not_started` and one entry in `results` per product, with `ok`, `status` and, for a success, `description_id`, or for a failure, `code`. The fields are in the [reference](api-reference.md#post-descriptionsbatch-generate).
3. Fix each `failed` product using its `code`, and send the products that came back `not_started` again.

**Check**: `succeeded + failed + not_started` equals `product_count`, and each `queued` result has a proposal in Approvals.

**When it goes wrong**

- `not_started` is more than 0: the call ran out of its 25 s budget. Send those products again.
- 412 `..._CHANNEL_NOT_CONFIGURED` for the whole call: the channel is not `shopify`, `amazon`, `ebay` or `custom`.
- 503 `..._SETTINGS_UNAVAILABLE` for the whole call: the install settings could not be read or do not fit their limits; nothing was generated. Send again.
- 400 for the whole call: the text names `products[i]` and the field.

**Next**: approve the proposals (task 2), or change the instructions (task 4).

## 4. Change what the agent is told

**Goal**: Steer the copy with a tone, a length, words to avoid and words to include.

**Before you start**: nothing is stored for this. The agent has no stored brand-voice guide; send the constraints with each request (and with each batch).

**Steps**

1. Add any of these to the `generate` body or the top level of the `batch-generate` body:
   - `tone`: `premium`, `casual`, `technical` or `family`.
   - `max_length_chars`: 20 to 800, applied to the short and the long description each.
   - `forbidden_words`: whole words that must not appear in any text, including the SEO texts and the keywords.
   - `required_keywords`: each must appear in the short or the long description.
2. Send the request. When a constraint is broken the agent asks the model again, up to the install setting `max_retries_constraint` more times (2 unless changed, 0 to 3), and names the broken rule to it. A request that needed one more call answers `"retry_count": 1`.
3. When every attempt (3 by default) breaks a constraint the call answers 422 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_FORBIDDEN_WORD_MAX_RETRIES` or `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CONSTRAINT_VIOLATION_MAX_RETRIES`, and nothing is proposed.

**Check**: the answer is 200, `retry_count` is within the retry setting, and the texts respect the constraints.

**When it goes wrong**

- `..._CONSTRAINT_VIOLATION_MAX_RETRIES`: the length or a required keyword could not be met. Raise `max_length_chars` or drop a keyword.
- `tone` is refused with 400: use one of the four values. The returned `tone_classification` is the model's own label and can differ from the `tone` you asked for.

**Next**: apply an approved description to its product (task 5).

## 5. Apply a description to its product

**Goal**: Propose an approved description as the `description` of its product.

**Before you start**: an approved description (task 2) whose `product_id` is the id of a document in the project's `products` collection, and the `PROJECT_EDITOR` role.

**Steps**

1. Send `snippets/illustrative/apply-description.sh` (curl twin: `snippets/illustrative/apply-description.sh`) with your `<description-id>`. The body is empty.

   `snippets/illustrative/apply-description.sh`

   Illustrative: shows the shape of the call. Replace the placeholders for your project.

   ```sh
   #!/bin/sh
   # Propose an approved description as the `description` field of its product.
   # Fill in <gateway-url>, <project-slug> and <description-id>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_EDITOR role or higher.
   set -eu
   : "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"

   curl --fail-with-body -sS -X POST \
     "<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api/descriptions/<description-id>/apply" \
     -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}"
   ```

2. Read the answer (status 202): `description_id`, `product_id`, `field` (`description`), `proposal_id`, the id of the approval case, and `status` `queued`. The fields are in the [reference](api-reference.md#post-descriptionsdescription_idapply).
3. An admin approves the change in the platform approval queue. Approving it sets the product's `description` to the record's long description. The agent does not read or write `products` itself.

**Check**: the answer is 202 with `status` `queued`, and the change shows in Approvals.

**When it goes wrong**

- 404 `..._DESCRIPTION_NOT_FOUND`: the description is not approved yet, or was erased.
- 400 `K9O_VALIDATION_ERROR`: the body is not empty. The product, the field and the text come from the record.
- 409 `..._APPLY_REJECTED`: the record has no long description text.
- 502 `..._APPLY_FAILED`: send again.

**Next**: erase a product's descriptions (task 6).

## 6. Erase a product's descriptions

**Goal**: Remove every approved description of one product, for example to answer an erasure request.

**Before you start**: the `PROJECT_ADMIN` role. Know that proposals still waiting for approval are not reached: reject them in Approvals.

**Steps**

1. Send `snippets/illustrative/erase-product-descriptions.sh` (curl twin: `snippets/illustrative/erase-product-descriptions.sh`) for the product.

   `snippets/illustrative/erase-product-descriptions.sh`

   Illustrative: shows the shape of the call. Replace the placeholders for your project.

   ```sh
   #!/bin/sh
   # Erase every approved description of one product.
   # Fill in <gateway-url> and <project-slug>; set K9O_OPERATOR_TOKEN to an operator token with the PROJECT_ADMIN role.
   set -eu
   : "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN}"

   curl --fail-with-body -sS -X DELETE \
     "<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api/products/sku-1001/descriptions" \
     -H "Authorization: Bearer ${K9O_OPERATOR_TOKEN}"
   ```

2. Read the answer (status 200): `product_id` and `deleted`, the number of records removed. The fields are in the [reference](api-reference.md#delete-productsproduct_iddescriptions).
3. Read the status of one of its descriptions. It answers 404.

**Check**: `deleted` is the number of records removed, and `GET /descriptions?product_id=sku-1001` returns no items. A second erase answers `"deleted": 0`.

**When it goes wrong**

- 409 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_QUEUED`: a project approval policy queued the delete, so nothing was removed by it and the erasure is not complete. Approve the queued deletion or lift the policy, then call again; running it again is safe.
- 502 `..._ERASE_FAILED`: it failed part way. Call again; records already deleted stay deleted.
- The product's own `description` field, if you applied one, is not touched by the erase. Change it in `products`.
