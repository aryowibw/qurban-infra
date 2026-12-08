BT='`'
BT3='```'
# 🐐 Qurban Coupon & Distribution System — High-Availability Infrastructure

![Terraform](https://img.shields.io/badge/IaC-Terraform-623CE4?logo=terraform&logoColor=white)
![Docker](https://img.shields.io/badge/Container-Docker-2496ED?logo=docker&logoColor=white)
![Proxmox](https://img.shields.io/badge/Failover-Proxmox_VE-E57000?logo=proxmox&logoColor=white)
![Cloudflare](https://img.shields.io/badge/Tunneling-Cloudflare-F38020?logo=cloudflare&logoColor=white)
![Laravel](https://img.shields.io/badge/Target_App-Laravel_13-FF2D20?logo=laravel&logoColor=white)

A resilient, hybrid-cloud DevOps architecture designed for a **Real-Time Qurban Coupon & Meat Distribution System (Laravel 13)**.

This repository demonstrates how to deploy and maintain zero-downtime operations during peak Eid al-Adha hours—handling **on-site coupon registration**, **instant Bluetooth thermal QR printing**, and **high-concurrency QR scanning at distribution counters**—hosted primarily on **Biznet Gio NEO VPS** with automated local failover to an on-premise **Proxmox VE** node via **Cloudflare Tunnel**.

---

## 📋 Table of Contents
- [Problem Statement & Field Challenges](#-problem-statement--field-challenges)
- [System Architecture & Failover Flow](#-system-architecture--failover-flow)
- [Key Engineering Decisions & Trade-offs](#-key-engineering-decisions--trade-offs)
- [Tech Stack](#-tech-stack)
- [Repository Structure](#-repository-structure)
- [Quick Start & Deployment Guide](#-quick-start--deployment-guide)

---

## 🎯 Problem Statement & Field Challenges

Managing Qurban coupon distribution in the field presents critical operational constraints:
1. **Unstable Local Internet at Mosque/Field Sites:** Distribution points rely on cellular or local Wi-Fi to print QR coupons via Bluetooth thermal printers and validate scans. Cloud connectivity drops can halt physical queues immediately.
2. **Strict Idempotency & Zero Double-Redemption:** Thousands of coupons must be validated with sub-second latency without race conditions or duplicate meat claims.
3. **Zero Port Forwarding on Local Failover:** On-premise Proxmox VE servers behind CGNAT/dynamic IPs must seamlessly take over traffic without exposing public ports or reconfiguring DNS manually.

---

## 🏗 System Architecture & Failover Flow

${BT3}mermaid
flowchart TB
    subgraph FieldDevices["1. On-Site Field Devices (Mosque / Distribution Post)"]
        RegDesk[Registration Tablet + Bluetooth POS Printer]
        ScanPost[Distribution Counter QR Scanner]
    end

    subgraph EdgeRouting["2. Edge Security & Zero-Trust Failover"]
        CF[Cloudflare DNS & Load Balancer Healthcheck]
        Tunnel[Cloudflare Tunnel - cloudflared]
    end

    subgraph PrimaryCloud["3. Primary Cloud: Biznet Gio NEO VPS"]
        Nginx1[Nginx Reverse Proxy]
        App1[Laravel 13 App + Reverb]
        Worker1[Redis Queue Workers]
        DB1[(MySQL 8.4 Primary)]
    end

    subgraph FailoverNode["4. Disaster Recovery / Failover: On-Premise Proxmox VE"]
        Nginx2[Nginx Reverse Proxy]
        App2[Laravel 13 App + Reverb]
        Worker2[Redis Queue Workers]
        DB2[(MySQL 8.4 Failover Replica)]
    end

    RegDesk & ScanPost -- HTTPS / WSS --> CF
    CF -- Primary Active --> Nginx1
    CF -. Healthcheck Failed / Auto-Failover .-> Tunnel
    Tunnel -- Encrypted Outbound Tunnel --> Nginx2

    Nginx1 --> App1 --> Worker1 --> DB1
    Nginx2 --> App2 --> Worker2 --> DB2
    DB1 -. Encrypted SSH Pull Sync (Every 5m) .-> DB2
${BT3}

---

## ⚖️ Key Engineering Decisions & Trade-offs

| Decision Area | Chosen Approach | Trade-offs & Justification |
| :--- | :--- | :--- |
| **Hybrid Failover Strategy** | **Biznet Gio VPS** (Primary) + **Proxmox VE** (Local Failover) | **Trade-off:** Requires maintaining scheduled database synchronization and two Terraform state files.<br>**Justification:** Combines cloud reliability (${BT}<15ms${BT} Indonesian latency) with local survival capability—if external internet routing degrades, traffic fails over cleanly to the on-premise Proxmox node. |
| **Zero-Trust Ingress** | **Cloudflare Tunnel (${BT}cloudflared${BT})** | **Trade-off:** Adds minimal proxy hop overhead (${BT}~5-10ms${BT}).<br>**Justification:** Eliminates the need for static public IPs, DDNS, or open router ports on the local Proxmox VE server behind CGNAT, while providing built-in DDoS protection and SSL termination. |
| **Database Failover Sync** | **Pull-Based SSH ${BT}mysqldump${BT} (${BT}--single-transaction${BT})** | **Trade-off:** Recovery Point Objective (RPO) is bounded by the 5-minute cron interval.<br>**Justification:** Avoids exposing MySQL replication port (${BT}3306${BT}) over the public internet or configuring complex VPN tunnels between cloud and behind-NAT on-premise hardware. |
| **Thermal POS Integration** | **Client-Side Web Bluetooth / ESC-POS Payload API** | **Trade-off:** Requires modern Chromium-based browsers on registration tablets.<br>**Justification:** Offloads hardware driver complexity from the Dockerized Laravel backend; server only generates lightweight signed QR tokens and ESC/POS byte payloads. |
| **Queue & Concurrency** | **Redis Atomic Locks + Isolated Workers** | **Trade-off:** Higher RAM footprint for dedicated Redis and worker containers.<br>**Justification:** Prevents race conditions when multiple distribution posts scan coupons simultaneously and decouples receipt logging/audit trails from real-time scan validation. |

---

## 🛠 Tech Stack

* **Application Runtime:** Laravel 13, PHP 8.4-FPM (Alpine), Nginx, Laravel Reverb (Real-time Stock & Claim Monitor)
* **Data & Queue Broker:** MySQL 8.4 LTS, Redis 7.4 (Atomic Locks & Queue)
* **Containerization:** Docker (Multi-stage builds), Docker Compose v2 (with Profiles)
* **Infrastructure as Code:** Terraform (${BT}openstack${BT} provider for Biznet Gio NEO & ${BT}bpg/proxmox${BT} provider for Proxmox VE)
* **Edge & Failover:** Cloudflare Load Balancer, Cloudflare Tunnel (${BT}cloudflared${BT})
* **CI/CD & DevSecOps:** GitHub Actions, GitHub Container Registry (GHCR), Aqua Trivy

---

## 📂 Repository Structure

${BT3}text
qurban-coupon-infra/
├── .github/workflows/             # CI image build/Trivy scan & dual-target CD workflows
├── docker/
│   ├── Dockerfile                 # Multi-stage PHP 8.4 Alpine + Node Vite build
│   ├── entrypoint.sh              # Role switcher (app, worker-checkin, reverb)
│   ├── nginx/default.conf         # Reverse proxy with WebSocket & healthcheck endpoints
│   └── php/php.ini                # OPcache & production memory tuning
├── terraform/
│   ├── biznet-gio-primary/        # OpenStack IaC for primary cloud VPS
│   └── proxmox-ve-failover/       # Proxmox VE VM provisioning + Cloud-Init Docker bootstrap
├── deploy/
│   ├── docker-compose.prod.yml    # Unified stack (supports --profile tunnel for failover)
│   └── .env.example               # Production environment template
├── scripts/
│   └── sync-db-to-proxmox.sh      # Automated pull-based MySQL backup & restore over SSH
└── README.md
${BT3}

---

## 🚀 Quick Start & Deployment Guide

### 1. Provision Primary Cloud (Biznet Gio NEO)
${BT3}bash
cd terraform/biznet-gio-primary
terraform init && terraform apply
${BT3}

### 2. Provision Failover Node (Proxmox VE)
${BT3}bash
cd terraform/proxmox-ve-failover
export TF_VAR_proxmox_endpoint="https://YOUR_PROXMOX_IP:8006/"
export TF_VAR_proxmox_api_token="terraform@pam!provider=your-token-secret"
export TF_VAR_ssh_public_key="\$(cat ~/.ssh/id_ed25519.pub)"
terraform init && terraform apply
${BT3}

### 3. Deploy Application Stack via Docker Compose
* **On Primary Cloud (Biznet Gio VPS):**
${BT3}bash
cd deploy
cp .env.example .env.production
docker compose -f docker-compose.prod.yml up -d
${BT3}

* **On Failover Node (Proxmox VE with Cloudflare Tunnel):**
${BT3}bash
cd deploy
cp .env.example .env.production
CF_TUNNEL_TOKEN="your-cloudflare-tunnel-token" docker compose -f docker-compose.prod.yml --profile tunnel up -d
${BT3}

### 4. Enable Automated Database Sync (On Proxmox Failover VM)
${BT3}bash
chmod +x scripts/sync-db-to-proxmox.sh
(crontab -l 2>/dev/null; echo "*/5 * * * * /opt/qurban-app/scripts/sync-db-to-proxmox.sh >> /var/log/qurban-db-sync.log 2>&1") | crontab -
${BT3}
EOF

echo "✅ File README.md lengkap dan bebas error berhasil dibuat!"
