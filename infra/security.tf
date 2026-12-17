resource "aws_security_group" "k3s_node" {
  name        = "aws-devops-lab-k3s-node"
  description = "k3s node: no inbound, outbound HTTP/HTTPS only"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "aws-devops-lab-k3s-node"
  }
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.k3s_node.id
  description       = "HTTPS out"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "http" {
  security_group_id = aws_security_group.k3s_node.id
  description       = "HTTP out (package repositories)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}
