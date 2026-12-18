resource "aws_instance" "jenkins" {
  ami           = data.aws_ami.jenkins_ami.id
  instance_type = "t3a.medium"

  subnet_id = aws_subnet.main["subnet1"].id #public

  associate_public_ip_address = true

  vpc_security_group_ids = [aws_security_group.ec2_sg.id, aws_security_group.jenkins.id]

  iam_instance_profile = aws_iam_instance_profile.ssm_profile.name

  tags = {
    Name = "jenkins-server"
    SSM  = "Enabled"
  }
}
