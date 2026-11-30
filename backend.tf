terraform {
  cloud {
    hostname     = "app.terraform.io" # replace with your TFE hostname if self-hosted
    organization = "your-org"         # replace with your TFE organization name

    workspaces {
      name = "cuberai-250-database-prod" # use cuberai-250-database-dev for dev
    }
  }
}
