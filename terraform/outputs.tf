output "public_ip" {
  value = aws_eip.host.public_ip
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/capstone ubuntu@${aws_eip.host.public_ip}"
}

output "jenkins_url" {
  value = "http://${aws_eip.host.public_ip}:8080"
}

output "sonarqube_url" {
  value = "http://${aws_eip.host.public_ip}:9000"
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "artifacts_bucket" {
  value = aws_s3_bucket.artifacts.bucket
}

output "instance_id" {
  value = aws_instance.host.id
}
