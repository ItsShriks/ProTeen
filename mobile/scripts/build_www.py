"""
Build www/ (the app's screens) from the real web planner, so the website and
the apps always share one code base:

  ../planner.html -> www/index.html + www/planner.js
  ../Meals.csv    -> www/planner_data.js

Run with: npm run build
"""

import os
import re
import shutil
import sys

MOBILE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(MOBILE)
WWW = os.path.join(MOBILE, "www")

sys.dont_write_bytecode = True
sys.path.insert(0, ROOT)
import planner  # noqa: E402


def main():
    shutil.rmtree(WWW, ignore_errors=True)
    os.makedirs(WWW)

    # Offers are imported in the app, never bundled
    planner.DATA_FILE = os.path.join(WWW, "planner_data.js")
    meals, _ = planner.write_data_file(os.path.join(ROOT, planner.MEALS_FILE), "")

    with open(os.path.join(ROOT, planner.PLANNER_FILE), encoding="utf-8") as f:
        html = f.read()

    # app.js restores saved data first and then loads planner.js
    html, scripts = re.subn(
        r'<script src="planner_data\.js"></script>\s*<script>(.*?)</script>',
        lambda m: write("planner.js", m.group(1).strip() + "\n")
        or '<script src="planner_data.js"></script>\n<script src="app.js"></script>',
        html, flags=re.S,
    )
    html, heads = re.subn("</head>", '<link rel="stylesheet" href="app.css">\n</head>', html, count=1)
    # Same as the iPhone's LaunchScreen.storyboard; app.js removes it when the plan is on screen
    with open(os.path.join(MOBILE, "assets", "logo.svg"), encoding="utf-8") as f:
        logo = f.read()
    html, bodies = re.subn("<body>", lambda m: f"""<body>
<div id="loading">{logo}<strong>ProTeen</strong>
<p>Developed by<b>ItsShriks</b>Shrikar Nakhye</p></div>""", html, count=1)
    if scripts != 1 or heads != 1 or bodies != 1:
        sys.exit("planner.html changed shape: update scripts/build_www.py")

    write("index.html", html)
    shutil.copy(os.path.join(MOBILE, "src", "app.css"), WWW)
    print(f"Built www/ with {len(meals)} meals.")


def write(name, text):
    with open(os.path.join(WWW, name), "w", encoding="utf-8") as f:
        f.write(text)


if __name__ == "__main__":
    main()
