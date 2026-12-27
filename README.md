# Kerflo examples

Messy DXFs in. Cut-ready nests out.

[Kerflo](https://kerflo.com) is a nesting API. Send your part drawings and sheet
sizes to `POST /v1/nest`, and get back a layout ready to cut, with the parts
arranged to fit your offcuts and sheets. These examples do that in curl, Python
and Node.

![The example layout: an L-shaped offcut filled with parts, and seven brackets on a new sheet](samples/expected-layout.png)

## Run your first nest

**1. Get a free API key.** [Sign in with your email](https://kerflo.com/sign-in)
and create a key. You get 50 free nests a month, and you don't need a card.
Each run of an example uses one.

**2. Get the examples and set your key.**

```
git clone https://github.com/kerflo-dev/kerflo-examples.git
cd kerflo-examples
export KERFLO_API_KEY=your-key-here
```

**3. Run one.**

curl (needs `bash` and [`jq`](https://jqlang.org)):

```
bash curl/nest.sh
```

Python (3.9 or later):

```
python3 -m venv .venv
source .venv/bin/activate
pip install -r python/requirements.txt
python python/nest.py
```

In Windows PowerShell, three things differ:

- Set your key with `$env:KERFLO_API_KEY = "your-key-here"`, not `export`.
- Type `python`, not `python3`.
- Run `.venv\Scripts\Activate.ps1`, not the `source` line.

Node (18 or later, no packages):

```
node node/nest.mjs
```

All three send the same job and print the same thing:

```
Job 7c2e1a90-4b3d-4f11-9c8a-2d6e5f0a1b33 accepted
bracket: Removed 2 duplicate lines.
bracket: Closed a gap of 0.06 mm.
gusset: Removed 1 duplicate line.
gusset: Closed 2 gaps, the widest 0.08 mm.
Placed 20 parts, 0 left out, on 1 offcut and 1 new sheet
Saved layout.dxf
Saved layout.svg
Check the preview before cutting
```

Open `layout.svg` in a browser to see the layout. `layout.dxf` is the file to
cut from.

**Always check the preview before cutting.**

## What the example does

1. **Submits a job:** 12 brackets and 8 gussets, one L-shaped offcut and one new
   sheet. The API answers straight away with a `job_id`.
2. **Checks on it** every five seconds until its `status` is `completed`.
3. **Downloads the layout** as DXF and SVG. You can also get JSON, a CSV parts
   list and a PDF job sheet.

The drawings in [`samples`](samples) have faults on purpose:

| Drawing | What is wrong with it |
|---|---|
| `bracket.dxf` | One corner is open by 0.06 mm, and two lines are drawn twice |
| `gusset.dxf` | Two corners are open, by 0.05 mm and 0.08 mm, and one line is drawn twice |

Kerflo repairs these and lists each repair under `warnings`. It closes gaps of
up to 0.1 mm unless you ask for more, up to 1 mm.

Offcuts are filled first. Here the offcut takes 13 of the 20 parts, so only 7
brackets need the new sheet. The picture above is
[`expected-layout.svg`](samples/expected-layout.svg). Yours may be arranged a
little differently.

## Use your own drawings

Put your DXF files in `samples`, then change the file names, quantities and
sheet sizes in the example. Sizes are in the job's `units`, `mm` or `in`.

Keep your API key on your own server. Don't put it in a web page or commit it.
Your drawings and layouts are deleted 24 hours after you send the job.

## Links

- [Docs](https://kerflo.com/docs) and [API reference](https://kerflo.com/docs/api)
- [Try the demo](https://kerflo.com/demo) in your browser, no key needed
- [Pricing](https://kerflo.com/#pricing)
- Questions: [hello@kerflo.com](mailto:hello@kerflo.com)

Can't send drawings to an outside API? Kerflo also runs
[on your own servers](https://kerflo.com/#pricing).

The code in this repository is under the [MIT licence](LICENSE). Use of the
Kerflo API is covered by the [Kerflo terms](https://kerflo.com/terms).
