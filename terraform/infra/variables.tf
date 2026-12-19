variable "subnets" {
  type = map(object({
    cidr = string
    az   = string
  }))

  default = {
    subnet1 = {
      cidr = "10.0.1.0/24"
      az   = "eu-central-1a"
    }
    subnet2 = {
      cidr = "10.0.2.0/24"
      az   = "eu-central-1b"
    }
    subnet3 = {
      cidr = "10.0.3.0/24"
      az   = "eu-central-1a"
    }
    subnet4 = {
      cidr = "10.0.4.0/24"
      az   = "eu-central-1b"
    }
  }
}
