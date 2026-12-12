# Wisecow on Kubernetes

Wisecow is a small web server that shows a random quote spoken by an ASCII cow. The task was to run it the way a real team would: in a container, on Kubernetes, behind HTTPS, with a pipeline that deploys every change without anyone typing commands. This repo also has two Bash scripts for Problem Statement 2.

I built everything on one AWS EC2 server (Amazon Linux 2023) and worked on it over SSH from VS Code. Nothing was installed on my own laptop.

**Live address:** https://16.113.37.149.sslip.io
The certificate is self-signed, so the browser shows a "Not secure" warning. See the TLS section for why.

**Access note:** the brief mentions both a private and a public repo. I kept it private and gave access to `nyrahul`, as the original Wisecow instructions ask. I'm happy to make it public if needed.

## Problem Statement 1: what was asked and where it is

| Requirement | Where it is |
|---|---|
| Dockerfile | `Dockerfile` |
| Kubernetes manifests | `k8s/deployment.yaml`, `k8s/service.yaml`, `k8s/ingress.yaml` |
| App exposed as a Kubernetes Service | `k8s/service.yaml` |
| CI: build and push the image on every commit | `.github/workflows/deploy.yml` (pushes to Amazon ECR) |
| CD (challenge goal): deploy automatically | The last steps of `deploy.yml` |
| TLS (challenge goal) | `k8s/ingress.yaml` with the `wisecow-tls` secret |

## How it fits together

```
git push to main
      |
      v
GitHub Actions (runner on my EC2 server)
      |-- builds the Docker image
      |-- pushes it to Amazon ECR
      '-- updates the Kubernetes deployment
                |
Browser --HTTPS--> Ingress (TLS) --> Service --> 2 Wisecow pods
```

## What's in this repo

| File | What it does |
|---|---|
| `wisecow.sh` | The original app |
| `Dockerfile` | Builds the image. It runs as a normal user, not root |
| `k8s/deployment.yaml` | Runs 2 copies of the app and replaces any that crash |
| `k8s/service.yaml` | Gives the pods one stable address inside the cluster |
| `k8s/ingress.yaml` | Takes HTTPS traffic from outside and passes it to the service |
| `.github/workflows/deploy.yml` | The pipeline: build, push to ECR, deploy |
| `scripts/` | The two Bash scripts for Problem Statement 2 |
| `screenshots/` | Proof that everything works |

## The choices I made

- **k3s** for Kubernetes. It's a light version of Kubernetes that suits one server, and it already includes the ingress controller (Traefik).
- **Amazon ECR** to store images, as the task asked. The server uses an IAM role to talk to ECR, so no AWS keys are saved anywhere.
- **A self-hosted GitHub runner** on the same EC2 server. The cluster is on that server, so the runner can deploy to it directly, without opening the Kubernetes API to the internet.
- **Image tags use the commit ID.** Every push produces a unique image, so I can always tell which version is running.

## TLS

The Ingress uses a certificate stored in a Kubernetes secret called `wisecow-tls`. I made it with `openssl`, so it's self-signed. The traffic is encrypted, but browsers don't recognise who signed the certificate, which is why Chrome shows a warning. For a real production site I would use cert-manager with Let's Encrypt and a proper domain.

The private key is **not** in this repo. It stays on the server, and `.gitignore` blocks `*.key`, `*.crt` and `*.pem`.

## Problems I ran into and how I fixed them

**1. `curl` said it couldn't connect.**
I ran `curl localhost:4499` in a new VS Code terminal, but that terminal was PowerShell on my laptop, not the server. `localhost` means "this machine", so it looked on my laptop. I logged in to EC2 with `ssh -i` in that terminal and it worked. Lesson: check the prompt before running a command.

**2. `docker push` said the repository did not exist.**
I tried to push before creating the `wisecow` repository in ECR. After creating it, the same push worked.

**3. The Ingress had empty host values.**
I generated `ingress.yaml` with a shell variable that wasn't set at that moment, so the host fields were blank. It still worked for testing, but I filled in the real address and committed the fixed file.

**4. The runner's `svc.sh` was "command not found".**
That file only appears after `config.sh` finishes, and my first attempt failed. At the "runner group" question I typed `actions` instead of pressing Enter, so it errored. I took a fresh registration token, ran `config.sh` again, pressed Enter for the defaults, and then the service installed and showed as Idle.

