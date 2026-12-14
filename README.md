# ESV Bible - Markdown + OBS Overlay

English Standard Version (ESV) Bible as plain text Markdown files, plus a
browser-based verse overlay for OBS Studio.

## Repository contents

| Path | Description |
|------|-------------|
| `by_book/` | One Markdown file per book (H1 = book, H2 = chapter) |
| `by_chapter/` | One folder per book, one `.md` file per chapter |
| `json/ESV.json` | Source JSON from [Javascripture](https://github.com/javascripture/javascripture/tree/gh-pages/bibles) |
| `esv_data.js` | Pre-extracted verse text used by the overlay (generated from the JSON) |
| `esv_overlay.html` | OBS Browser Source - the on-screen overlay |
| `esv_control.html` | OBS Custom Browser Dock - the control panel |
| `esv_bible_overlay.lua` | Alternative OBS Lua script (standalone, not required for the browser overlay) |
| `extract_bible_by_book.py` | Script that generates `by_book/` from the JSON |
| `extract_bible_by_chapter.py` | Script that generates `by_chapter/` from the JSON |

## OBS Bible Overlay - Installation

### Requirements

- OBS Studio 28 or newer (browser source support required)

### Step 1 - Extract the files

Extract or copy this entire folder somewhere on your computer. All paths are
relative, so it works from any location. For example:

```
C:\obs-plugins\esv-bible\
D:\Church\esv-bible\
~/esv-bible/
```

### Step 2 - Add the overlay to your scene

1. In OBS, open the scene where you want the verse overlay to appear.
2. Add a new **Browser Source**.
3. **Uncheck** "Local file".
4. In the **URL** field, enter the path to `esv_overlay.html` using the
   `file:///` format. Replace backslashes with forward slashes:
   - Windows: `file:///C:/obs-plugins/esv-bible/esv_overlay.html`
   - macOS: `file:///Users/yourname/esv-bible/esv_overlay.html`
   - Linux: `file:///home/yourname/esv-bible/esv_overlay.html`
5. Set **Width** to `1920` and **Height** to `1080` (or match your canvas size).
6. Click **OK**.
7. Make sure the browser source is positioned above your camera/content in the
   source list so it renders on top.

### Step 3 - Add the control dock

1. Go to **View > Docks > Custom Browser Docks**.
2. Add a new dock:
   - **Dock Name**: `ESV Bible`
   - **URL**: same `file:///` path, but pointing to `esv_control.html`:
     `file:///C:/obs-plugins/esv-bible/esv_control.html`
3. Click **Apply**.
4. The dock panel will appear in OBS. You can drag it to any side of the
   interface or leave it floating.

**Important**: Both the browser source and the dock must use the `file:///`
URL format (not the "Local file" checkbox). This ensures they can communicate
with each other.

### Step 4 - Use it

1. In the dock panel, select a **Book** and **Chapter from**. Changing either
   starts a new passage at verse 1 and resets **Chapter to** to the starting
   chapter. **Verse to** starts at 0, meaning through the end of that chapter.
   For a cross-chapter range, choose a later **Chapter to** explicitly, then
   enter the last verse if you do not want the entire ending chapter.
2. Adjust **Overlay color**, **Opacity**, and **Font size** to your liking.
3. Press **Show** to display the verses on screen.
4. If the passage is long, use **Next** / **Prev** to page through.
5. Press **Clear** to hide the overlay.

All settings (book, chapter, colors, font size, etc.) are automatically saved
and restored when you reopen OBS.

### Features

- **66 books** of the ESV Bible
- **Cross-chapter ranges** (e.g. Genesis 1:28 through 3:5)
- **Pagination** with configurable verses per page
- **Adjustable overlay color and opacity**
- **Adjustable font size** with auto-shrink if text overflows
- **Semi-transparent backdrop** that dims the scene behind the text
- **Left-aligned text** with superscript verse numbers
- **Smooth fade-in/fade-out** transitions
- **Settings persistence** across OBS restarts

## Testing the passage selector

With Node.js installed, install Playwright locally and run the browser regression test:

```sh
npm install --no-save --no-package-lock playwright-core
npx playwright-core install chromium
node --test tests/passage-selection.test.mjs
```

You can set `CHROMIUM_PATH` to use an existing Chromium executable instead.

## Regenerating esv_data.js

If you modify `json/ESV.json`, regenerate the data file with Python:

```bash
python generate_esv_data.py
```

Or manually:

```python
import json, re

with open("json/ESV.json", encoding="utf-8") as f:
    data = json.load(f)

result = {}
for name, chapters in data["books"].items():
    ch_list = []
    for ch in chapters:
        verses = []
        for v in ch:
            parts = [c[0] for c in v if not isinstance(c[0], list)]
            text = " ".join(parts)
            text = re.sub(r'\s([?.,;!"](?:\s|$))', r"\\1", text)
            verses.append(text.strip())
        ch_list.append(verses)
    result[name] = ch_list

out = json.dumps(result, ensure_ascii=False, separators=(",", ":"))
with open("esv_data.js", "w", encoding="utf-8-sig") as f:
    f.write("var ESV_DATA = " + out + ";")
```

## Credits

Bible text parsed from [Javascripture's JSON](https://github.com/javascripture/javascripture/tree/gh-pages/bibles).

**Disclaimer**: Please open an issue if you spot parsing errors. The source
JSON contained some formatting peculiarities.
