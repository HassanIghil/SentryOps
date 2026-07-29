# SentryOps — Guide d'Installation Complet (A à Z)

> De zéro jusqu'à la démo fonctionnelle avec 2 VMs Ubuntu + Rclone → Google Drive.

---

## Table des matières

1. [Prérequis](#1-prérequis)
2. [Déploiement Docker (SentryOps Core)](#2-déploiement-docker-sentryops-core)
3. [Seeder la base de données](#3-seeder-la-base-de-données)
4. [Créer les VMs Ubuntu](#4-créer-les-vms-ubuntu)
5. [Installer Rclone + Google Drive](#5-installer-rclone--google-drive)
6. [Préparer les données de backup](#6-préparer-les-données-de-backup)
7. [Déployer l'agent SentryOps](#7-déployer-lagent-sentryops)
8. [Premier test réel](#8-premier-test-réel)
9. [Vérifier les données](#9-vérifier-les-données)
10. [Automatiser avec cron](#10-automatiser-avec-cron)
11. [Tester la robustesse (coupure réseau)](#11-tester-la-robustesse-coupure-réseau)
12. [Tester les notifications](#12-tester-les-notifications)
13. [Préparer la démo finale](#13-préparer-la-démo-finale)
14. [Annexe : commandes utiles](#14-annexe-commandes-utiles)

---

## 1. Prérequis

### Machine hôte (Windows)

| Logiciel | Version |
|----------|---------|
| Docker Desktop | Dernière |
| Git | Dernière |
| Accès réseau aux VMs | SSH + ping |
| Navigateur | Pour Flutter web |

### 2 VMs Ubuntu (VMware)

| Spécification | Valeur |
|---------------|--------|
| OS | Ubuntu 22.04 LTS |
| RAM | 2 GB (minimum) |
| Disque | 20 GB |
| Réseau | Pont ou NAT avec accès host |
| SSH | Activé (openssh-server) |

### Réseau

```
Machine hôte (Windows) : 192.168.31.X (port 8080, 8001, 3306, 8081)
VM1 prod-backup-01     : 192.168.31.Y
VM2 prod-backup-02     : 192.168.31.Z
```

---

## 2. Déploiement Docker (SentryOps Core)

### 2.1 Cloner et lancer

```powershell
# PowerShell sur la machine hôte
cd C:\Users\hassa\OneDrive\Desktop\SentryOps

# Vérifier le .env du backend
notepad backend\.env
# Vérifier que INGEST_API_TOKEN=changeme-ingest-token existe

# Lancer les services
docker compose up -d

# Vérifier que tout tourne
docker compose ps
```

Résultat attendu :
```
NAME                STATUS
sentryops-mysql     Up (healthy)
sentryops-backend   Up
sentryops-ai        Up
sentryops-pma       Up
```

### 2.2 Vérifier les services

```powershell
# Backend Laravel
curl http://localhost:8080

# AI Service
curl http://localhost:8001/health
# → {"status":"ok","service":"sentryops-ai"}

# phpMyAdmin
curl http://localhost:8081
```

### 2.3 Récupérer les infos importantes

```powershell
# Token d'ingestion (depuis backend/.env)
# INGEST_API_TOKEN=changeme-ingest-token

# IP de la machine hôte (pour que les VMs s'y connectent)
ipconfig
# Chercher l'adresse IPv4 (ex: 192.168.31.XX)
```

---

## 3. Seeder la base de données

```powershell
# Depuis le dossier SentryOps sur l'hôte
python scripts/bootstrap_servers.py

# Vérifier
docker exec sentryops-mysql mysql -u sentry -psecret sentryops ^
  -e "SELECT id, name, hostname, rclone_remote FROM servers;"
```

Résultat attendu :
```
id  name            hostname          rclone_remote
1   prod-backup-01  prod-backup-01    gdrive:SentryOps-Demo/prod-backup-01
2   prod-backup-02  prod-backup-02    gdrive:SentryOps-Demo/prod-backup-02
```

> **Note :** Si `python` n'est pas trouvé, utiliser `py` ou `python3`.

---

## 4. Créer les VMs Ubuntu

### 4.1 Installation VMware

1. Créer 2 VMs avec Ubuntu 22.04 LTS Server
2. Configurer le réseau en **Bridge** ou **NAT**
3. Installer sans interface graphique (server edition)
4. Noter les noms d'utilisateur et mots de passe

### 4.2 Activer SSH sur chaque VM

```bash
# Console directe sur la VM
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
sudo systemctl status ssh

# Récupérer l'IP
ip a
# Noter l'adresse (ex: 192.168.31.40)
```

### 4.3 Tester SSH depuis Windows

```powershell
# PowerShell sur l'hôte
ssh <user>@<VM-IP>
# Exemple : ssh ubuntu@192.168.31.40
```

> Si pas de mot de passe : `sudo passwd <user>` sur la VM.

---

## 5. Installer Rclone + Google Drive

À faire sur **chaque VM**.

### 5.1 Installer Rclone

```bash
sudo apt update
sudo apt install -y rclone
rclone version
```

### 5.2 Configurer Google Drive

```bash
rclone config
```

Suivre le menu interactif :
```
n) New remote
name: gdrive
Storage: 13 (google drive)
client_id: (laisser vide → Enter)
client_secret: (laisser vide → Enter)
scope: 1 (drive.file)
root_folder_id: (laisser vide → Enter)
service_account_file: (laisser vide → Enter)
Edit advanced config: n
Use auto config: y
  → Un navigateur OAuth s'ouvre → Connecter Google
  → Copier le code si pas de navigateur
Configure this as a Shared Drive: n
Keep this "gdrive" remote: y
```

### 5.3 Vérifier Google Drive

```bash
# Lister les dossiers racine
rclone lsd gdrive:

# Créer les dossiers du projet (1 seule fois par remote)
rclone mkdir gdrive:SentryOps-Demo
rclone mkdir gdrive:SentryOps-Demo/prod-backup-01   # Sur VM1 seulement
rclone mkdir gdrive:SentryOps-Demo/prod-backup-02   # Sur VM2 seulement

# Vérifier
rclone lsd gdrive:SentryOps-Demo
rclone lsf gdrive:SentryOps-Demo/prod-backup-01
```

### 5.4 Sécurité

```bash
# Ne JAMAIS committer rclone.conf
echo "$HOME/.config/rclone/rclone.conf" >> .gitignore

# Si besoin de sauvegarder la config
cp ~/.config/rclone/rclone.conf ~/rclone.conf.backup
chmod 600 ~/rclone.conf.backup
```

---

## 6. Préparer les données de backup

À faire sur **chaque VM**.

### 6.1 Créer les dossiers source

```bash
mkdir -p ~/backup-source/documents
mkdir -p ~/backup-source/database
mkdir -p ~/backup-source/logs
```

### 6.2 Générer des fichiers réalistes

```bash
# Sur VM1 (100 MB + 50 MB)
dd if=/dev/urandom of=~/backup-source/documents/data.bin bs=1M count=100
dd if=/dev/urandom of=~/backup-source/database/dump.sql bs=1M count=50

# Sur VM2 (200 MB + 30 MB)
dd if=/dev/urandom of=~/backup-source/logs/app.log bs=1M count=200
dd if=/dev/urandom of=~/backup-source/configs.tar.gz bs=1M count=30
```

### 6.3 Tester Rclone manuellement

```bash
# Sur VM1
rclone sync ~/backup-source gdrive:SentryOps-Demo/prod-backup-01 -v --stats 5s

# Sur VM2
rclone sync ~/backup-source gdrive:SentryOps-Demo/prod-backup-02 -v --stats 5s

# Vérifier
rclone ls gdrive:SentryOps-Demo/prod-backup-01
```

---

## 7. Déployer l'agent SentryOps

### 7.1 Copier les scripts sur chaque VM

```powershell
# PowerShell sur l'hôte
scp -r C:\Users\hassa\OneDrive\Desktop\SentryOps\scripts\* <user>@<VM1-IP>:/opt/sentryops/scripts/
scp -r C:\Users\hassa\OneDrive\Desktop\SentryOps\scripts\* <user>@<VM2-IP>:/opt/sentryops/scripts/
```

### 7.2 Installer les dépendances Python

```bash
# Sur chaque VM
cd /opt/sentryops/scripts
pip3 install requests
```

### 7.3 Tester l'agent en mode dry-run

```bash
# Sur chaque VM
cd /opt/sentryops/scripts

python3 rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log
python3 rclone-backup-agent.py --dry-run --fixture fixtures/rclone_failure.log
python3 rclone-backup-agent.py --dry-run --fixture fixtures/rclone_partial.log
```

Résultat attendu : le payload JSON s'affiche sans être envoyé à l'API.

### 7.4 Corriger les permissions (si besoin)

```bash
# Créer les dossiers de log et outbox
sudo mkdir -p /var/log
sudo mkdir -p /var/lib/sentryops-agent/outbox
sudo touch /var/log/sentryops-agent.log
sudo chmod 666 /var/log/sentryops-agent.log
sudo chown -R $USER:$USER /var/lib/sentryops-agent
```

---

## 8. Premier test réel

### 8.1 Configurer les variables d'environnement

**Sur VM1 (prod-backup-01) :**

```bash
export SENTRYOPS_INGEST_TOKEN="changeme-ingest-token"
export SERVER_ID="1"
export SERVER_HOSTNAME="prod-backup-01"
export RCLONE_REMOTE="gdrive:SentryOps-Demo/prod-backup-01"
export BACKUP_SOURCE="$HOME/backup-source"
export SENTRYOPS_API_URL="http://192.168.31.XX:8080"   # ← mettre l'IP de l'hôte
```

**Sur VM2 (prod-backup-02) :**

```bash
export SENTRYOPS_INGEST_TOKEN="changeme-ingest-token"
export SERVER_ID="2"
export SERVER_HOSTNAME="prod-backup-02"
export RCLONE_REMOTE="gdrive:SentryOps-Demo/prod-backup-02"
export BACKUP_SOURCE="$HOME/backup-source"
export SENTRYOPS_API_URL="http://192.168.31.XX:8080"   # ← mettre l'IP de l'hôte
```

### 8.2 Exécuter l'agent

```bash
# Sur chaque VM
cd /opt/sentryops/scripts
python3 rclone-backup-agent.py
```

Résultat attendu :
```
[INFO] Starting backup: rclone sync /home/xx/backup-source gdrive:... -v
[INFO] Rclone exit code: 0
[INFO] Parsed - status=success files=XX volume=XXX bytes duration=XXs bandwidth=XXX bps
[INFO] POST to http://192.168.31.XX:8080/api/sync-logs → 201
```

### 8.3 Si l'API n'est pas joignable

```bash
# Vérifier la connectivité
curl http://192.168.31.XX:8080/api/sync-logs

# Sur l'hôte, vérifier que Docker expose le port
docker compose ps
# Vérifier le firewall Windows (autoriser port 8080)
```

---

## 9. Vérifier les données

### 9.1 Depuis l'hôte

```powershell
# Voir les logs de sync
curl http://localhost:8080/api/sync-logs

# Voir les statistiques
curl http://localhost:8080/api/sync-logs/stats

# Voir les serveurs
curl http://localhost:8080/api/servers
```

### 9.2 Depuis MySQL

```powershell
docker exec sentryops-mysql mysql -u sentry -psecret sentryops -e "
  SELECT s.name, sl.status, sl.volume_copied_bytes, sl.created_at
  FROM sync_logs sl
  JOIN servers s ON s.id = sl.server_id
  ORDER BY sl.created_at DESC
  LIMIT 10;"
```

### 9.3 Depuis phpMyAdmin

- Ouvrir http://localhost:8081
- Serveur : `mysql`
- Utilisateur : `sentry`
- Mot de passe : `secret`
- Base : `sentryops`
- Table : `sync_logs`

### 9.4 Depuis Flutter

- Ouvrir http://localhost:8080
- Login : `admin@gmsoft.local` / `password`
- Dashboard : voir les 2 serveurs, graphiques volumes, statuts

---

## 10. Automatiser avec cron

### 10.1 Créer un fichier d'environnement

```bash
# Sur chaque VM
sudo tee /etc/sentryops-agent.conf > /dev/null << 'EOF'
SENTRYOPS_INGEST_TOKEN=changeme-ingest-token
SERVER_ID=1
SERVER_HOSTNAME=prod-backup-01
RCLONE_REMOTE=gdrive:SentryOps-Demo/prod-backup-01
BACKUP_SOURCE=/home/<user>/backup-source
SENTRYOPS_API_URL=http://192.168.31.XX:8080
EOF

# Protéger le fichier
sudo chmod 600 /etc/sentryops-agent.conf
sudo chown root:root /etc/sentryops-agent.conf
```

> Adapter les valeurs pour VM2 (SERVER_ID=2, prod-backup-02, etc.)

### 10.2 Ajouter la tâche cron

```bash
crontab -e
```

Ajouter la ligne :
```cron
# Toutes les heures à la minute 0
0 * * * * export $(sudo cat /etc/sentryops-agent.conf | xargs) && /usr/bin/python3 /opt/sentryops/scripts/rclone-backup-agent.py >> /var/log/sentryops-agent-cron.log 2>&1

# Toutes les 5 minutes pour les tests (optionnel)
*/5 * * * * export $(sudo cat /etc/sentryops-agent.conf | xargs) && /usr/bin/python3 /opt/sentryops/scripts/rclone-backup-agent.py >> /var/log/sentryops-agent-cron.log 2>&1
```

### 10.3 Vérifier que cron tourne

```bash
crontab -l
tail -f /var/log/sentryops-agent-cron.log
```

---

## 11. Tester la robustesse (coupure réseau)

### 11.1 Test 1 : API indisponible

```bash
# Sur une VM
export SENTRYOPS_API_URL="http://192.168.31.XX:9999"   # Mauvais port
python3 /opt/sentryops/scripts/rclone-backup-agent.py
```

Résultat attendu :
```
[WARNING] POST attempt 1/3 failed: Connection refused
[WARNING] POST attempt 2/3 failed: Connection refused
[WARNING] POST attempt 3/3 failed: Connection refused
[WARNING] All 3 retries exhausted. Saving payload to outbox.
[INFO] Payload saved to /var/lib/sentryops-agent/outbox/report-20260729-XXXXX.json
```

### 11.2 Restaurer et vider l'outbox

```bash
export SENTRYOPS_API_URL="http://192.168.31.XX:8080"
python3 /opt/sentryops/scripts/rclone-backup-agent.py --process-outbox-only
```

Résultat attendu :
```
[INFO] Processing 1 outbox file(s)...
[INFO] Delivered: report-20260729-XXXXX.json → deleted
[INFO] Outbox flush complete
```

### 11.3 Test 2 : Jeton invalide

```bash
export SENTRYOPS_INGEST_TOKEN="INVALID-TOKEN"
python3 /opt/sentryops/scripts/rclone-backup-agent.py
```

Résultat attendu :
```
[ERROR] POST failed with HTTP 401 - payload NOT saved to outbox
```
> Les erreurs 401/403/422 ne sont PAS sauvegardées dans l'outbox (inutile de rejouer).

### 11.4 Test 3 : Échec Rclone

```bash
export RCLONE_REMOTE="gdrive:DOES-NOT-EXIST"
python3 /opt/sentryops/scripts/rclone-backup-agent.py
```

Résultat attendu :
```
[INFO] Parsed - status=failed
[INFO] POST → 201 (l'échec est enregistré dans SentryOps)
```

---

## 12. Tester les notifications

### 12.1 Forcer un échec

```bash
# Sur VM1
export RCLONE_REMOTE="gdrive:INVALID"
python3 /opt/sentryops/scripts/rclone-backup-agent.py

# Revenir au remote valide ensuite
export RCLONE_REMOTE="gdrive:SentryOps-Demo/prod-backup-01"
python3 /opt/sentryops/scripts/rclone-backup-agent.py
```

### 12.2 Vérifier dans Flutter

1. Ouvrir http://localhost:8080
2. Se connecter
3. Aller dans l'onglet **Overview**
4. Le serveur en échec apparaît en **rouge**
5. Une notification locale s'affiche : *"Backup Failed on prod-backup-01"*
6. Cliquer sur la cloche → écran **Notifications** avec l'historique

### 12.3 Configurer un seuil d'alerte

1. Aller dans l'onglet **Thresholds**
2. Cliquer sur **+** (FAB)
3. Configurer :
   - Server : prod-backup-01
   - Metric : `failed_runs`
   - Operator : `>`
   - Value : `0`
4. Sauvegarder
5. Forcer un échec → notification de seuil déclenchée

---

## 13. Préparer la démo finale

### 13.1 Checklist pré-démo

```powershell
# Sur l'hôte
docker compose ps                     # Tous les services UP
curl http://localhost:8001/health     # AI Service OK
curl http://localhost:8080            # Backend OK
curl http://localhost:8081            # phpMyAdmin OK
```

```bash
# Sur chaque VM
python3 /opt/sentryops/scripts/rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log
```

### 13.2 Script de démo (7 parties)

| Partie | Durée | Ce qu'on montre |
|--------|-------|-----------------|
| 1. Architecture | 2 min | Schéma : VM → Rclone → Agent → API → MySQL → Flutter |
| 2. Backup réussi | 3 min | Lancer l'agent, montrer les données dans Flutter (vert) |
| 3. Dashboard | 2 min | Graphiques volumes, historique, statuts des 2 serveurs |
| 4. Échec + Notification | 3 min | Forcer un échec Rclone → rouge + notification locale |
| 5. Seuils | 3 min | Configurer une règle, déclencher l'alerte |
| 6. Coupure réseau | 4 min | Débrancher → outbox → rebrancher → récupération |
| 7. IA | 2 min | Anomalies, prévisions, risk scores dans l'onglet AI Insights |

### 13.3 Démarrer la démo

```bash
# Nettoyer les logs récents (optionnel)
docker exec sentryops-mysql mysql -u sentry -psecret sentryops -e "DELETE FROM sync_logs WHERE created_at > NOW() - INTERVAL 1 HOUR;"

# Lancer un backup réussi sur VM1
export SENTRYOPS_INGEST_TOKEN="changeme-ingest-token"
export SERVER_ID="1"
export SERVER_HOSTNAME="prod-backup-01"
export RCLONE_REMOTE="gdrive:SentryOps-Demo/prod-backup-01"
export BACKUP_SOURCE="$HOME/backup-source"
export SENTRYOPS_API_URL="http://192.168.31.XX:8080"

cd /opt/sentryops/scripts && python3 rclone-backup-agent.py

# Puis faire de même sur VM2
```

---

## 14. Annexe : commandes utiles

### Dépannage réseau

```bash
# Depuis une VM, tester la connexion à l'hôte
ping 192.168.31.XX
curl http://192.168.31.XX:8080/api/sync-logs

# Depuis l'hôte
ping 192.168.31.YY     # VM1
ping 192.168.31.ZZ     # VM2
```

### Logs Docker

```powershell
docker compose logs --tail=50 backend
docker compose logs --tail=50 ai-service
docker compose logs --tail=50 mysql
```

### Exécution manuelle de l'agent

```bash
# Mode normal
python3 rclone-backup-agent.py

# Mode dry-run (sans Rclone, sans API)
python3 rclone-backup-agent.py --dry-run --fixture fixtures/rclone_success.log

# Traitement de l'outbox seulement
python3 rclone-backup-agent.py --process-outbox-only
```

### Tester le parser seulement

```bash
python3 -c "
from rclone_parser import parse_rclone_output
with open('fixtures/rclone_success.log') as f:
    print(parse_rclone_output(f.read()))
"
```

### Lancer tous les tests

```bash
cd /opt/sentryops/scripts
python3 -m pytest test_rclone_parser.py test_rclone_agent.py -v
```

### Permissions courantes

```bash
# Log
sudo chmod 666 /var/log/sentryops-agent.log

# Outbox
sudo mkdir -p /var/lib/sentryops-agent/outbox
sudo chown -R $USER:$USER /var/lib/sentryops-agent

# Agent
sudo chmod +x /opt/sentryops/scripts/*.py
```

---

## Références

- Guide détaillé de l'agent : `scripts/README_agent.md`
- Script de démo complet : `docs/DEMO_CHECKLIST.md`
- Code source du parser : `scripts/rclone_parser.py`
- Code source de l'agent : `scripts/rclone_backup_agent.py`
