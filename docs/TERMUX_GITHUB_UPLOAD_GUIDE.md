# Step-by-Step Guide: Upload ECHOES OF EARTH to GitHub via Termux

Follow these exact steps on your Android phone using **Termux**.

## Step 1: Create an Empty Repository on GitHub
1. Open GitHub in your browser and tap **New Repository**.
2. Name it: `echoes-of-earth`
3. Set visibility to **Private** (recommended while in development) or **Public**.
4. **Do NOT** check "Add a README" or ".gitignore" (they are already inside the ZIP).
5. Tap **Create repository** and copy your repo HTTPS URL (e.g., `https://github.com/YOUR_USERNAME/echoes-of-earth.git`).

## Step 2: Prepare Termux (First Time Only)
Open Termux and run:
```bash
pkg update && pkg upgrade -y
pkg install git unzip python -y
termux-setup-storage
```
*(Tap **Allow** when Android asks for storage permission so Termux can read your `Downloads` folder.)*

## Step 3: Unzip and Verify the Project
Assuming you downloaded `echoes-of-earth-v0.1.0.zip` into your phone's `Downloads` folder:
```bash
mkdir -p ~/projects/echoes-of-earth
unzip -o ~/storage/downloads/echoes-of-earth-v0.1.0.zip -d ~/projects/echoes-of-earth
cd ~/projects/echoes-of-earth
python3 scripts/validate_repo.py
```
You should see **`ALL CHECKS PASSED`**!

## Step 4: Push to Your New GitHub Repository
Replace `YOUR_USERNAME` and `YOUR_EMAIL` with your GitHub details:
```bash
git init -b main
git config user.name "Suman Debnath"
git config user.email "YOUR_EMAIL"
git add .
git commit -m "feat: initialize ECHOES OF EARTH v0.1.0 Phase 0 & Phase 1 foundation"
git remote add origin https://github.com/YOUR_USERNAME/echoes-of-earth.git
git push -u origin main
```
*(When Git asks for a password, paste your GitHub **Personal Access Token (PAT)** with `repo` + `workflow` scopes.)*

## Step 5: Verify Automated Checks on GitHub
1. Open your repository on GitHub and tap the **Actions** tab.
2. **EOE Repo & Security Integrity Check** will automatically run and turn green.
3. Whenever you are ready to enable automated cloud Android APK builds via **EOE Android Build (Unity URP)**, add your free Unity Personal `UNITY_LICENSE`, `UNITY_EMAIL`, and `UNITY_PASSWORD` under **Settings -> Secrets and variables -> Actions**.
