resource "aws_iam_role" "server" {
  name = "${var.name_prefix}-server"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# The one managed policy a server needs to be managed by Systems Manager
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Least privilege extras: read the playbook, write session transcripts, stream session logs
resource "aws_iam_role_policy" "server_extras" {
  name = "fleet-bucket-and-session-logs"
  role = aws_iam_role.server.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadPlaybooks"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "${aws_s3_bucket.fleet.arn}/ansible/*"
      },
      {
        Sid      = "WriteSessionTranscripts"
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = "${aws_s3_bucket.fleet.arn}/session-logs/*"
      },
      {
        Sid      = "BucketInfo"
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetEncryptionConfiguration", "s3:GetBucketLocation"]
        Resource = aws_s3_bucket.fleet.arn
      },
      {
        Sid      = "StreamSessionLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams", "logs:DescribeLogGroups"]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "server" {
  name = "${var.name_prefix}-server"
  role = aws_iam_role.server.name
}
