"""Send a nest job to Kerflo, wait for it to finish, and save the layout.

    pip install -r python/requirements.txt
    export KERFLO_API_KEY=your-key-here
    python python/nest.py
"""

import base64
import os
import sys
import time
from pathlib import Path

import requests

API_URL = os.environ.get("KERFLO_API_URL", "https://api.kerflo.com")
API_KEY = os.environ.get("KERFLO_API_KEY")
SAMPLES = Path(__file__).resolve().parent.parent / "samples"

if not API_KEY:
    sys.exit("Set KERFLO_API_KEY first. Get a free key at https://kerflo.com/sign-in")

session = requests.Session()
session.headers["Authorization"] = f"Bearer {API_KEY}"


def call(method, url, **options):
    response = session.request(method, url, timeout=60, **options)
    if not response.ok:
        sys.exit(f"Kerflo answered {response.status_code}: {response.text}")
    return response


def drawing(name):
    content = base64.b64encode((SAMPLES / name).read_bytes()).decode()
    return {"format": "dxf", "encoding": "base64", "content": content}


job = {
    "units": "mm",
    "spacing": 3,
    "time_limit_seconds": 10,
    "parts": [
        {"id": "bracket", "quantity": 12, "geometry": drawing("bracket.dxf")},
        {"id": "gusset", "quantity": 8, "geometry": drawing("gusset.dxf")},
    ],
    # Offcuts are filled first. New sheets are used only for what is left.
    "offcuts": [
        {
            "id": "offcut-1",
            "outline": [[0, 0], [800, 0], [800, 250], [500, 250], [500, 500], [0, 500]],
        }
    ],
    "sheets": [{"id": "sheet-1", "width": 1000, "height": 500, "quantity": 1}],
}

# 1. Submit the job.
result = call("POST", f"{API_URL}/v1/nest", json=job).json()
print(f"Job {result['job_id']} accepted")

# 2. Check every five seconds until it finishes.
while result["status"] in ("queued", "running"):
    time.sleep(5)
    result = call("GET", f"{API_URL}/v1/jobs/{result['job_id']}").json()

if result["status"] != "completed":
    sys.exit(f"Job {result['status']}: {result['error']['message']}")

for warning in result["warnings"]:
    print(f"{warning['part_id']}: {warning['message']}")

metrics = result["metrics"]
print(
    f"Placed {metrics['parts_placed']} parts, {metrics['parts_unplaced']} left out, "
    f"on {metrics['offcuts_used']} offcut and {metrics['sheets_used']} new sheet"
)

# 3. Download the layout: DXF to cut, SVG to look at.
for kind in ("dxf", "svg"):
    path = Path(f"layout.{kind}")
    path.write_bytes(call("GET", f"{API_URL}/v1/jobs/{result['job_id']}/outputs/{kind}").content)
    print(f"Saved {path}")

print("Check the preview before cutting")
