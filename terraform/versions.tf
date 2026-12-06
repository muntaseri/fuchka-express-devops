terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    key          = "fuchka-express-devops/eid-rush.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
