# 📱 Install ProTeen on your phone

No computer knowledge needed. Pick your phone and follow the steps in order.

- [I have an Android phone](#-android) (about 3 minutes, only the phone)
- [I have an iPhone](#-iphone) (about 1 to 2 hours the first time, needs a Mac)

ProTeen is a test version. It's free, and your meal plan stays on your phone.

---

## 🤖 Android

Works on Android 8 and later (almost every phone since 2018). Do all of this **on the phone**.

### Step 1: Download

1. Open this page on your phone: **[ProTeen download page](https://github.com/ItsShriks/ProTeen/releases/tag/v1.0.0-beta.1)**
2. Scroll down to **Assets**.
3. Tap the file that starts with **ProTeen** and ends with **.apk**.
4. If the browser says the file might be harmful, tap **Download anyway**. Browsers say this about every app that isn't from the Play Store.

Only download ProTeen from this page.

### Step 2: Install

1. Open the downloaded file: tap **Open** in the browser, or open the **Files** app, then **Downloads**, then the ProTeen file.
2. The first time, the phone says it isn't allowed to install apps from here. Tap **Settings**, turn on **Allow from this source**, and go back.
3. Tap **Install**.
4. If Google Play Protect shows a warning, tap **More details**, then **Install anyway**. If it offers to scan the app first, you can let it.
5. Tap **Open**. Done! 🎉

### Step 3: Tidy up (recommended)

Turn **Allow from this source** off again: **Settings > Apps > Special app access > Install unknown apps**, then tap your browser. ProTeen keeps working.

### If something doesn't work on Android

| What you see | What to do |
| --- | --- |
| **"Auto Blocker" stops the installation** (Samsung) | Go to **Settings > Security and privacy > Auto Blocker**, turn it off, install ProTeen, then turn it **back on** |
| **"App not installed"** | Check that the phone has free space and restart it. If an older ProTeen is installed, delete it and try again. That also deletes your plan |
| **"There was a problem parsing the package"** | The download was cut off. Delete the file and download it again |
| **You can't find the file** | Open the **Files** or **My Files** app and look in **Downloads** |
| **Saving to Health Connect doesn't work** | On Android 13 and older, install **Health Connect** from the Play Store first |

Names of menus differ a little between phones. If you can't find one, type its name into the search box at the top of **Settings**.

**Update:** download the newest file and install it the same way, without deleting the old app. Your plan stays.

---

## 🍎 iPhone

Apple only lets apps from the App Store install with one tap, and ProTeen isn't there yet. A **Mac** can put it on your iPhone instead. **It doesn't work with a Windows computer.** If you don't have a Mac, ask a friend who does.

### What you need

- A Mac with a recent version of macOS and about 40 GB of free space
- Your iPhone and its charging cable
- Your Apple Account (the one you use on your iPhone, free)

### Step 1: Get Xcode (once)

Xcode is Apple's free program for building apps. It's big, so the download can take an hour.

1. On the Mac, open the **App Store**, search for **Xcode** and install it.
2. Open **Xcode**. Agree to the terms. If it asks which platforms you want, choose **iOS**. Wait until it's finished.
3. In the menu bar at the top, click **Xcode > Settings > Accounts** (or **Apple Accounts**). Click **+** or **Add Apple Account** and sign in.

### Step 2: Connect your iPhone

1. Connect the iPhone to the Mac with the cable.
2. Unlock the iPhone. If it asks, tap **Trust** and enter your passcode.

### Step 3: Run one command

1. On the Mac, press **⌘ Command + Space**, type **Terminal** and press **Enter**. A window with text opens.
2. Copy this whole line, paste it into that window with **⌘ Command + V**, and press **Enter**:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/ItsShriks/ProTeen/dev/install-iphone.sh)"
```

That's the only command. It downloads ProTeen, builds it and puts it on your iPhone. If something is missing, it tells you what to do and waits.

You may be asked for two things on the way:

- **Developer Mode** (first time only). On the iPhone: **Settings > Privacy & Security**, scroll to the bottom, **Developer Mode**, turn it on and restart. After the restart, unlock the iPhone and tap **Turn On**.
- **Your Mac password**, in a window about the key "Apple Development". Enter it and click **Always Allow**. Apple uses it to sign the app.

Keep the iPhone connected and unlocked until you see **✓ ProTeen is on your iPhone**.

### Step 4: Trust the app (first time only)

If the iPhone says **Untrusted Developer**:

1. Open **Settings > General > VPN & Device Management**.
2. Tap your Apple Account, then **Trust**.
3. Open ProTeen. Done! 🎉

### After 7 days

With a free Apple Account, Apple lets the app run for **7 days**. When it stops opening, connect the iPhone and run the same command again. It also gets you the newest version. Your plan stays, as long as you don't delete the app.

### If something doesn't work on iPhone

| What you see | What to do |
| --- | --- |
| **"Xcode is missing"** or **"hasn't finished its setup"** | Do Step 1, then run the command again |
| **It keeps looking for your iPhone** | Unlock the iPhone, unplug the cable and plug it in again, then tap **Trust** |
| **Developer Mode isn't in Settings** | Open Xcode while the iPhone is connected, wait a minute, then look again |
| **"Your iPhone already has 3 apps installed this way"** | That's Apple's limit for free accounts. Delete one of those apps |
| **"Building the app failed"** | Run the command again. If it fails again, open an issue (see below) with the text you see |

**What the command does:** it puts everything into a folder called `ProTeen-iPhone` in your home folder and doesn't need administrator rights. You can [read the script](install-iphone.sh) first. To remove it all, delete that folder.

---

## First steps in ProTeen

1. Tap **Auto-fill** to plan your week.
2. Open **Shopping** to see what to buy.
3. Tap a meal in **Meals** to add it to your next mealtime.

Nutrition values are estimates, so don't use them for medical decisions.

**Still stuck?** [Open an issue](https://github.com/ItsShriks/ProTeen/issues) with your phone model and a screenshot of the problem.
