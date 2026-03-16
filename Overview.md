AWS Cloud Architecture design for a production full-stack application integrating three independent enterprise systems with an AI chatbot interface.

Application Context
The existing production application consists of a web-based frontend, multiple backend services, and a relational database supporting core transactional workflows. It must be extended to integrate with three independent enterprise systems operated by different internal business units.

These systems are heterogeneous, have different data models, update frequencies, and reliability characteristics, and are not guaranteed to be always available.

A new module will consume data from all three systems, and an AI chatbot will allow users to query statistics about contracts, assets, and safety incidents using natural language.

Systems to be Integrated
Enterprise Reference Data Platform
Centralized source of reference and lifecycle data for core entities. Maintains unique identifiers, classification attributes, lifecycle states, update timestamps, quality indicators, and a history of notable state changes.

Low-to-medium update frequency, high read volume, critical for data consistency.
Operational Events & Reporting System
Collects time-based operational events across business units. Includes event timestamps, origin identifiers, involved parties, categorization, severity levels, follow-up actions, and audit metadata.

High-frequency event ingestion, bursty traffic patterns, append-heavy workload.
Transactional Ledger & Forecasting System
Financial and transactional records for ongoing business activities. Tracks completed transactions, scheduled future transactions, delayed cases, reserved amounts, and aggregate status summaries.

Medium frequency, strong consistency requirements, time-series characteristics.

Key Business Requirements

Availability
Highly available, resilient to AZ failure

Performance
Auto-scale to handle peak loads seamlessly

Security
Least privilege, DB access restricted to app layer

Cost
Cost-effective, all services justified