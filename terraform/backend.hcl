bucket       = "taskboard-capstone-tfstate-337869307367"
key          = "capstone/terraform.tfstate"
region       = "ap-southeast-2"
encrypt      = true
use_lockfile = true # lock file in S3 stops two applies at once; no DynamoDB table needed
