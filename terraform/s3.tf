resource "aws_s3_bucket" "artifacts" {
  bucket_prefix = "vprofile-artifacts-"
  force_destroy = true # Allow deletion even if not empty

  tags = {
    Name = "vprofile-artifacts"
  }
}

resource "aws_iam_role" "ec2_s3_role" {
  name = "vprofile-s3-role-tf"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "s3_access" {
  role       = aws_iam_role.ec2_s3_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "vprofile-s3-profile-tf"
  role = aws_iam_role.ec2_s3_role.name
}
