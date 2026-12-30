# 🍽️ ProTeen

[![Python 3](https://img.shields.io/badge/Python-3-blue.svg)](https://www.python.org/downloads/)
![No dependencies](https://img.shields.io/badge/dependencies-none-brightgreen.svg)
![Status](https://img.shields.io/badge/status-in%20development-orange.svg)

Plan a week of meals around your nutrition goals and this week's supermarket offers. ProTeen reads your meals from a CSV file and gives you a calendar, a shopping list and a nutrition report.

**📱 Want it on your phone? [Install ProTeen on Android or iPhone](INSTALL.md)**, step by step and without computer knowledge.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/planner-dark.png">
  <img alt="The ProTeen planner showing a full week of meals with nutrition bars for each day" src="images/planner-light.png">
</picture>

<sub>Screenshots use made-up offers from a "Demo Market" and a slightly shortened meal list.</sub>

## Contents

- [Features](#features)
- [Quick start](#quick-start)
- [Web planner](#web-planner)
- [iOS and Android apps](#ios-and-android-apps)
- [Command-line scheduler](#command-line-scheduler)
- [Your meals (`Meals.csv`)](#your-meals-mealscsv)
- [Supermarket offers](#supermarket-offers)
- [Duplicate ingredients](#duplicate-ingredients)
- [Project files](#project-files)
- [Contributing](#contributing)

## Features

- **Web planner:** fill the week by clicking, dragging or auto-filling, on a computer or a touch screen, in light or dark mode.
- **Nutrition goals:** track protein, calories, fat, carbs, iron and fiber against daily targets.
- **Supermarket offers:** match REWE offers, or offers you type in from any flyer, to your ingredients.
- **Shopping list:** ingredients are merged across meals, including different spellings.
- **Calendar export:** `.ics` files for Apple Calendar, Google Calendar and Outlook.
- **Runs locally:** plain Python 3 and one HTML page, with nothing to install.

## Quick start

You need [Python 3](https://www.python.org/downloads/).

```bash
git clone https://github.com/ItsShriks/ProTeen.git
cd ProTeen
python3 planner.py
```

The planner opens at `http://127.0.0.1:8765` and is only reachable from your own computer. Click **Auto-fill empty** to get a first plan. Stop the server with `Ctrl+C`.

## Web planner

### Plan the week

Click a slot and then a meal, or drag a meal onto the week. Drag a planned meal onto another slot to move it, or to swap the two. On a touch screen, hold a meal briefly before dragging.

Hover over a slot and use ↻ to get another suggestion or × to remove the meal. On a touch screen, both buttons are always visible.

![Meal library with search, filters and tags for ingredients on offer](images/meal-library.png)

- **Auto-fill empty** fills the open slots, **Re-plan week** replaces the whole week and **Clear** empties it. Each can be reversed with **Undo**.
- **Daily goals:** turn the dials, or type a number in the middle.
- **Add meal** saves your own meals with nutrition, ingredients and a recipe. You can edit or delete them later. **Add with AI** copies a prompt for any AI chat; paste the answer back to add one or several meals at once.
- Auto-fill and re-plan choose meals that close the gaps in your daily goals and avoid repeats. With **Prefer offers** ticked, they also favour meals with discounted ingredients.
- Search by meal or ingredient, filter by category, and sort by offers, protein, calories, iron or name.
- Change your targets under **Daily goals**.

### Shop

Discounted items come first, with the store, offer price and regular price. Tick items off as you go.

![Weekly averages next to a shopping list with discounted items first](images/shopping-list.png)

**Copy** includes the offer details. **Download** saves a plain `shopping_list.txt`.

### Check your nutrition

**Nutrition report** compares each day with your goals, without writing any files.

![Nutrition report with a daily breakdown](images/nutrition-report.png)

### Save

**Save to ProTeen** writes the week you're viewing into the project folder, replacing the previous files:

| File | Contents |
| :--- | :--- |
| `meal_plan.ics` | Calendar events with nutrition details and recipes |
| `shopping_list.txt` | One ingredient per line, sorted (works with `Shopping.shortcut`) |
| `nutrition_report.txt` | Daily breakdown and averages against your goals |

**Export .ics** downloads only the calendar. Your plan is also kept in the browser, so it's there next time.

### Options

| Option | Description |
| :--- | :--- |
| `--port 9000` | Use another port (default: `8765`) |
| `--no-open` | Don't open the browser |
| `--meals FILE` | Use another meals file |
| `--discounts FILE` | Use another offers file |
| `--static` | Open the planner as a file, without a server. **Save to ProTeen** and **Nutrition report** need the server. |

## iOS and Android apps

[`mobile/`](mobile/) turns the web planner into an app for iPhone, iPad and Android. It works offline, keeps your plan on the device, adds your meals to your phone's calendar and the shopping list to your reminders, saves what you ate to Apple Health, and shares the calendar file, shopping list and nutrition report through the phone's share menu. See [mobile/README.md](mobile/README.md) for how to build it.

## Command-line scheduler

`scheduler.py` creates the same three files without the web planner. By default it picks random meals for the next 7 days:

```bash
python3 scheduler.py
```

Choose the dates:

```bash
python3 scheduler.py --start-date 2026-01-15 --end-date 2026-01-21
```

Pick meals by nutrition instead of at random:

```bash
python3 scheduler.py --nutritional-mode --protein-goal 100
```

> [!NOTE]
> Nutritional mode scores each day separately, so it picks the same meals every day. For a varied week, use auto-fill in the web planner.

Set meal times, either fixed or as a range to pick from:

```bash
python3 scheduler.py --breakfast-time 08:00 --dinner-time 19:00-21:00
```

| Option | Short | Default |
| :--- | :--- | :--- |
| `--input` | `-i` | `Meals.csv` |
| `--start-date` | `-sd` | tomorrow |
| `--end-date` | `-ed` | 7 days from today |
| `--breakfast-time` | `-bt` | `06:00-10:00` |
| `--lunch-time` | `-lt` | `11:00-14:00` |
| `--snack-time` | `-st` | `17:00-19:00` |
| `--dinner-time` | `-dt` | `20:00-22:00` |
| `--nutritional-mode` | `-nm` | off |
| `--protein-goal` | | `80` g |
| `--kcal-goal` | | `2000` kcal |
| `--fat-goal` | | `60` g |
| `--carbs-goal` | | `250` g |
| `--iron-goal` | | `18` mg |
| `--fiber-goal` | | `25` g |

### Import into your calendar

On a Mac, double-click `meal_plan.ics` and choose a calendar. In Google Calendar or Outlook, use the import option in the calendar settings. Each event's description lists the nutrition values.

## Your meals (`Meals.csv`)

Edit `Meals.csv` to use your own meals, then refresh the planner. Column names must match exactly:

| Column | Description | Example |
| :--- | :--- | :--- |
| `TITLE` | Name of the meal | `Paneer Tikka Masala` |
| `TOTAL_HOURS` | Length of the calendar event in hours | `1.5` |
| `CATEGORY` | `Breakfast`, `Lunch`, `Snack` or `Dinner` | `Dinner` |
| `Ingredients` | Comma-separated list, in quotes | `"Paneer, Onion, Tomato"` |
| `Protein_g` | Protein in grams | `20` |
| `KCal` | Calories | `480` |
| `Fat_g` | Fat in grams | `32` |
| `Carbs_g` | Carbohydrates in grams | `26` |
| `Iron_mg` | Iron in milligrams | `3.5` |
| `Fiber_g` | Fiber in grams | `5.0` |
| `AUTO_PLAN` | Optional. `no` keeps a meal out of automatic plans, so it's only used when you pick it | `no` |
| `SatFat_g`, `Sugar_g` | Optional. Saturated fat and sugar in grams | `16` |
| `Sodium_mg`, `Calcium_mg`, `Potassium_mg`, `Magnesium_mg`, `Zinc_mg`, `VitaminC_mg` | Optional. In milligrams | `420` |
| `VitaminB12_ug` | Optional. In micrograms | `0.8` |

You can also add meals in the planner itself with **Add meal**. Those are kept in your browser or app, not in `Meals.csv`.

Nutrition values are per serving. To offer a meal in several categories, add one row per category.

## Supermarket offers

`discounts.py` matches offers with German product names to your ingredients and saves them to `discounts.json`. Refresh the planner to see them.

### Any store

Type offers from a flyer into a CSV file. Only `store`, `title` and `price` are required:

```csv
store,title,price,regularPrice,subtitle
Lidl,Milbona Paneer,2.49,2.99,200g
Aldi,Kichererbsen,0.69,,Dose
```

```bash
python3 discounts.py --manual offers.csv
```

### REWE

1. Find your market ID:

   ```bash
   python3 discounts.py --postcode 53757
   ```

2. Get the client certificate, once. REWE's offers API only answers requests made with the certificate built into its Android app, which isn't included here. Follow the [rewerse-engineering guide](https://github.com/ByteSizedMarius/rewerse-engineering/tree/main/docs) and put `certificate.pem` and `private.key` in this folder. Git ignores both files.

3. Fetch the offers:

   ```bash
   python3 discounts.py --market 1940302 --market-name "REWE Beuel"
   ```

Add `--manual offers.csv` to combine REWE with other stores.

> [!WARNING]
> This API is unofficial and undocumented. It may stop working without notice, and you are responsible for making sure your use complies with REWE's terms.

### New ingredients

If a new ingredient never shows offers, add its German keywords to `INGREDIENT_KEYWORDS` in `discounts.py`.

## Duplicate ingredients

Shopping lists merge different names for the same ingredient:

- **Upper and lower case:** `bay leaf` and `Bay Leaf`
- **Plurals:** `Tomato` and `Tomatoes`
- **Typos and synonyms:** `Avacado` and `Avocado`, `Rajma` and `Kidney Beans`

See what gets merged in your `Meals.csv`:

```bash
python3 ingredients.py
```

To merge two more names, add them to `ALIASES` in `ingredients.py`.

## Project files

| File | Purpose |
| :--- | :--- |
| `planner.py` | Local server for the web planner |
| `planner.html` | The web planner |
| `scheduler.py` | Command-line scheduler |
| `discounts.py` | Fetches offers and matches them to ingredients |
| `ingredients.py` | Merges duplicate ingredient names |
| `Meals.csv` | Your meals |
| `Recipes.md` | A short recipe for each meal, shown in the calendar notes |
| `Shopping.shortcut` | Apple Shortcut that works with `shopping_list.txt` |
| `mobile/` | iOS and Android apps |
| `images/` | Screenshots for this README |

## Contributing

ProTeen is under active development. Issues, suggestions and pull requests are welcome.
