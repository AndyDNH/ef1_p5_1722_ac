provider "aws" {
    region = "us-east-1"
}


resource "aws_security_group" "mi-sg-alb-eval" {
  name = "mi-sg-alb-eval"
  vpc_id = "vpc-098881630d1255eba"
  description = "grupo de segurida alb"
}

resource "aws_security_group" "mi-sg-ec2-eval" {
  name = "mi-sg-ec2-eval"
  vpc_id = "vpc-098881630d1255eba"
  description = "grupo de segurida alb"
}

#sg para alb 
resource "aws_vpc_security_group_ingress_rule" "ingreso-http-alb" {
  security_group_id = aws_security_group.mi-sg-alb-eval.id
  ip_protocol = "tcp"
  from_port = 80
  to_port = 80
  cidr_ipv4 = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "salida-http-alb" {
  security_group_id = aws_security_group.mi-sg-alb-eval.id
  ip_protocol = "tcp"
  from_port = 80
  to_port = 80
  referenced_security_group_id = aws_security_group.mi-sg-ec2-eval.id
}

#sg para ec2
resource "aws_vpc_security_group_ingress_rule" "ingreso-http-ec2" {
  security_group_id = aws_security_group.mi-sg-ec2-eval.id
  ip_protocol = "tcp"
  from_port = 80
  to_port = 80
  referenced_security_group_id = aws_security_group.mi-sg-alb-eval.id
}

resource "aws_vpc_security_group_egress_rule" "salida-todo-ec2" {
  security_group_id = aws_security_group.mi-sg-ec2-eval.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
}


resource "aws_instance" "instancia-ec2" {
  count                  = 3
  ami                    = "ami-00be561c77abfcb70"
  instance_type          = "t2.micro"
  key_name               = "mi-primera-llave-ac"
  vpc_security_group_ids = [aws_security_group.mi-sg-ec2-eval.id]

  tags = {
    Name = "EC2-${count.index + 1}"
  }

  user_data = <<-EOF
#!/bin/bash
dnf update -y
dnf install -y git httpd
systemctl enable --now httpd

git clone https://github.com/edison-89/app-web-cloud.git /tmp/aplicacion
cp -r /tmp/aplicacion/. /var/www/html/

echo "OK" > /var/www/html/health.html
sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html
EOF
}

resource "aws_alb" "mi-alb-instancias" {
    name = "mi-alb-instancias"
    internal = false
    load_balancer_type = "application"
    ip_address_type = "ipv4"
    subnets = ["subnet-0795008a43e301b5b", "subnet-0e8b5ec0faaa02457", 
    "subnet-0fffda1d75b97124f", "subnet-04d7c76a69fa4e76b",
     "subnet-015dd594ac099fabd", "subnet-05e1bf305c05567d2"  ] 

    security_groups = [ aws_security_group.mi-sg-alb-eval.id ]
}

resource "aws_lb_target_group" "grupo-lb" {
    name = "grupo-lb"
    vpc_id = "vpc-098881630d1255eba"
    protocol = "HTTP"
    protocol_version = "HTTP1"
    load_balancing_algorithm_type = "round_robin"
    target_type = "instance"
    port = 80
    health_check {
      enabled = true
      protocol = "HTTP"
      port = 80
      path = "/health.html"
      interval = 30
      timeout = 5
      healthy_threshold = 2
      unhealthy_threshold = 2
      matcher = "200"
    }
}

resource "aws_lb_target_group_attachment" "balancedor-attachment" {
  target_group_arn = aws_lb_target_group.grupo-lb.arn
  target_id = aws_instance.instancia-ec2[count.index].id
  count = 3
  port = 80

}

resource "aws_alb_listener" "listener-de-balanceador" {
    load_balancer_arn = aws_alb.mi-alb-instancias.arn
    default_action {
      type = "forward"
      target_group_arn = aws_lb_target_group.grupo-lb.arn
    }
    port = 80
    protocol = "HTTP"
    
  
}
