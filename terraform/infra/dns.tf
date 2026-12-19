resource "aws_route53_zone" "private_zone" {
  name = "internal.aws"

  vpc {
    vpc_id = aws_vpc.main.id
  }

}

resource "aws_route53_record" "rds_record" {
  zone_id = aws_route53_zone.private_zone.zone_id
  name    = "db"
  type    = "CNAME"
  ttl     = 300
  records = [aws_db_instance.default.address]
}
