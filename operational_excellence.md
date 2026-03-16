Infrastructure as Code, monitoring, logging, and cost optimization strategies.

Infrastructure as Code — Terraform
Chosen Tool: HashiCorp Terraform with AWS Provider.

Justification:
Multi-provider support: If future requirements include multi-cloud or third-party providers (e.g., Datadog, PagerDuty), Terraform handles it natively.
State management: Remote state in S3 with DynamoDB locking prevents concurrent modification issues in team environments.
Module ecosystem: AWS community modules for VPC, ECS, Aurora, etc. reduce boilerplate.
Plan/Apply workflow: terraform plan shows exact changes before applying — critical for production environments.
Drift detection: State file tracks real infrastructure — detects manual changes (configuration drift).

Module Structure:

infrastructure/
├── modules/
│   ├── vpc/          # VPC, subnets, route tables, NAT GW, IGW, endpoints
│   ├── ecs/          # ECS cluster, services, task definitions, auto-scaling
│   ├── aurora/       # Aurora cluster, instances, parameter groups, subnet groups
│   ├── redis/        # ElastiCache cluster, replication groups
│   ├── lambda/       # Lambda functions, layers, event source mappings
│   ├── security/     # Security groups, NACLs, KMS keys, IAM roles
│   ├── monitoring/   # CloudWatch dashboards, alarms, log groups
│   ├── cdn/          # CloudFront distribution, WAF, S3 origin
│   └── integration/  # SQS queues, EventBridge rules, S3 data lake
├── environments/
│   ├── dev/          # Dev-specific tfvars
│   ├── staging/      # Staging-specific tfvars
│   └── prod/         # Production tfvars
├── backend.tf        # S3 remote state config
├── main.tf           # Root module composition
├── variables.tf      # Input variables
└── outputs.tf        # Output values

Monitoring & Logging
Amazon CloudWatch — Metrics & Alarms
Centralized monitoring dashboard with real-time metrics across all tiers:

Component	Key Metrics	Alarm Threshold	Action
ALB	RequestCount, TargetResponseTime, 5XXCount	P99 latency > 2s, 5XX > 1% for 5min	SNS → PagerDuty + Auto Scaling trigger
ECS Fargate	CPUUtilization, MemoryUtilization, RunningTaskCount	CPU > 75% avg for 3min	Auto Scale out (+2 tasks). CPU < 25% → scale in.
Aurora	CPUUtilization, FreeableMemory, DatabaseConnections, AuroraReplicaLag	CPU > 80%, Connections > 80% max, Replica lag > 100ms	SNS alert. Consider ACU max increase.
Lambda	Invocations, Errors, Duration, Throttles, ConcurrentExecutions	Error rate > 5%, Throttles > 0 for 5min	SNS alert. Review reserved concurrency.
ElastiCache	CacheHitRate, CPUUtilization, Evictions, CurrConnections	Hit rate < 80%, Evictions > 100/min	Review TTLs, consider scaling up.
SQS	NumberOfMessagesSent, ApproximateAgeOfOldestMessage, NumberOfMessagesDeleted	OldestMessage > 300s (5 min queue delay)	Scale Lambda concurrency, investigate backpressure.
CloudFront	Requests, BytesDownloaded, 4xxErrorRate, 5xxErrorRate	5XX > 0.5% for 10min	Check origin health, WAF rules.

Logging Architecture

Log Pipeline:
ECS Fargate logs → CloudWatch Logs (awslogs driver) → structured JSON format.
Lambda logs → CloudWatch Logs (automatic) → structured JSON with correlation IDs.
ALB access logs → S3 bucket (dedicated logging bucket, SSE-S3 encrypted).
VPC Flow Logs → CloudWatch Logs → for security analysis and network troubleshooting.
CloudTrail → S3 + CloudWatch Logs → all API calls audited. Multi-region trail.

Log Retention & Archival:
CloudWatch Logs: 30-day retention for operational logs, 90 days for security logs.

S3 archival: Logs exported to S3 via subscription filter → S3 Standard (30d) → S3-IA (90d) → Glacier Flexible (1yr+).
Centralized log analysis: CloudWatch Logs Insights for ad-hoc queries. Consider OpenSearch for advanced log analytics if volume exceeds CW Insights cost threshold.

Cost Optimization Recommendations

Fargate Spot for Non-Critical Workloads
Up to 70% compute savings
Data sync workers and batch processing tasks can tolerate interruptions. Use Fargate Spot capacity provider with on-demand base (2 tasks) + Spot overflow.

Aurora Serverless v2 Auto-Scaling
40-60% vs provisioned instances
Scales down to 0.5 ACU during off-peak hours (nights/weekends). No manual scaling required. Pay only for actual usage.

S3 Intelligent-Tiering & Lifecycle
30-50% storage savings
Integration data in S3 uses lifecycle rules: Standard (30d) → IA (90d) → Glacier Flexible Retrieval (1yr+). No retrieval fee for Intelligent-Tiering.

VPC Gateway Endpoints (Free)
Eliminates NAT data processing costs
S3 and DynamoDB Gateway Endpoints are free. Avoids $0.045/GB NAT Gateway data processing charges for S3-heavy workloads.

Compute Savings Plans
Up to 66% on Fargate
1-year Compute Savings Plan covers Fargate and Lambda usage. Commit to baseline usage, on-demand for burst. No lock-in to instance types.

Right-Sizing with Cost Explorer
Continuous optimization
Monthly review of ECS task resource allocation and ElastiCache node types via AWS Cost Explorer and Compute Optimizer recommendations.

CloudWatch Log Class
50% on infrequent access logs
Use CloudWatch Logs Infrequent Access class for VPC Flow Logs and ALB access logs that are rarely queried but must be retained.

Reserved Capacity for ElastiCache
Up to 55% discount
1-year reserved node for ElastiCache Redis. Stable, predictable workload makes commitment safe.