**5. The server's address changed, and SSH timed out once.**
After I stopped and started the instance, its public IP changed. The Ingress and certificate still pointed at the old address, so the HTTPS link stopped working. I attached an **Elastic IP**, which doesn't change, and updated the Ingress and the TLS secret for the new address. SSH timed out once on the way, so I checked that the instance was running and that the security group's SSH rule allowed my current IP, and then I could connect again.

**6. I typed a placeholder instead of the real value.**
When I regenerated the certificate, I copied `HOST=<ELASTIC-IP>.sslip.io` without replacing the placeholder. `openssl` printed an error and `curl` said "URL rejected: No host part". I set `HOST` to the real address and ran the commands again.

**7. The Actions tab was empty.**
The workflow file had never been pushed to GitHub, so there was nothing to run. I created `deploy.yml` from the GitHub web page, and the first run started right away.

**8. The image pull password expires.**
The password Kubernetes uses to pull from ECR is only valid for 12 hours. The pipeline refreshes that secret on every run, so deployments keep working.

## Proof that it works

**Images in Amazon ECR**

![ECR images](screenshots/ecr-images.png)

**Pods, Service and Ingress on Kubernetes**

![kubectl output](screenshots/kubectl-output.png)

**The app over HTTPS**

![Browser over HTTPS](screenshots/browser-https.png)

**A green pipeline run**

![Actions run](screenshots/actions-green.png)

## If I did this again

- Give the server an Elastic IP from the start.
- Use a real domain and Let's Encrypt, so there is no browser warning.
- Run the deploy step from a small GitHub-hosted job instead of a runner on the server, so a public repo never executes untrusted code on my machine.

## Running it yourself

Build and run locally:

```bash
docker build -t wisecow .
docker run -p 4499:4499 wisecow
curl http://localhost:4499
```

Deploy to a cluster:

```bash
kubectl apply -f k8s/
```

You'll need your own ECR image name in `k8s/deployment.yaml` and your own `wisecow-tls` secret.

---

## Problem Statement 2: Bash scripts

I chose two of the four objectives and wrote both in Bash. They live in `scripts/`. I picked these two because they work on the server I already had, and the health checker can watch the Wisecow app.

### 1. Application health checker: `scripts/app_health_check.sh`

Sends a request to a URL and decides if the app is UP or DOWN from the HTTP status code. Codes starting with 2 or 3 count as UP. Anything else counts as DOWN, including no answer at all (code 000) and a timeout after 5 seconds. Each result is printed and added to `~/app_health.log`. The script exits with 0 when UP and 1 when DOWN, so other tools can use it.

```bash
./scripts/app_health_check.sh                      # checks the Wisecow address
./scripts/app_health_check.sh https://example.com  # checks any URL
```

What I tested:

| Test | Result |
|---|---|
| Normal Wisecow address | HTTP 200, UP |
| A port with nothing on it | HTTP 000, DOWN |
| Wisecow scaled to 0 pods | HTTP 503, DOWN |

Wisecow answers every path with a cow, so a made-up page still returns 200. That is how the app behaves, not a fault in the script.

![App health check](screenshots/app-health-check.png)

### 2. System health monitor: `scripts/system_health_check.sh`

Checks CPU, memory, disk usage on `/`, the number of running processes, and whether Docker and k3s are running. If something goes over its limit, it prints an ALERT, saves it to `~/system_health.log`, and lists the 3 processes using the most CPU. The default limit is 80% for CPU, memory and disk, and 300 processes. You can change any limit when running it:

```bash
./scripts/system_health_check.sh
CPU_LIMIT=50 DISK_LIMIT=70 ./scripts/system_health_check.sh
```

To read CPU usage, it reads `/proc/stat` twice, one second apart, and works out how busy the CPU was in between. For memory, it uses "available" memory, so cache that Linux can free is not counted as used. Like the other script, it exits with 1 if there was any alert.

What I tested:

| Test | Result |
|---|---|
| Normal run | All OK (CPU 2%, memory 32%, disk 55%) |
| Limits set to 0%, 1%, 1% | ALERT for CPU, memory and disk |
| Two busy loops running | ALERT: CPU 100%, with the loops shown as the top processes |

Normal run:

![System health, normal run](screenshots/system-health-ok.png)

Alert when the CPU is busy:

![System health, alert](screenshots/system-health-alert.png)
