IAM strategy, network security, data protection, and backup/recovery plans.

Identity & Access Management (IAM)
All AWS resources communicate via IAM Roles — no long-lived credentials are ever used.

ECS Task Execution Role
Allows ECS agent to pull images from ECR, write logs to CloudWatch, and retrieve secrets from Secrets Manager. Scoped to specific ECR repos and log groups.

ECS Task Role (per service)
Each microservice gets its own task role. Backend API role can access Aurora (via IAM DB auth), ElastiCache, and S3 data bucket. Integration Module role can additionally access SQS queues and EventBridge. No cross-service privilege leakage.

Lambda Execution Role (per function)
Data Sync Lambda: read SQS, write to Aurora + S3, read from external systems (via NAT/VPC endpoints). AI Chatbot Lambda: invoke Bedrock, read OpenSearch, read Aurora (read replica). Each function has a unique role — no shared Lambda role.

Aurora IAM Database Authentication
ECS tasks and Lambda authenticate to Aurora using IAM tokens instead of static passwords. Combined with Secrets Manager rotation for any remaining DB credentials (e.g., migration tools).

Service Control Policies (SCPs)
At the AWS Organization level, SCPs restrict the account to approved regions (us-east-1 only) and deny creation of unauthorized resource types.

Security Group Rules
Security Group	Direction	Protocol	Port	Source/Destination	Purpose
ALB SG	Inbound	HTTPS	443	CloudFront Prefix List	Only CloudFront can reach ALB
ALB SG	Outbound	TCP	8080	ECS App SG	Forward to app containers
ECS App SG	Inbound	TCP	8080	ALB SG	Receive traffic from ALB only
ECS App SG	Outbound	TCP	5432	Aurora SG	Connect to database
ECS App SG	Outbound	TCP	6379	Redis SG	Connect to cache
ECS App SG	Outbound	HTTPS	443	0.0.0.0/0	External APIs via NAT/VPC endpoints
Lambda SG	Outbound	TCP	5432	Aurora SG	DB access for sync workers
Lambda SG	Outbound	TCP	6379	Redis SG	Cache access
Lambda SG	Outbound	HTTPS	443	0.0.0.0/0	SQS, Bedrock, S3 via endpoints
Aurora SG	Inbound	TCP	5432	ECS App SG	App tier only
Aurora SG	Inbound	TCP	5432	Lambda SG	Lambda functions only
Aurora SG	Outbound	None	-	-	No outbound needed
Redis SG	Inbound	TCP	6379	ECS App SG	App tier cache access
Redis SG	Inbound	TCP	6379	Lambda SG	Lambda cache access
Network Access Control Lists (NACLs)
NACLs provide a secondary, stateless layer of defense at the subnet boundary:

Public Subnet NACLs: Allow inbound 443 (HTTPS) from 0.0.0.0/0, allow ephemeral ports (1024-65535) outbound. Deny all other inbound by default.
Private App Subnet NACLs: Allow inbound from public subnets (10.0.1.0/24 + 10.0.2.0/24) on port 8080. Allow outbound to DB subnets on 5432/6379. Allow outbound 443 for VPC endpoints/NAT.
Private DB Subnet NACLs: Allow inbound only from private app subnets (10.0.3.0/24 + 10.0.4.0/24) on ports 5432 and 6379. Deny all internet-routable traffic — no route to IGW or NAT GW exists for DB subnets.
NACLs complement security groups. SGs handle most filtering; NACLs add subnet-level guardrails against misconfigured SGs.

Data Protection

Encryption at Rest
Aurora PostgreSQL: Encrypted with AWS KMS customer-managed key (CMK). All storage, snapshots, replicas, and backups are encrypted.
S3 Data Lake: Server-side encryption with KMS (SSE-KMS). Bucket policy enforces aws:SecureTransport and denies unencrypted uploads.
ElastiCache Redis: At-rest encryption enabled with KMS CMK.
OpenSearch Serverless: Encrypted at rest by default with AWS-owned key; upgraded to CMK for compliance.
ECS Fargate: Ephemeral storage encrypted by default. Secrets injected from Secrets Manager (encrypted with KMS).
CloudWatch Logs: Log group encryption with KMS CMK.

Encryption in Transit
CloudFront → ALB: TLS 1.2+ enforced. ACM certificate on ALB. CloudFront uses custom SSL certificate.
ALB → ECS: TLS termination at ALB, re-encrypted to containers (end-to-end TLS optional, depends on compliance requirements).
ECS/Lambda → Aurora: SSL/TLS enforced via rds.force_ssl=1 parameter.
ElastiCache: In-transit encryption enabled (TLS).
VPC Endpoints: All interface endpoints use TLS by default.

Backup & Recovery
Aurora Automated Backups: Continuous backup to S3 with 35-day retention. Point-in-time recovery (PITR) to any second within the retention window.
Aurora Manual Snapshots: Weekly snapshots retained indefinitely for compliance. Cross-region copy for DR.
S3 Versioning: Enabled on data lake bucket. Combined with S3 Object Lock for immutable audit trail of integration data.
ElastiCache Backups: Daily automated snapshots, 7-day retention.
AWS Backup: Centralized backup policy managing Aurora, EFS (if used), and DynamoDB (if used) with cross-region copy rules.
RPO: <5 minutes (Aurora PITR). RTO: <30 minutes (Aurora failover + ECS redeployment).