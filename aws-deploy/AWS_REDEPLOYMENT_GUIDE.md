# AWS Hosting & Disaster Recovery Playbook: TaskManager

This guide contains everything required to recreate the entire AWS cloud hosting environment for the **TaskManager** application from scratch in a **single command**, whenever needed for interviews, live demos, or portfolio reviews.

---

## ⚡ 1. The Single-Command Deployment

Whenever you need to spin up the application on AWS:

```bash
cd /home/bhargav/personal/dev/devops/projects/taskManager/aws-deploy
./deploy.sh
```

### What this single command automatically does:
1. **Validates AWS Identity & Region:** Ensures AWS CLI is configured for `ap-south-1` (Mumbai).
2. **Provisions Security Group (`taskmanager-sg`):** Opens ports:
   - `22` (SSH management)
   - `80` (HTTP - Frontend React/Nginx app)
   - `5000` (Backend REST API)
   - `3000` (Development/Alternate UI port)
3. **Validates / Creates SSH Key Pair (`taskManager`):** Ensures your local `taskManager.pem` key is recognized.
4. **Ensures ECR Repositories Exist:** Verifies `taskmanager-backend` and `taskmanager-frontend`. If not pushed, builds and pushes Docker images directly.
5. **Launches EC2 Instance (`taskmanager-server`):**
   - **Type:** `t3.micro` (Free-Tier eligible)
   - **OS:** Ubuntu 24.04 LTS (Noble)
   - **Storage:** 8 GB `gp3` root volume (Free-Tier eligible, `DeleteOnTermination: true`)
   - **Public IPv4:** Automatically assigned
6. **Remote Host Initialization:** Installs Docker, Docker Compose, AWS CLI, and sets up permissions.
7. **Deploys Application Stack:**
   - Transfers `docker-compose.prod.yml` and `.env` to `~/app`
   - Authenticates Docker to AWS ECR and pulls images
   - Launches `taskmanager-postgres`, `taskmanager-backend`, and `taskmanager-frontend`
   - Runs database migrations (`npm run migrate`)
   - Restores database state (`db_backup.sql`) & seeds sample tasks (`npm run seed`)
8. **Outputs Live URLs:** Prints the public IP, web application URL, and backend API status.

---

## 🛑 2. The Single-Command Teardown

When your interview or demo is finished, run this to terminate all AWS resources and stop all charges immediately:

```bash
cd /home/bhargav/personal/dev/devops/projects/taskManager/aws-deploy
./destroy.sh
```

---

## 📐 3. Infrastructure & Architecture Reference

| Resource | Value / Configuration | Purpose |
| :--- | :--- | :--- |
| **AWS Region** | `ap-south-1` (Mumbai) | Lowest latency |
| **VPC** | Default VPC | Standard public subnet routing |
| **Instance Type** | `t3.micro` (2 vCPU, 1 GB RAM) | Runs Docker containers with low memory footprint |
| **OS Image** | Ubuntu 24.04 LTS (`amd64`) | Latest stable Canonical Ubuntu |
| **Root Volume** | 8 GB `gp3` | Fast baseline SSD disk (3000 IOPS, 125 MB/s) |
| **Security Group** | `taskmanager-sg` | Inbound: 22, 80, 5000, 3000 from `0.0.0.0/0` |
| **Key Pair** | `taskManager` (`taskManager.pem`) | SSH administrative access (`ubuntu@<PUBLIC_IP>`) |
| **Container Engine** | Docker Compose v2 | Multi-container orchestration |
| **Database** | `postgres:16-alpine` | Persistent PostgreSQL 16 on Docker volume `postgres_data` |
| **Backend** | Node.js Express API | Container port 5000 |
| **Frontend** | React + Vite + Nginx | Container port 80 (Reverse proxies `/api` to backend) |

---

## 🔑 4. Environment Variables Reference

Stored securely in `aws-deploy/prod.env`:
```ini
PORT=5000
NODE_ENV=production
DB_HOST=postgres
DB_PORT=5432
DB_USER=task_user
DB_PASSWORD=task_secure_password_2026
DB_NAME=taskmanager_db
JWT_SECRET=super_secret_jwt_key_production_taskmanager_2026
VITE_API_URL=/api
```

---

## 🗄️ 5. Database Backup & Restore

A database backup is maintained at:
`/home/bhargav/personal/dev/devops/projects/taskManager/db_backup.sql`

* **Manual dump:**
  ```bash
  ssh -i taskManager.pem ubuntu@<IP> "docker compose -f ~/app/docker-compose.prod.yml exec postgres pg_dump -U task_user taskmanager_db" > db_backup.sql
  ```
* **Manual restore:**
  ```bash
  ssh -i taskManager.pem ubuntu@<IP> "docker exec -i taskmanager-postgres psql -U task_user taskmanager_db" < db_backup.sql
  ```
*(The automated `./deploy.sh` script does this restoration step automatically).*

