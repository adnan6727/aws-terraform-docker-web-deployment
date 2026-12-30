# AWS Terraform Docker Web application Deployment

A hands-on DevOps project deploying a static portfolio website to AWS EC2 using Terraform, Amazon S3, IAM, Docker Compose and Nginx.

## Technologies

- AWS EC2
- AWS S3
- AWS IAM
- Terraform
- Ubuntu Linux
- Docker
- Docker Compose
- Nginx
- HTML

## Architecture

Terraform provisions the AWS infrastructure. Website artifacts are stored in a private S3 bucket. An EC2 instance uses an IAM role to retrieve the files and runs the website inside an Nginx Docker container.

```mermaid
flowchart TD
    A[Terraform] --> B[AWS EC2]
    A --> C[AWS S3]
    A --> D[AWS IAM]
    C -->|Website artifacts| B
    D -->|S3 read permissions| B
    B --> E[Docker Compose]
    E --> F[Nginx container]
    F --> G[Portfolio website]
```

## Project structure

```text
.
├── main.tf
├── Dockerfile
├── docker-compose.yml
├── .gitignore
├── README.md
└── site/
    └── index.html #This should be your web application I have not uploaded my index.htm file you can use yours but make sure to follow folder structure.
```

## Dockerfile

```dockerfile
FROM nginx:alpine
COPY site/ /usr/share/nginx/html/
```

## Deployment

Prerequisites: Terraform, AWS CLI, an AWS account with appropriate permissions, and configured AWS credentials.

```bash
terraform init
terraform validate
terraform plan
terraform apply
```

Review the plan before applying. AWS resources can incur charges.

Retrieve the website URL:

```bash
terraform output website_url
```

## Updating website artifacts

Example PowerShell command used during troubleshooting (replace bucket name and region with your own):

```powershell
aws s3 cp Dockerfile s3://#YOUR_BUCKET(replace)/Dockerfile --region #yourregion(replace)eu-north-1
```

On the EC2 instance, retrieve the updated artifacts and rebuild:

```bash
sudo aws s3 sync s3://#YOUR_BUCKET(replace)/ /opt/portfolio/ --region eu-north-1
cd /opt/portfolio
sudo docker compose up -d --build
sudo docker compose ps
```

Use your actual configured region. Confirm that Docker Compose publishes the required port and the EC2 security group permits the intended traffic.

## Troubleshooting

- Inspected EC2 cloud-init logs after the initial container build failed.
- Identified an invalid Dockerfile instruction format.
- Corrected the Dockerfile and uploaded it to S3.
- Synchronized the corrected artifact onto the existing EC2 instance.
- Rebuilt the Docker container without recreating the instance.
- Verified that the website opened successfully in a browser.

## Cleanup

When the environment is no longer needed, review and run:

```bash
terraform destroy
```

Check the AWS console for any remaining billable resources.

## Future improvements

- GitHub Actions CI/CD
- Custom domain and HTTPS
- Monitoring and logging

## Author

Mohamad Adnan — Cloud & DevOps portfolio project.
