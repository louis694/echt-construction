# TaskBoard: get it on your iPhone

## The quick way (one command)

1. Plug your iPhone into the Mac with a cable. Unlock it. Tap **Trust** if it asks.
2. On the Mac, open **Terminal** (press ⌘ Space, type `Terminal`, press Return).
3. Paste this line and press Return:

```
cd ~ && (git -C TaskBoard-src pull -q 2>/dev/null || git clone -q --depth 1 -b claude/tradie-task-dashboard-app-sxuw4o https://github.com/louis694/echt-construction.git TaskBoard-src) && bash TaskBoard-src/ios/TaskBoard/install.sh
```

The script builds the app and puts it on your phone. If it needs you for something
(sign in to Xcode, turn on Developer Mode, a Trust tap), it stops and says exactly what to do.
Do that, then press ↑ and Return to run it again.

**Every 7 days:** plug in, open Terminal, press ↑ and Return (or paste the line again).

The manual steps below do the same thing by hand.

---

What you need: your Mac, your iPhone, a cable, and your Apple ID.
The first time takes about 30–45 minutes, mostly waiting for Xcode to download.

---

## 1. Install Xcode (one time)

1. On the Mac, open the **App Store** and search **Xcode**. Install it (free, big download).
2. Open Xcode once. If it asks to install extra parts, say yes and tick **iOS**.

## 2. Get the app code onto the Mac

1. Go to the GitHub repo **echt-construction**.
2. Switch to the branch **claude/tradie-task-dashboard-app-sxuw4o**.
3. Click the green **Code** button, then **Download ZIP**. Unzip it.
4. Open the folder **ios → TaskBoard**, then double-click **TaskBoard.xcodeproj**. Xcode opens.

## 3. Sign in (one time)

1. In Xcode: **Xcode menu → Settings → Accounts → +** → Apple ID. Sign in.
2. In the left sidebar, click the blue **TaskBoard** icon at the top.
3. Click **Signing & Capabilities**.
4. Tick **Automatically manage signing**. Set **Team** to your name (Personal Team).
5. Red error about the "bundle identifier"? Change `com.echtconstruction.taskboard`
   to something only you would use, e.g. `com.echtconstruction.taskboard.louis`.

## 4. Put it on the phone

1. Plug the iPhone into the Mac. Unlock it. Tap **Trust**.
2. On the iPhone: **Settings → Privacy & Security → Developer Mode → On**. It restarts.
   (This option only shows up after the phone has been plugged into Xcode once.)
3. In Xcode, at the top middle, pick **your iPhone** from the device list.
4. Press the **▶ Play** button (top left). Wait for it to finish.
5. First time only, the phone says "Untrusted Developer":
   **Settings → General → VPN & Device Management →** your Apple ID **→ Trust**.
6. Open **TaskBoard**. Say **Allow** to Reminders, Alarms, Microphone and Speech.

## 5. Add your Claude key (one time)

1. On the Mac, go to **console.anthropic.com** and sign up.
2. Add some credit. $5 lasts ages: each voice note costs a tiny fraction of a cent.
3. Go to **API Keys → Create Key**, then copy it.
4. Get it to your phone: email it to yourself, or put it in a note.
5. In TaskBoard, tap the **⚙ gear → Paste → Save key**. Then delete that email or note.

## Every 7 days (free Apple account)

The app stops opening after 7 days. Plug the phone in, open Xcode, press **▶**. Done.
**Your tasks are never lost.** They live in Apple Reminders, not in the app.

(A paid Apple Developer account, $149 AUD a year, stretches this to once a year.)

---

## Alarms (AlarmKit)

Real alarm-clock alarms need **iOS 26**. Your phone is older, so for now:

- every reminder still has a time, is **high priority** (!!!), and has a **Reminders alert**
- the app won't save a reminder until it has a time

To switch alarms on:

1. Update the phone: **Settings → General → Software Update** (needs an iPhone 11 or newer).
2. Update Xcode to version 26 or later from the App Store (needs macOS 15.6 or later).
3. Press **▶** again. Alarms are on from then. ⚙ Settings shows "Alarms on".

The app needs iOS 17 or later to install at all.

---

## How it works

| You do | What happens |
|---|---|
| Tap a tile | Opens that list |
| Tap the circle | Ticks it. It stays on the list with a tick. |
| **Clear ticked** (top right) | Hides ticked items. They stay in Reminders as completed. |
| Swipe right on a task | ★ Top 3 for today (a 4th star bumps the oldest) |
| Swipe left on a task | Move it to another tile |
| Long-press a task | Both options in one menu |
| Type + **plus** button | Adds a task (no time) |
| Type + **⏰ button** | Pick a time and it becomes a reminder |
| **Talk** button | Speak, then check the confirm screen and tap Save |

- Each tile is a list in Apple Reminders: **Jobs, Quotes, Money, Admin, Personal**.
  If you already have a Reminders list with one of those names, the app uses it.
- **Today** shows your starred top 3, plus anything due today or overdue.
- Tasks added on the Today screen go into **Jobs** and get a star.
- No signal on site? If Claude can't be reached, **Save as task** keeps what you said.
