# Bucket de artefatos: o zip do app e os SQLs do banco (as EC2s puxam no boot/deploy).
resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "artifacts" {
  bucket        = "${var.projeto}-artifacts-${random_id.suffix.hex}"
  force_destroy = true
  tags          = { Name = "${var.projeto}-artifacts" }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# SQLs do banco — sobem ANTES da EC2 Linux (que os puxa no boot).
resource "aws_s3_object" "db_init" {
  bucket = aws_s3_bucket.artifacts.id
  key    = "db/0001_init.sql"
  source = "${path.module}/../db/migrations/0001_init.sql"
  etag   = filemd5("${path.module}/../db/migrations/0001_init.sql")
}

resource "aws_s3_object" "db_seed" {
  bucket = aws_s3_bucket.artifacts.id
  key    = "db/seed.sql"
  source = "${path.module}/../db/seed.sql"
  etag   = filemd5("${path.module}/../db/seed.sql")
}
