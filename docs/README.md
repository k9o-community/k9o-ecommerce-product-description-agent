# E-commerce Product Description Agent

Generates the copy for one merchant product from its attributes: a short description, a long description, an SEO title, an SEO meta description, 3 to 8 target keywords and a tone label. It runs inside your project, calls the project's model service with the project's default model (`phi-3-mini` unless an admin changes it), and queues every result as a proposal that an admin approves in the platform approval queue before it is stored. It connects to no external system.

For evaluators (sections 2 to 4 and 7), integrators (sections 1 and 6 and the usage guide) and operators (sections 5, 8 and 9 and the API reference).

## Contents

1. [Quick start](#1-quick-start)
2. [What it does and does not do](#2-what-it-does-and-does-not-do)
3. [Requirements](#3-requirements)
4. [Install and configure](#4-install-and-configure)
5. [Troubleshooting](#5-troubleshooting)
6. [What it stores and where it sends data](#6-what-it-stores-and-where-it-sends-data)
7. [Limits](#7-limits)
8. [Placeholders](#8-placeholders)
9. [Where to go next](#9-where-to-go-next)

## 1. Quick start

The first call is [`POST /descriptions/generate`](api-reference.md#post-descriptionsgenerate). Have these ready:

- The extension is installed and enabled in the project, and its grants (section 3) are approved.
- You hold an operator token with the `PROJECT_EDITOR` role or higher.
- An admin of the project is available. The proposal that `generate` queues is stored only after an admin approves it in the platform approval queue.
- The `product_descriptions` collection exists in the project: the extension owns it, and it holds the approved records. To use `apply` later, the project also needs a `products` collection with a document whose id is your `product_id`.
- You have set `K9O_GATEWAY_URL`, `K9O_PROJECT_SLUG` and `K9O_OPERATOR_TOKEN` ([section 8](#8-placeholders)).

`generate` requires `channel`, `product_id`, `source`, `title`, `brand`, `category`, `price_major_units`, `currency` and `features`. The `amazon` channel also needs a brand and at least one feature, and `ebay` needs a brand and a category. The answer has status `queued`. After approval, `GET /descriptions/<description-id>/status` returns the record with `"status": "ready"`; before approval it answers 404 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND`. The full path is in the [usage guide](usage-guide.md).

Make the first call:

Illustrative: shows the shape of the call. Replace the placeholders for your project.

```sh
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
```

The [usage guide](usage-guide.md) walks through each task, and [snippets/illustrative/generate-description.sh](snippets/illustrative/generate-description.sh) is the complete script for this call.

## 2. What it does and does not do

It does:

- Generate a copy package for one product (`POST /descriptions/generate`) or for 1 to 25 products in one call (`POST /descriptions/batch-generate`).
- Write for one of four channels: `shopify`, `amazon`, `ebay` or `custom`. `amazon` needs a brand and at least one feature. `ebay` needs a brand and a category. A product without them is refused before any model call.
- Apply the constraints you send: a requested tone (`premium`, `casual`, `technical`, `family`), a maximum length for the short and long descriptions, words that must not appear and keywords that must appear. It asks the model again when a constraint is broken, 2 more times unless an admin sets 0 to 3.
- Queue each result as a proposal. A description exists as a stored record only after an admin approves it in the platform approval queue.
- Read approved descriptions back, one by id or as a filtered list.
- Propose an approved description as the `description` field of the matching product in the project's `products` collection. An admin approves that change too.
- Erase every approved description of one product (`PROJECT_ADMIN`).

It does not:

- Receive webhooks. It takes the product in the request body. It does not listen to Shopify, WooCommerce or Medusa events and does not pull products from a source.
- Run on a schedule. To fill a catalogue, send batches of up to 25 products.
- Approve anything by itself. Every generate and every apply answers `queued` and waits for an admin to approve it in the platform approval queue.
- Publish to a storefront. A description is either `queued` (a proposal) or `ready` (an approved record). The only step after `ready` is `apply`, which proposes one field of one product.
- Support `google-shopping` or `etsy`, per-channel length rules, bullet points or a stored brand-voice guide. The constraints are sent with each request.
- Read the `products` collection. It never changes a product directly: it proposes one field and a person decides.
- Let a request choose the model. A request body cannot select one; only the install settings do, and only between `phi-3-mini` and `mistral-7b`.
- Provide a Console page. Its only surface is the 6 routes in the API reference. It tries to emit an audit event per model call only when an admin turns that setting on, and the platform stores none of the extension's own events yet.
- Detect duplicates. Generating twice for one product creates two proposals and, once approved, two records.
- Remove proposals that wait for approval. Erasure reaches approved records only. A pending proposal is removed when a checker rejects it.

### How a description moves

1. `generate` builds a prompt from the product, calls the project's default model, checks the answer, and sends one proposal to the `product_descriptions` collection. It answers `queued`.
2. An admin approves or rejects the proposal in the platform approval queue. A rejected proposal never becomes a record.
3. Once approved, the record is returned by `status` and `list` as `ready`.
4. `apply` proposes the record's long description as the `description` field of the product with the same `product_id` in `products`. It answers 202 `queued`. An admin approves that change separately.

Two states exist: `queued` and `ready`. There is no step after `ready`.

## 3. Requirements

| Need | Detail |
|---|---|
| Project | A project with the extension installed. |
| Caller | An operator token: the access token from a Console sign-in or from CLI device login. A personal access token is refused. Generate, batch generate and apply need the `PROJECT_EDITOR` role or higher. Reads need `PROJECT_VIEWER`. Erase needs `PROJECT_ADMIN`. |
| Approver | An admin of the project to approve each proposal in the platform approval queue. |
| Model | The default model (`phi-3-mini` unless changed) available to the project's model service. |
| Grants | `documents propose` on `product_descriptions` and on `products`; `documents read` and `documents delete` on `product_descriptions`; `ai generate`. The agent holds no grant to write, read or delete on `products`. |
| To run the snippets | `curl`. |

## 4. Install and configure

Install the extension in the project from the catalogue. The channel, the tone, the length and the words are chosen per request. Six install settings, changed by a project admin in the Console after a fresh step-up, set the limits of every request:

| Setting | Default | Range |
|---|---|---|
| `ab_variant_count` | 1 | 1 to 3 |
| `bulk_publish_mc_threshold` | 10 | 1 to 25 |
| `inference_models_allowlist` | `phi-3-mini` | up to 2 of `phi-3-mini`, `mistral-7b` |
| `default_inference_model` | `phi-3-mini` | one of the two; must be in the allowed models |
| `max_retries_constraint` | 2 | 0 to 3 |
| `audit_inference_execution_enabled` | off | on or off |

The agent reads them on every request. When they cannot be read, or a value is outside its range or list, a request is refused with 503 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` and nothing is generated. What each one does is in the [API reference](api-reference.md#3-settings).

## 5. Troubleshooting

| You see | Cause | Fix |
|---|---|---|
| 404 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_DESCRIPTION_NOT_FOUND` right after generate | The proposal has not been approved, so there is no record yet. | Approve it in Approvals, then read again. |
| 412 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_CHANNEL_NOT_CONFIGURED` | `channel` is not `shopify`, `amazon`, `ebay` or `custom`. | Use one of the four. |
| 503 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_SETTINGS_UNAVAILABLE` | The install settings could not be read, or a value does not fit its range or list. | Send again; if it stays, a project admin checks the settings. |
| 412 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_REQUIRED_ATTRIBUTE_MISSING` | `amazon` without a brand or features, or `ebay` without a brand or category. | Fill the attribute and send again. |
| 422 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_FORBIDDEN_WORD_MAX_RETRIES` or `..._CONSTRAINT_VIOLATION_MAX_RETRIES` | The model broke a constraint on every attempt (3 by default). | Loosen the constraint (a longer `max_length_chars`, fewer words) or send again. |
| 422 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_MODEL_OUTPUT_INVALID` | The model's answer was not the expected JSON or broke a field limit. It is not retried. | Send again. |
| 502 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_INFERENCE_FAILED` | The model call failed. | Send again. |
| 502 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_WRITE_FAILED` | The proposal could not be made. | Send again; check that the grants in section 3 are approved. |
| 409 `ECOMMERCE_PRODUCT_DESCRIPTION_AGENT_ERASE_QUEUED` | A project approval policy queued the delete. The erasure is not complete. | Approve the queued deletion, then call again. |
| A batch answers `not_started` greater than 0 | The 25 s budget ran out. | Send those products again. |

Every code, with its status and reasons, is in the [API reference](api-reference.md#4-errors).

## 6. What it stores and where it sends data

Stored, in the agent's own collection `product_descriptions`, one document per approved description:

| Field | Holds |
|---|---|
| `description_id` | The id returned as `description_id`. |
| `product_id` | Your `product_id`. |
| `channel` | The channel of the request. |
| `description_short`, `description_long` | The two descriptions. |
| `seo_title`, `seo_meta_description` | The SEO texts. |
| `seo_keywords` | 3 to 8 lowercase keywords. |
| `tone_class` | `luxury`, `casual`, `professional`, `playful` or `technical`. |
| `description_model` | The model name, `phi-3-mini` or `mistral-7b`. |
| `description_at` | When the description was generated (ISO 8601 timestamp). |

Records stay until you erase them. No schedule removes them. The agent keeps no other state: the request's product attributes are not stored.

Sent out: one call per attempt to the project's model service with the product's title, brand, category, price, currency, features, materials, source and the first 1000 characters of `raw_description`, plus the channel and constraints you set. The agent calls no host of its own and needs no outbound allow-list entry. The proposal sent to the gateway carries the stored fields above and a one-line rationale that holds the tone, the keyword count, the lengths and the channel.

## 7. Limits

| Limit | Value |
|---|---|
| Products per batch | 1 to 25 |
| Model calls running at once in a batch | 5 |
| Time budget of one batch | 25 s. No new product starts when less than 8 s of the budget is left; those products return `not_started`. |
| Attempts per description | 3 by default: the first call and 2 more when a constraint is broken (`max_retries_constraint`, 0 to 3 more) |
| Variants per generation | 1 by default, up to 3 (`ab_variant_count`); each is its own proposal |
| `title` | 1 to 300 characters |
| `product_id` | 1 to 128 characters |
| `source` | 1 to 64 characters |
| `brand`, `category` | up to 200 characters |
| `features` | up to 50 entries of up to 300 characters |
| `materials` | up to 20 entries of up to 100 characters |
| `raw_description` | up to 10000 characters; the first 1000 go to the model |
| `forbidden_words`, `required_keywords` | up to 50 entries of 1 to 100 characters each |
| `max_length_chars` | 20 to 800 |
| Generated text | short description up to 280, long up to 800, SEO title up to 60, SEO meta description up to 160 characters |
| List page | 50 by default, 500 at most |
| Erase | removes up to 5000 records per call; call again for more |

The agent sets no rate limit of its own and does not deduplicate calls.

## 8. Placeholders

| Placeholder | Meaning |
|---|---|
| `<gateway-url>` | The base address of your gateway. |
| `<project-slug>` | The slug of the project the extension is installed in. |
| `K9O_OPERATOR_TOKEN` | Environment variable that holds an operator token. The snippets send it as a bearer token. |
| `<description-id>` | A `description_id` returned by `generate`. |

The snippets read these environment variables:

| Variable | Value |
|---|---|
| `K9O_GATEWAY_URL` | `<gateway-url>` |
| `K9O_PROJECT_SLUG` | `<project-slug>` |
| `K9O_OPERATOR_TOKEN` | The operator token. |

Every route is at `<gateway-url>/@<project-slug>/extensions/ecommerce-product-description-agent/api`.

## 9. Where to go next

- [Usage guide](usage-guide.md): send the first record, approve it, read it back, apply it, erase it, change what the agent is told.
- [API reference](api-reference.md): every route, collection, setting and error.
