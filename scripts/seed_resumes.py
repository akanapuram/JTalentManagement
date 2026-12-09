#!/usr/bin/env python3
"""Generate a one-page resume PDF for every Job Application without a file, attach it,
then link files to each applicant's Person Account.
Usage: python3 scripts/seed_resumes.py <org-alias>   (requires reportlab + sf CLI)"""
import json, subprocess, sys, os
from reportlab.lib.pagesizes import letter
from reportlab.pdfgen import canvas

ORG = sys.argv[1] if len(sys.argv) > 1 else 'public-sector'
def q(soql):
    out = subprocess.run(['sf', 'data', 'query', '-o', ORG, '-q', soql, '--json'], capture_output=True, text=True).stdout
    return json.loads(out)['result']['records']

apps = q("SELECT Id, Name, Applicant__r.FirstName, Applicant__r.LastName, Applicant__r.PersonEmail, Applicant__r.Phone, "
         "Applicant__r.PersonMailingCity, Job_Requisition__r.Job_Title__c FROM Job_Application__c")
ids = "','".join(a['Id'] for a in apps)
linked = {r['LinkedEntityId'] for r in q(f"SELECT LinkedEntityId FROM ContentDocumentLink WHERE LinkedEntityId IN ('{ids}')")} if apps else set()
need = [a for a in apps if a['Id'] not in linked]
os.makedirs('/tmp/tm_resumes', exist_ok=True)
for a in need:
    ap, job = a['Applicant__r'], a['Job_Requisition__r']['Job_Title__c'] or 'Candidate'
    name = f"{ap.get('FirstName') or ''} {ap['LastName']}".strip()
    fn = f"/tmp/tm_resumes/{name.replace(' ', '_')}_Resume_{a['Name']}.pdf"
    c = canvas.Canvas(fn, pagesize=letter); W, H = letter; y = H - 72
    c.setFont('Helvetica-Bold', 20); c.drawString(72, y, name); y -= 20
    c.setFont('Helvetica', 10); c.drawString(72, y, ' | '.join(x for x in [ap.get('PersonEmail'), ap.get('Phone'), ap.get('PersonMailingCity')] if x)); y -= 30
    for title, body in [('Objective', f'Seeking the {job} role.'), ('Experience', f'{job} (equivalent role) · 2020 – Present'),
                        ('Education', 'Bachelor’s degree'), ('Skills', 'Communication, analysis, stakeholder management')]:
        c.setFont('Helvetica-Bold', 12); c.drawString(72, y, title); y -= 4; c.line(72, y, W - 72, y); y -= 16
        c.setFont('Helvetica', 10.5); c.drawString(72, y, body); y -= 26
    c.save()
    r = subprocess.run(['sf', 'data', 'create', 'file', '-o', ORG, '-f', fn, '-i', a['Id']], capture_output=True, text=True)
    print(('OK  ' if r.returncode == 0 else 'FAIL ') + a['Name'] + ' ' + name)
subprocess.run(['sf', 'apex', 'run', '-o', ORG, '--file', os.path.join(os.path.dirname(__file__), 'apex', 'backfill_resume_links.apex')], capture_output=True)
print(f'{len(need)} resumes attached; files linked to applicants.')
