# Security Policy

## Scope

This repository is a harness: scripts that run an AI agent against the RealWorld (Conduit) specification, and the recorded runs. It has no released versions; only the current `main` is maintained. A problem in the Eolent packages themselves belongs in [eolent-dotnet](https://github.com/eolent/eolent-dotnet/security/policy) or [eolent-react](https://github.com/eolent/eolent-react/security/policy).

## Reporting a vulnerability

Please do not report security problems in public issues or discussions.

Use GitHub's private vulnerability reporting: open the **Security** tab of this repository and choose **Report a vulnerability**. Include a description and steps to reproduce.

A recorded run that still contains a secret, a token or personal data (the redaction in `agent/lib/harness.py` and `agent/lib/redact_runs.py` should have removed them) is a security report too: say which file, not what it contains.

We will acknowledge reports as soon as we can and keep you informed about the fix.
