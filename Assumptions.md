# Assumptions Document

## Enterprise Reference Data Platform
1. Exposes a REST or GraphQL API for data retrieval, with pagination support.
2. Supports webhook notifications for entity lifecycle changes. Polling at 5-min intervals as fallback.
3. Data freshness requirement: within 5 minutes (near-real-time).
4. Data volume: ~100K entity records, ~500 updates/day peak.
5. API rate limits: ≥100 req/min.
6. Auth: OAuth 2.0 client credentials or API key.

## Operational Events & Reporting System
1. Generates 10K–50K events/day with peaks during business hours.
2. Can push events to SQS/HTTPS endpoint, or exposes polling API with cursor-based pagination.
3. Event payloads: JSON, 2–5 KB average.
4. Events are immutable once generated.
5. Built-in replay mechanism for missed events (at-least-once delivery).
6. Categorization follows internally published taxonomy.

## Transactional Ledger & Forecasting System
1. Provides batch exports (daily CSV/Parquet to S3) and/or real-time API.
2. Strong consistency required for completed transactions.
3. Scheduled future transactions have deterministic identifiers.
4. Aggregate summaries pre-computed, refreshed hourly.
5. Data classification: Confidential — encryption + audit logging required.
6. Currency and timezone included in all records.

## General Integration
1. Systems are on-premises or different AWS account — PrivateLink/VPN/public TLS APIs.
2. Each system may be unavailable up to 4 hours/month.
3. Partial failures handled gracefully — available data remains queryable.
4. Deduplication via source-system unique identifiers.
5. Schema versioning with versioned adapters.
6. SLA: ≤15 min data propagation under normal conditions.

## AI Chatbot
1. Natural English language queries about contracts, assets, safety incidents.
2. Volume: 50–200 queries/day initially, scaling to 1000+/day.
3. Latency: ≤5s simple, ≤15s complex.
4. Amazon Bedrock (Claude/Titan) approved. No custom training.
5. Knowledge base refreshed nightly from Aurora + S3 into OpenSearch Serverless.
6. Read-only — no write operations.
7. Bedrock Guardrails for PII prevention and topic filtering.

## Infrastructure
1. Single region (us-east-1) sufficient.
2. Application is containerizable for ECS Fargate.
3. CI/CD pipeline exists and will be extended.
4. AWS Organization with SCPs in place.
5. Tagging enforced: Environment, Project, ManagedBy, CostCenter.
6. Compliance: SOC 2 / ISO 27001.
7. Peak: 8 AM – 6 PM. Off-peak scale-down acceptable.
