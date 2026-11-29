# Audit log

Entries are appended, newest last. Each says what happened, what was done and
what it affected.

## 2026-11-01: premature freeze commit removed

What happened. On 2026-10-31 at 19:46 -0700 an empty commit (ece10a7,
"prereg signed") and a lightweight tag (prereg-signed) were pushed to the
paper-v2 branch. They were created by a combined check-and-sign command that
Claude supplied, run before Corey had finished reading the merged section.
Corey also understood "signed" to mean a deliberate, formal signature. In this
repository "signed" only means a labelled commit and tag; no cryptographic
signature is involved.

What was done. Corey moved paper-v2 back to e4ac6b8 with a force-push leased
to ece10a7, and deleted the tag. Commit e4ac6b8 (the merge of Corey's
predictions and Claude's prior, 2026-10-31 19:42 -0700) is unchanged. GitHub
may still show ece10a7 by its hash for a while.

What it affected. Nothing measured: no build or measurement existed. The
prediction text did not change. The freeze will be redone deliberately after
arm D (exploratory, no thresholds changed) has been added to the file.

Convention from now on. Checks and actions are separate commands. The word
"freeze" replaces "sign".

## 2026-11-22: B5 outputs written outside hermes-work/

What happened. Hermes ran Card B5 on a different local model (Inkling 2
mini instead of Qwen 3.8-flash-next). The run took about 31 hours. Its STATE
line correctly listed the outputs and their sha256, but it wrote them at the
repo root (scripts/, results/, reports/) instead of hermes-work/, breaking
hard rule 2. Commit eee17c9 therefore contained only that STATE line.

How it was found. Claude's review flagged the files as missing. A find on
the Pi located them at the root, with hashes matching the STATE line.

What was done. Corey moved the five files into hermes-work/; their sha256
did not change. The protected results/manifest.json was not modified. No
data, script or pre-registration text was changed.

Convention from now on. Every check confirms that nothing is left outside
hermes-work/ and that each claimed output exists and matches its stated
sha256.
