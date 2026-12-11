# Wisecow on Kubernetes

A cow-wisdom web server, containerised and deployed to Kubernetes with TLS.

## How it works
- `Dockerfile` builds the image, which is stored in Amazon ECR
- `k8s/` holds the Deployment, Service and TLS Ingress
- `.github/workflows/deploy.yml` builds, pushes and deploys on every push to `main`

## Run it
https://16.113.37.149.sslip.io (self-signed certificate)
