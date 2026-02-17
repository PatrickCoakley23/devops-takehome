# S3 Bucket for image uploads
resource "aws_s3_bucket" "images" {
  bucket = "${var.project_name}-images-${var.environment}"

  # Variable-driven protection
  force_destroy = var.s3_force_destroy

  tags = {
    Name = "${var.project_name}-images"
  }
}

# Ensures the bucket can never be made public accidentally
resource "aws_s3_bucket_public_access_block" "images" {
  bucket = aws_s3_bucket.images.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "images" {
  bucket = aws_s3_bucket.images.id

  versioning_configuration {
    status = "Disabled"
  }
}

#Encrypt data at rest by default
resource "aws_s3_bucket_server_side_encryption_configuration" "images" {
  bucket = aws_s3_bucket.images.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}


# Archive images older than 30 days
# Infrequent tiers use slower, cheaper storage infrastructure
resource "aws_s3_bucket_lifecycle_configuration" "images" {
  bucket = aws_s3_bucket.images.id

  rule {
    id     = "archive-old-images"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }
  }
}

resource "aws_s3_bucket_cors_configuration" "images" {
  bucket = aws_s3_bucket.images.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST"]
    # Keeping "*" for take-home testing; restrict to domain in Prod.
    allowed_origins = ["*"] 
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}


# Deleted Bucket Policy. 
# Access is managed via the IAM Task Role in main.tf.
