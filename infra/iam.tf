# Who is allowed to use the role: the EC2 service
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "k3s_node" {
  name               = "aws-devops-lab-k3s-node"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

# Minimal AWS-managed policy for the SSM agent
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.k3s_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Wrapper that attaches the role to an EC2 instance
resource "aws_iam_instance_profile" "k3s_node" {
  name = "aws-devops-lab-k3s-node"
  role = aws_iam_role.k3s_node.name
}

# Lets the node pull images from ECR (read-only)
resource "aws_iam_role_policy_attachment" "ecr_pull" {
  role       = aws_iam_role.k3s_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}
