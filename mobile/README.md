# ProTeen for iOS and Android

One [Capacitor](https://capacitorjs.com) app for both platforms. Its screens are built from [`../planner.html`](../planner.html) and [`../Meals.csv`](../Meals.csv), so changes to the web planner reach the apps the next time you build.

## What you need

- [Node.js](https://nodejs.org) 24 or newer, and Python 3
- **iOS:** a Mac with Xcode from the App Store
- **Android:** [Android Studio](https://developer.android.com/studio)

Open Xcode or Android Studio once after installing, so it can finish its own setup.

## Build and run

Install the packages, once:

```bash
npm install
```

Build the app and open it in Xcode:

```bash
npm run ios
```

Or in Android Studio:

```bash
npm run android
```

Then choose a simulator or your phone and press Run. To use your own iPhone, first select your Apple account under **App > Signing & Capabilities > Team**. The iPhone also needs Developer Mode (**Settings > Privacy & Security**), and with a free account you have to trust yourself once under **Settings > General > VPN & Device Management**. With a free account, the app stops opening after 7 days and has to be installed again.

After changing `planner.html`, `Meals.csv`, `Recipes.md` or anything in `src/`, run the command again.

## How it differs from the web planner

- **Four tabs:** Plan (one day at a time), Meals, Shopping and Nutrition.
- **Add to Calendar** asks which calendar to use, then adds the week with nutrition, ingredients and recipe in the notes. Do it again after changing your plan to update it. Only events that ProTeen added are ever changed.
- **Add to Reminders** (iPhone) puts what's still to buy into the Reminders list you choose. Each note says when you're cooking with it. Items that are already in the list aren't added twice, and items you typed yourself are never changed. On Android, **Remind me** adds one calendar event with the list and an alert, because Android has no shared reminders app.
- **Water** has quick amounts, a daily goal and the last 7 days. On iPhone it's synced with Apple Health, including water logged in other apps. On Android it stays in the app.
- **Settings** (gear button) keeps the calendar and Reminders list you chose, so you're only asked once.
- **Love notes** are flirty notifications four times a day (8:00, 10:30, 16:30 and 19:30), on once the phone allows notifications. There is no switch in the app yet. The lines are in `src/notes.js`.
- **Liquid Glass:** on iOS 26 and later, the tab bar is Apple's own. Older iPhones and Android get a similar one drawn by the app.
- **Open Apple Health** goes to Health's Nutrition section. Apple doesn't document that link, so it may stop working after an iOS update.
- **Ate it** (iPhone) saves that one meal's nutrition to Apple Health. Tap it again to remove it. Planned meals are never sent to Health on their own, and the app doesn't read your health data.
- **Share week** sends the calendar, shopping list and nutrition report to other apps. It replaces **Save to ProTeen**.
- **Offers** are imported. Make `discounts.json` on your computer with [`discounts.py`](../README.md#supermarket-offers), send it to your phone, then tap **Import offers**.
- **Meals** are built into the app. To change them, edit `Meals.csv` and build again.
- Plans stay on the device and don't sync with the web planner.

## Files

| File | Purpose |
| :--- | :--- |
| `src/app.js` | Connects the planner to the phone: sharing, storage, vibration, back button |
| `ProTeenCalendarPlugin.swift`, `.java` | Native calendar and shopping reminders, in the iOS and Android projects |
| `ProTeenTabsPlugin.swift` | The Liquid Glass tab bar |
| `ProTeenLoadingPlugin.swift` | Keeps the loading screen up until the plan is drawn. Its text is in `LaunchScreen.storyboard` (iPhone) and `scripts/build_www.py` (Android) |
| `CalendarPicker.swift` | The iPhone sheet for choosing a calendar or list |
| `ProTeenHealthPlugin.swift` | Saves eaten meals to Apple Health |
| `src/report.js` | Nutrition report, identical to the one from `scheduler.py` |
| `src/offers.js` | Checks imported offers |
| `src/app.css` | Phone layout and space for the notch |
| `scripts/build_www.py` | Builds the app's screens from the web planner |
| `assets/` | Icon artwork |
| `ios/`, `android/` | The Xcode and Android Studio projects |

`www/` is generated, so don't edit it by hand.

Run the tests:

```bash
npm test
```
