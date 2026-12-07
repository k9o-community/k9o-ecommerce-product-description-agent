# API reference: E-commerce Product Description Agent

For operators and integrators. Every route, collection, setting and error the extension exposes. The extension has no schedules, no functions an operator calls directly and no events it writes that the platform stores today, so those headings are absent.

## Contents

1. [Routes](#1-routes)
2. [Tables](#2-tables)
3. [Settings](#3-settings)
4. [Errors](#4-errors)

All routes are served by one sandbox function, `bff`, under `<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api`. Every route takes an operator token as `Authorization: Bearer <token>`. The gateway checks the token and the role before the agent runs. A wrong token or role is answered by the gateway and is not listed in the error table.

An error body is always `{ "ok": false, "error": "<text>", "code": "<code>" }`. Branch on `code`. The `error` text is for people.

A failure also carries `message` (the same text as `error`) and `context` (the other fields of the failure).

## 1. Routes

### `POST /descriptions/generate`

Generates one description for one product and queues it as a proposal.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_EDITOR` or higher, in the project of the URL |
| Idempotent | no: each call creates a new `description_id` and a new proposal |
| Limits | one call, plus up to 3 retries, for each variant (the retries and the variants are install settings, section 3); field bounds below |

**Input** (one JSON object; the product and the options are at the top level)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `channel` | string | yes | | 1 to 64 characters. `shopify`, `amazon`, `ebay` or `custom`; any other value is 412. |
| `product_id` | string | yes | | 1 to 128 characters. |
| `source` | string | yes | | 1 to 64 characters. Where the product came from, such as `shopify`. |
| `title` | string | yes | | 1 to 300 characters. |
| `brand` | string | yes | | Up to 200 characters; may be empty except for `amazon` and `ebay`. |
| `category` | string | yes | | Up to 200 characters; may be empty except for `ebay`. |
| `price_major_units` | string | yes | | Decimal string, up to 12 digits and up to 4 decimals, such as `29.99`. |
| `currency` | string | yes | | Three uppercase letters, such as `USD`. |
| `features` | array of string | yes | | Up to 50 entries of up to 300 characters; at least one for `amazon`. |
| `materials` | array of string | no | `[]` | Up to 20 entries of up to 100 characters. |
| `raw_description` | string | no | `""` | Up to 10000 characters. The first 1000 are sent to the model to rewrite. |
| `tone` | string | no | none | `premium`, `casual`, `technical` or `family`. The voice to write in. |
| `max_length_chars` | integer | no | none | 20 to 800. Upper bound on `short_description` and `long_description`, each. |
| `forbidden_words` | array of string | no | none | Up to 50 entries of 1 to 100 characters. Matched as whole words, ignoring case, in every generated text. |
| `required_keywords` | array of string | no | none | Up to 50 entries of 1 to 100 characters. Each must appear, ignoring case, in the short or long description. |

**Output** (status 200)

| Field | Type | Notes |
|---|---|---|
| `description_id` | string | The id to read the record with once it is approved. |
| `product_id` | string | Echo of the input. |
| `channel` | string | Echo of the input. |
| `status` | string | `queued`. |
| `retry_count` | integer | Extra model calls made because a constraint was broken, at most the install setting `max_retries_constraint` (0 to 3; 2 by default). |
| `short_description` | string | Up to 280 characters. |
| `long_description` | string | Up to 800 characters. |
| `seo_title` | string | Up to 60 characters. |
| `seo_meta_description` | string | Up to 160 characters. |
| `target_keywords` | array of string | 3 to 8 lowercase keywords. |
| `tone_classification` | string | The model's own label: `luxury`, `casual`, `professional`, `playful` or `technical`. It is independent of the `tone` you asked for. |
| `variants_requested` | integer | The install setting `ab_variant_count`: 1 to 3, 1 by default. |
| `variants` | array | Every variant proposed, the first one included, each with its own `description_id`, `status`, `retry_count`, texts, `target_keywords` and `tone_classification`. Each is its own proposal. Fewer than `variants_requested` when a later variant failed; the fields above are the first variant's. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A field is missing or out of bounds. The text names the field, not the value. | Fix the field. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CHANNEL_NOT_CONFIGURED` | 412 | `channel` is not one of the four. | Use a listed channel. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_REQUIRED_ATTRIBUTE_MISSING` | 412 | The channel needs a brand, category or feature the product lacks. | Fill it in. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_MODEL_OUTPUT_INVALID` | 422 | The answer was not JSON, or a field was empty, too long, or `tone_classification` was outside the five labels. Not retried. | Send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_FORBIDDEN_WORD_MAX_RETRIES` | 422 | A forbidden word was in the text after the last attempt (1 plus `max_retries_constraint`). | Remove a word or send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CONSTRAINT_VIOLATION_MAX_RETRIES` | 422 | The text was too long or lacked a required keyword after the third attempt. | Loosen the constraint or send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_INFERENCE_FAILED` | 502 | The model call failed. | Send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_WRITE_FAILED` | 502 | The proposal could not be made. | Send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` | 503 | The install settings could not be read, or a value does not fit its limits, or the default model is not in the allowed models. Nothing was generated. | Send again; if it stays, a project admin checks the settings. |

**Example**: `snippets/illustrative/generate-description.sh`, `snippets/illustrative/generate-description.sh`

### `GET /descriptions/:description_id/status`

Reads one approved description.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_VIEWER` or higher |
| Idempotent | yes (a read) |
| Limits | `description_id` is 1 to 128 characters |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `description_id` | string (path) | yes | | The id from `generate`. |

**Output** (status 200)

| Field | Type | Notes |
|---|---|---|
| `description_id` | string | |
| `product_id` | string | |
| `channel` | string | Absent on a record that was stored without one. |
| `short_description`, `long_description`, `seo_title`, `seo_meta_description` | string | The approved texts. |
| `target_keywords` | array of string | |
| `tone_classification` | string | |
| `model` | string | `phi-3-mini` or `mistral-7b`. |
| `generated_at` | ISO 8601 timestamp | When the description was generated, not when it was approved. |
| `status` | string | `ready`. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `description_id` is empty or longer than 128 characters. | Fix the id. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND` | 404 | No approved record has this id: it waits for approval, was rejected, or was erased. | Approve the proposal, then read again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_READ_FAILED` | 502 | The read failed. | Send again. |

**Example**: `snippets/illustrative/read-descriptions.sh`, `snippets/illustrative/read-descriptions.sh`

### `GET /descriptions`

Lists approved descriptions, optionally for one product or channel.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_VIEWER` or higher |
| Idempotent | yes (a read) |
| Limits | 50 records a page by default, 500 at most |

**Input** (query string)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `product_id` | string | no | all products | 1 to 128 characters. |
| `channel` | string | no | all channels | `shopify`, `amazon`, `ebay` or `custom`. |
| `status` | string | no | | Only `ready` is accepted; it is the only state a record has. |
| `limit` | integer | no | 50 | 1 to 500. |
| `cursor` | string | no | first page | 1 to 2048 characters. Pass the `next_cursor` of the previous page. |

**Output** (status 200)

| Field | Type | Notes |
|---|---|---|
| `items` | array of object | Each item has the fields of the status route's output except `status`. |
| `next_cursor` | string | Present when another page exists. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `limit` is not an integer from 1 to 500; `channel` is not one of the four; `status` is not `ready`; `product_id` or `cursor` is out of bounds. | Fix the parameter. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_READ_FAILED` | 502 | The read failed. | Send again. |

**Example**: `snippets/illustrative/read-descriptions.sh`, `snippets/illustrative/read-descriptions.sh`

### `POST /descriptions/batch-generate`

Generates descriptions for 1 to 25 products with one channel and one set of constraints, at most 5 at a time.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_EDITOR` or higher |
| Idempotent | no |
| Limits | 25 products; 5 model calls at once; 25 s budget for the call; with `ab_variant_count` 2 or more, a further variant starts only while time is left in the budget |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `channel` | string | yes | | As in `generate`. An unknown channel is 412 for the whole call. |
| `products` | array of object | yes | | 1 to 25 products, each with the product fields of `generate` (`product_id` to `raw_description`). The products are sent whole; the agent has no catalogue to look an id up in. |
| `tone`, `max_length_chars`, `forbidden_words`, `required_keywords` | | no | none | As in `generate`; they apply to every product. |

**Output** (status 200)

| Field | Type | Notes |
|---|---|---|
| `batch_id` | string | Identifies this call. Nothing is stored under it. |
| `product_count` | integer | Products received. |
| `succeeded`, `failed`, `not_started` | integer | The three add up to `product_count`. |
| `results` | array of object | One per product, in request order. |
| `results[].product_id` | string | |
| `results[].ok` | boolean | |
| `results[].status` | string | `queued` on success; `failed` or `not_started` otherwise. |
| `results[].description_id` | string | Present on success. |
| `results[].variants_requested`, `results[].variant_description_ids` | integer, array of string | Present on success when `ab_variant_count` is 2 or more: the ids of every variant proposed. |
| `results[].code` | string | Present when `status` is `failed`: the code `generate` would have returned. |

A failed product does not stop the others. A product the budget did not reach comes back as `not_started`; send it again.

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `products` is not an array of 1 to 25, an option is out of bounds, or a product is invalid (the text names `products[i]`). | Fix the request. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CHANNEL_NOT_CONFIGURED` | 412 | `channel` is not one of the four. | Use a listed channel. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` | 503 | The install settings could not be read or do not fit their limits. Nothing was generated. | Send again; if it stays, a project admin checks the settings. |

**Example**: `snippets/illustrative/batch-generate.sh`, `snippets/illustrative/batch-generate.sh`

### `POST /descriptions/:description_id/apply`

Proposes an approved description as the `description` field of its product, through approval.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_EDITOR` or higher |
| Idempotent | no: each call queues another proposal |
| Limits | the body must be empty |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `description_id` | string (path) | yes | | An approved description. |

The product (`product_id` of the record), the field (`description`) and the text (the record's `long_description`) come from the record. A body that names any of them is refused.

**Output** (status 202)

| Field | Type | Notes |
|---|---|---|
| `description_id` | string | |
| `product_id` | string | The product the change is proposed for. |
| `field` | string | `description`. |
| `proposal_id` | string | The approval case's id. |
| `status` | string | `queued`. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | The id is out of bounds, or the body is not empty. | Send no body. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND` | 404 | No approved record has this id. | Approve the proposal first. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_APPLY_REJECTED` | 409 | The record has no long description text or no product id. | Generate again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_READ_FAILED` | 502 | The record could not be read. | Send again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_APPLY_FAILED` | 502 | The change could not be proposed. | Send again. |

**Example**: `snippets/illustrative/apply-description.sh`, `snippets/illustrative/apply-description.sh`

### `DELETE /products/:product_id/descriptions`

Removes every approved description of one product. It is for answering an erasure request.

| | |
|---|---|
| Called by | operator |
| Needs | role `PROJECT_ADMIN` |
| Idempotent | yes: a repeat deletes what remains and answers `deleted: 0` when nothing does |
| Limits | 100 records read and deleted per round, up to 50 rounds (5000 records) per call |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `product_id` | string (path) | yes | | 1 to 128 characters. |

**Output** (status 200)

| Field | Type | Notes |
|---|---|---|
| `product_id` | string | |
| `deleted` | integer | Records removed by this call. |

It deletes directly. Proposals that wait for approval are not records and are not reached. It never touches the `products` collection.

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `product_id` is empty or longer than 128 characters. | Fix the id. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_QUEUED` | 409 | A project approval policy queued a delete instead of applying it. The erasure is not complete; records deleted before it stay deleted. | Approve the queued deletion or lift the policy, then call again. |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_FAILED` | 502 | A read or a delete failed part way, or more than 5000 records exist. | Call again to continue. |

**Example**: `snippets/illustrative/erase-product-descriptions.sh`, `snippets/illustrative/erase-product-descriptions.sh`

## 2. Tables

### `product_descriptions`

The agent's own collection. One document per approved description. The agent writes it only by proposal, reads it, and deletes from it on the erase route.

| Column | Type | Nullable | Notes |
|---|---|---|---|
| `description_id` | string | no | Returned as `description_id`. |
| `product_id` | string | no | The caller's `product_id`. The erase route and the product filter match on it. |
| `channel` | string | yes | Absent on a record stored without one. |
| `description_short` | string | no | Up to 280 characters. |
| `description_long` | string | no | Up to 800 characters. |
| `seo_title` | string | no | Up to 60 characters. |
| `seo_meta_description` | string | no | Up to 160 characters. |
| `seo_keywords` | array of string | no | 3 to 8 entries. |
| `tone_class` | string | no | `luxury`, `casual`, `professional`, `playful` or `technical`. |
| `description_model` | string | no | `phi-3-mini` or `mistral-7b`. |
| `description_at` | ISO 8601 timestamp | no | Time of generation. |

Reads filter on `description_id`, `product_id` and `channel`. A read returns at most 500 records; the erase route reads 100 at a time. Records stay until the erase route removes them. The extension grants `propose`, `read` and `delete` on this collection to itself and nothing else.

The agent also proposes one-field updates to the project's `products` collection (`description`, by `apply`). It holds no read, write or delete on `products` and does not own it.

## 3. Settings

| Name | Type | Default | Range | Takes effect | Who changes it |
|---|---|---|---|---|---|
| `ab_variant_count` | integer | 1 | 1 to 3 | next request | project admin, fresh step-up |
| `bulk_publish_mc_threshold` | integer | 10 | 1 to 25 | next request | project admin, fresh step-up |
| `inference_models_allowlist` | list | `["phi-3-mini"]` | up to 2 of `phi-3-mini`, `mistral-7b` | next request | project admin, fresh step-up |
| `default_inference_model` | enum | `phi-3-mini` | `phi-3-mini` or `mistral-7b`; must be in `inference_models_allowlist` | next request | project admin, fresh step-up |
| `max_retries_constraint` | integer | 2 | 0 to 3 | next request | project admin, fresh step-up |
| `audit_inference_execution_enabled` | boolean | false | on or off | next request | project admin, fresh step-up |

Scope: `project`. The agent reads the settings from the install on every request; a request body never carries one. When the settings cannot be read, or a value is outside its range or its list, the request is refused with 503 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` and nothing is generated.

- `ab_variant_count`: each variant is its own model call and its own proposal.
- `bulk_publish_mc_threshold`: a batch of more items than this marks each of its proposals as part of a bulk batch, in the rationale the approver reads. Every proposal is approved by a person either way.
- `default_inference_model`: the model every generation calls. A request cannot choose a model.
- `audit_inference_execution_enabled`: the agent tries to emit one audit event per model call, with ids and counts only. The platform does not store the extension's own events yet, so none is written today.

The channel, the tone and every constraint are request fields.

## 4. Errors

The envelope carries no `reason` field: one code means one condition.

| Code | Status | Condition | A retry can succeed |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A field, a query parameter or a path id is missing or out of bounds, or `apply` got a body. | No, until the input changes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND` | 404 | No approved record has the id. | Yes, once the proposal is approved |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CHANNEL_NOT_CONFIGURED` | 412 | `channel` is not `shopify`, `amazon`, `ebay` or `custom`. | No, until the channel changes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_MODEL_NOT_ALLOWED` | 412 | The model is not in `inference_models_allowlist`. | No, until the setting changes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` | 503 | The install settings could not be read or do not fit their limits. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_REQUIRED_ATTRIBUTE_MISSING` | 412 | `amazon` lacks a brand or a feature; `ebay` lacks a brand or a category. | No, until the product is completed |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_MODEL_OUTPUT_INVALID` | 422 | The model's answer did not pass validation. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_FORBIDDEN_WORD_MAX_RETRIES` | 422 | A forbidden word was present after the last attempt (1 plus `max_retries_constraint`). | Yes, or loosen the words |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CONSTRAINT_VIOLATION_MAX_RETRIES` | 422 | A length or required-keyword constraint was broken after the last attempt (1 plus `max_retries_constraint`). | Yes, or loosen the constraint |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_APPLY_REJECTED` | 409 | The record has no long description text or no product id. | No |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_QUEUED` | 409 | A queued delete was not applied; the erasure is not complete. | Yes, after approval |
| `COLLECTION_MISSING` | 409 | A documents collection the route needs (`product_descriptions`, or `products` for apply) does not exist in the project. The body names it in `collection`. | Yes, after an operator creates it |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_INFERENCE_FAILED` | 502 | The model call failed. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_WRITE_FAILED` | 502 | The proposal could not be made. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_READ_FAILED` | 502 | A read failed. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_APPLY_FAILED` | 502 | The change to the product could not be proposed. | Yes |
| `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_FAILED` | 502 | An erase read or delete failed, or more than 5000 records exist. | Yes: call again |
