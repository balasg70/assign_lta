# AWS Cloud Architect — Technical Design Document

## 1. Scenario Overview

The existing production application consists of a web-based frontend, multiple backend services, and a relational database supporting core transactional workflows. It must be extended to integrate with three independent enterprise systems and an AI chatbot.

### Systems to Integrate
1. **Enterprise Reference Data Platform** — Centralized reference/lifecycle data. Low-medium update frequency.
2. **Operational Events & Reporting System** — Time-based operational events. High-frequency, bursty.
3. **Transactional Ledger & Forecasting System** — Financial/transactional records. Medium frequency, strong consistency.

---

## 2. Infrastructure & Network Design

### VPC Configuration
- **CIDR:** 10.0.0.0/16 (65,536 IPs)
- **Region:** us-east-1
- **AZs:** us-east-1a, us-east-1b

### Subnet Strategy
| Subnet | CIDR | AZ | Type | Purpose |
|--------|------|-----|------|---------|
| Public A | 10.0.1.0/24 | us-east-1a | Public | ALB, NAT Gateway |
| Public B | 10.0.2.0/24 | us-east-1b | Public | ALB, NAT Gateway |
| Private App A | 10.0.3.0/24 | us-east-1a | Private | ECS Fargate, Lambda |
| Private App B | 10.0.4.0/24 | us-east-1b | Private | ECS Fargate, Lambda |
| Private DB A | 10.0.5.0/24 | us-east-1a | Isolated | Aurora, ElastiCache |
| Private DB B | 10.0.6.0/24 | us-east-1b | Isolated | Aurora, ElastiCache |

### Networking Components
- **Internet Gateway:** Public subnet internet access
- **NAT Gateways (x2):** One per AZ for HA outbound from private subnets
- **VPC Endpoints:** S3 (Gateway, free), SQS, ECR, CloudWatch Logs, Bedrock (Interface)

### Compute Strategy
- **ECS Fargate:** Backend API (0.5 vCPU/1GB, 2-20 tasks), Integration Module (0.25 vCPU/0.5GB, 2-10 tasks)
- **Lambda:** Data sync workers (SQS-triggered), AI chatbot handler (API Gateway-triggered)
- **Auto Scaling:** Target tracking on ALB RequestCount (1000/target)

### Storage Strategy
- **S3:** Data lake (Standard + IA lifecycle), CloudFront origin for SPA
- **No EBS:** Fargate uses ephemeral storage

### Database Strategy
- **Aurora PostgreSQL Serverless v2:** Min 0.5 ACU, Max 32 ACU. Writer (AZ-a) + Reader (AZ-b). 35-day backup retention.
- **ElastiCache Redis:** cache.r7g.medium, 1 primary + 1 replica. Hot data caching.
- **OpenSearch Serverless:** Vector store for AI chatbot knowledge base (RAG).

---

## 3. Security Implementation

### IAM Strategy
- ECS Task Execution Role: ECR pull, CloudWatch Logs, Secrets Manager
- ECS Task Role (per service): Aurora IAM auth, S3 data access, SQS (integration only)
- Lambda Execution Role (per function): Scoped to specific resources
- Aurora IAM Database Authentication: No static passwords
- SCPs: Region restriction, resource type guardrails

### Security Groups
| SG | Inbound | Outbound |
|----|---------|----------|
| ALB | 443 from CloudFront prefix list | 8080 to ECS App SG |
| ECS App | 8080 from ALB SG | 5432 to Aurora SG, 6379 to Redis SG, 443 to 0.0.0.0/0 |
| Lambda | — | 5432 to Aurora SG, 6379 to Redis SG, 443 to 0.0.0.0/0 |
| Aurora | 5432 from ECS App SG + Lambda SG | None |
| Redis | 6379 from ECS App SG + Lambda SG | None |

### NACLs
- Public: Allow 443 inbound, ephemeral outbound
- Private App: Allow from public subnets on 8080, outbound to DB + 443
- Private DB: Allow from private app subnets on 5432/6379 only. No internet route.

### Data Protection
- **At rest:** KMS CMK for Aurora, S3 (SSE-KMS), ElastiCache, CloudWatch Logs
- **In transit:** TLS 1.2+ everywhere. rds.force_ssl=1. ElastiCache TLS enabled.
- **Backup:** Aurora PITR (35d), weekly manual snapshots, S3 versioning + Object Lock, ElastiCache daily snapshots (7d)
- **RPO:** <5 min | **RTO:** <30 min

---

## 4. Operational Excellence

### IaC — Terraform
- Remote state in S3 with DynamoDB locking
- Modular structure: vpc, ecs, aurora, redis, lambda, security, monitoring, cdn, integration
- Environment-specific tfvars (dev, staging, prod)
- Plan/Apply workflow with drift detection

### Monitoring
- CloudWatch dashboards per tier
- Alarms: ALB P99 >2s, ECS CPU >75%, Aurora CPU >80%, Lambda errors >5%, SQS oldest msg >300s
- Actions: SNS → PagerDuty, Auto Scaling triggers

### Logging
- ECS/Lambda → CloudWatch Logs (JSON, correlation IDs)
- ALB access logs → S3
- VPC Flow Logs → CloudWatch Logs
- CloudTrail → S3 + CloudWatch (multi-region)
- Retention: 30d operational, 90d security, S3 archival with lifecycle to Glacier

### Cost Optimization
1. Fargate Spot for non-critical workloads (up to 70% savings)
2. Aurora Serverless v2 auto-scaling (40-60% vs provisioned)
3. S3 Intelligent-Tiering + lifecycle rules (30-50% storage savings)
4. VPC Gateway Endpoints (free S3/DynamoDB access)
5. Compute Savings Plans (up to 66% on Fargate)
6. Right-sizing reviews via Cost Explorer
7. CloudWatch Logs Infrequent Access class (50% savings)
8. ElastiCache Reserved Nodes (up to 55% discount)
