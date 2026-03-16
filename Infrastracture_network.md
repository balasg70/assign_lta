Detailed VPC configuration, subnet strategy, and compute/storage/database selections.

VPC Configuration
A single VPC with CIDR 10.0.0.0/16 (65,536 IPs) is deployed in us-east-1. This provides ample address space for current and future growth while maintaining a clean, predictable subnet layout across two Availability Zones.

Subnet Strategy

Subnet	              CIDR Block	AZ	        Type	    Purpose
Public Subnet A	      10.0.1.0/24	us-east-1a	Public	  ALB, NAT Gateway, Bastion (if needed)
Public Subnet B	      10.0.2.0/24	us-east-1b	Public	  ALB, NAT Gateway (HA)
Private App Subnet A	10.0.3.0/24	us-east-1a	Private	  ECS Fargate tasks, Lambda ENIs
Private App Subnet B	10.0.4.0/24	us-east-1b	Private	  ECS Fargate tasks, Lambda ENIs
Private DB Subnet A	  10.0.5.0/24	us-east-1a	Isolated  Aurora Primary, ElastiCache Primary
Private DB Subnet B	  10.0.6.0/24	us-east-1b	Isolated	Aurora Replica, ElastiCache Replica

Networking Components
Internet Gateway (IGW)
Attached to VPC. Public subnets route 0.0.0.0/0 → IGW. Required for ALB to receive inbound traffic from CloudFront.

NAT Gateways (x2)
One per AZ in public subnets. Private subnets route 0.0.0.0/0 → NAT GW for outbound internet access (e.g., pulling external system APIs, container image pulls). Two NAT GWs ensure HA — if one AZ fails, the other continues.

VPC Endpoints (Gateway & Interface)

S3 Gateway Endpoint: Free, avoids NAT costs for S3 data lake access.
DynamoDB Gateway Endpoint: Free, if session/config store is used.
ECR Interface Endpoints: ecr.api + ecr.dkr + S3 GW — pulls container images without NAT.
CloudWatch Logs Endpoint: Keeps log shipping in-VPC.
SQS Interface Endpoint: Lambda and ECS access SQS queues privately.
Bedrock Interface Endpoint: AI chatbot calls stay private.
Compute Strategy
Web & Application Layer — ECS Fargate
Choice: Amazon ECS on Fargate (serverless containers).

Justification:

No server management: Fargate eliminates EC2 instance patching, AMI management, and capacity planning.
Fine-grained scaling: ECS Service Auto Scaling scales tasks based on CPU/memory/request count — responds to peak loads within seconds.
Cost efficiency: Pay per vCPU-second and GB-second. No idle capacity charges. Fargate Spot for non-critical workloads can save up to 70%.
Multi-AZ by default: Tasks are distributed across AZs automatically.
Security: Each task runs in its own micro-VM (Firecracker). No shared kernel attack surface.
Configuration:
Backend API Service: 0.5 vCPU / 1 GB RAM per task, min 2 tasks (one per AZ), max 20 tasks. Integration Module: 0.25 vCPU / 0.5 GB RAM, min 2, max 10. Target tracking on ALB RequestCount (1000 req/target).
Event Processing & Integration — AWS Lambda
Choice: AWS Lambda for data synchronization workers and AI chatbot request handlers.

Justification:

Event-driven: Lambda is triggered by SQS messages and EventBridge rules — no idle compute.
Automatic scaling: Concurrent executions scale from 0 to 1000+ without configuration.
Cost: Pay only for invocation duration. Ideal for bursty, intermittent workloads like external system syncs.
VPC-attached: Lambda ENIs placed in private app subnets for Aurora and ElastiCache access.
Storage Strategy
Service	Use Case	Tier/Class	Justification
Amazon S3	Data Lake (raw + processed integration data), static assets	S3 Standard + S3-IA lifecycle (30d)	Virtually unlimited, 11-9s durability, cheap for large datasets. Lifecycle rules move cold data to IA/Glacier.
Amazon S3	CloudFront origin for frontend SPA	S3 Standard	Low latency static hosting via CloudFront origin access control.
Amazon EFS	Shared config or model files (if needed)	EFS Standard	Multi-AZ NFS mount for Fargate tasks. Only if shared file system is required.
No EBS	Not used — Fargate is serverless	N/A	Fargate tasks use ephemeral storage (20 GB default). No EBS volumes needed.
Database Strategy
Primary Database — Amazon Aurora PostgreSQL Serverless v2
Choice: Aurora PostgreSQL Serverless v2 with Multi-AZ deployment.

Justification:

PostgreSQL compatibility: Existing app uses relational DB — Aurora PostgreSQL provides drop-in compatibility with 3-5x performance over standard PostgreSQL.

Serverless v2 scaling: ACUs scale from 0.5 to 128 in increments of 0.5 ACU, responding in seconds to load changes. No capacity planning required.

Multi-AZ HA: Writer in AZ-a, reader in AZ-b. Automatic failover in <30 seconds. Storage is replicated 6 ways across 3 AZs.

Cost: Serverless v2 charges per ACU-hour consumed. Scales down to minimum during off-peak. Far cheaper than provisioned instances for variable workloads.

Integration data: Staging tables store normalized data from external systems. JSONB columns for semi-structured data from heterogeneous sources.

Configuration:
Min ACU: 0.5 | Max ACU: 32 | Engine: aurora-postgresql 15.x | Storage: auto-scaling up to 128 TB. Read replica in AZ-b for read-heavy chatbot queries.

Caching Layer — Amazon ElastiCache for Redis

Redis cluster (cluster mode disabled) with one primary + one replica across AZs. Caches frequently accessed reference data from the Enterprise Reference Data Platform and hot query results for the AI chatbot, reducing Aurora read load by ~60%.

Node type: cache.r7g.medium (cost-optimized Graviton3). Auto-failover enabled.

AI Knowledge Store — Amazon OpenSearch Serverless
Vector search collection for the AI chatbot's knowledge base. Stores embeddings of contracts, assets, and safety incident data. Serverless eliminates capacity management — scales with query volume automatically. Integrates natively with Amazon Bedrock's knowledge base feature for RAG (Retrieval-Augmented Generation)
