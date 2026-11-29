# Security Policy

## Supported Versions

Passage is pre-release (0.x). Only the latest release receives security fixes;
upgrade to the newest 0.x before reporting.

| Version          | Supported |
| ---------------- | --------- |
| latest 0.x       | ✅        |
| older releases   | ❌        |

## Reporting a Vulnerability

**Do not open a public issue.** Report privately via
[GitHub Security Advisories](https://github.com/vapor-community/passage/security/advisories/new).

Please include affected version, a description of the issue, reproduction steps
or a proof of concept, and impact (e.g. auth bypass, token leakage).

What to expect:
- Acknowledgement within 3 business days.
- An assessment and planned fix timeline within 10 business days.
- A coordinated release and published advisory (with CVE where applicable);
  reporters are credited unless they prefer otherwise.

## Scope

In scope: this repository and its companion packages (passage-fluent,
passage-imperial, passage-mailgun, passage-webauthn). Vulnerabilities in
upstream dependencies (Vapor, JWTKit, Fluent, Imperial) should be reported
to those projects.
