resource "aws_rds_cluster" "main" {
  cluster_identifier              = "cloud-architect-aurora"
  engine                          = "aurora-postgresql"
  engine_version                  = "15.4"
  engine_mode                     = "provisioned"
  manage_master_user_password     = true
  storage_encrypted               = true
  backup_retention_period         = 35
  deletion_protection             = true
  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 32
  }
}

resource "aws_rds_cluster_instance" "writer" {
  identifier         = "aurora-writer"
  cluster_identifier = aws_rds_cluster.main.id
  instance_class     = "db.serverless"
  engine             = "aurora-postgresql"
  availability_zone  = "us-east-1a"
}

resource "aws_rds_cluster_instance" "reader" {
  identifier         = "aurora-reader"
  cluster_identifier = aws_rds_cluster.main.id
  instance_class     = "db.serverless"
  engine             = "aurora-postgresql"
  availability_zone  = "us-east-1b"
}