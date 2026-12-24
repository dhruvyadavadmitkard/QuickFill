# QuickFill

QuickFill prepares university applications. Students upload their documents once, confirm what was read from them, and
QuickFill uses that confirmed profile to fill application forms. It always stops before submission.

This is an MVP with fictional data. The Leeds Beckett University form is a **local sample**. None of its fields,
courses, intakes or limits has been checked against the university's real form.

## Install and run (Windows)

You need Python 3.11 or newer and an internet connection. No admin rights are needed.

```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1    # once
powershell -ExecutionPolicy Bypass -File scripts\start.ps1    # http://localhost:3000
powershell -ExecutionPolicy Bypass -File scripts\stop.ps1
```

Setup puts portable Node.js and PostgreSQL, the Python environment, a Chromium browser, the database and uploaded files in
`%USERPROFILE%\.quickfill`, outside this folder. To use your own PostgreSQL, set `DATABASE_URL` in `backend\.env` and run
setup with `-SkipPostgres`. Use `start.ps1 -Dev` while editing code. After changing the frontend without `-Dev`, rebuild it
by running setup again.

On macOS or Linux, copy `.env.example` to `backend/.env` and fill in `SECRET_KEY` and `DATABASE_URL`. Then:

```bash
cd backend && pip install -r requirements.txt && playwright install chromium
python -m app.seed && uvicorn app.main:app --port 8000
cd frontend && npm install && npm run build && npm start      # second terminal
```

The macOS and Linux steps have not been tested.

## Demo accounts

Password for all three: `quickfill-demo`. The login page has a button for each.

| Role | Email |
| --- | --- |
| Student | student@quickfill.example |
| Counsellor | counsellor@quickfill.example |
| Administrator | admin@quickfill.example |

## Demo scenarios

**1. Successful preparation.** As the student: Documents, *Load sample documents*. Open and verify each one. The passport is
an image, so it is read with OCR, and its split first and middle names must be checked by hand. Then Applications,
*New application*, answer the two questions, and choose *Fill the form*. Review the report and approve.

**2. Missing document.** Delete the IELTS scorecard, open the application and run the readiness check. Filling is blocked.

**3. Form change.** As the administrator: Form changes, apply *Add a new mandatory field*, then *Scan for changes*.
Automation pauses. Choose *Review mapping*, set the field to *Ask the student*, save and approve. The student then has a new
question to answer before the form can be filled again.

To see a conflict, upload `sample_data/documents/extra/class_12_conflicting_birth_date.pdf`.

To start over, run `python -m app.seed --reset-demo` in `backend`, using the Python in `.quickfill\venv\Scripts`. It deletes
the demo student's data and recreates the sample university, including every application to it.

## AI and mock extraction

| Mode | When | What it does |
| --- | --- | --- |
| Mock | No `GOOGLE_API_KEY` | A local rule-based parser reads the real document text. It understands clearly labelled layouts like the samples, not arbitrary documents. |
| Gemini | `GOOGLE_API_KEY` is set | Sends the document's text (not the image) to Google Gemini and receives structured data. |

The app labels the mode wherever results appear. OCR runs locally in both modes. In both modes a value is dropped if it fails
validation, and its confidence is lowered if its quoted evidence is not in the document. The Gemini path is tested with a
stand-in client, and was run by hand on the sample documents against the live service. Before using it with real students, check your data
processing terms with Google.

## How it fits together

```
frontend/              Next.js, TypeScript, Tailwind. Proxies /api to the backend.
backend/app/
  models.py            Database tables (migrations in backend/migrations, DDL in docs/schema.sql)
  catalog.py           Every student field, its validation and comparison rules
  extraction/          Text and OCR, Gemini extractor, mock extractor, validation pipeline
  profile_service.py   Sources, conflicts, confirmation
  forms_service.py     Form versions, comparison, change reports, approval
  readiness.py         Works out each form value and what blocks filling
  automation.py        Playwright engine
  browser.py           Approved-host guard and form scanner
  replica.py           The local form, standing in for the university's site
  storage.py           Local storage, with the interface to implement for S3
sample_data/documents/ Fictional documents
docs/API.md            Endpoint list. Interactive docs: http://127.0.0.1:8000/docs
```

Rules the code enforces:

- Only values a student has confirmed are put on a form. Missing answers are asked for, never assumed.
- Every automation run scans the form first. A material change pauses it before anything is typed.
- The browser can reach only hosts in `AUTOMATION_ALLOWED_HOSTS`. Add a live portal only with the university's written
  authorisation. The scanner and filler expect the replica's page structure, so a real portal also needs its own adapter.
- There is no code that submits an application. *Submitted* requires staff to enter a confirmation reference.
- Approval is refused if the profile, documents or form changed after filling.

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File scripts\test.ps1     # about 80 seconds, uses temporary databases
```

With QuickFill running, `python tests\ui_walkthrough.py` (in `backend`) performs all three scenarios in the web app. Add
`--show` to watch. It registers a new fictional student each time and adds form versions.

## Before production

- Uploaded files are not encrypted at rest. Move them to private S3 with encryption, and add malware scanning.
- Processing and automation run inside the API process, and the login limit is kept in memory. Use a job queue and Redis
  before running more than one API process.
- There is no email verification, password reset or data-retention policy yet.
- For an online demo with fictional data, see [docs/DEPLOY.md](docs/DEPLOY.md).
- Set `ENVIRONMENT=production`. This requires HTTPS cookies and turns off demo tools, the replica and API docs. Remove the
  demo accounts.
