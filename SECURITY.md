# Security policy

Sonara has no account, no backend and no embedded secrets. Network
calls go only to Audius, Internet Archive and LRCLIB over HTTPS, plus
artwork hosts those APIs return. Library data stays on device unless
the user exports a backup file themselves.

To report a vulnerability, open a GitHub issue with the label
`security` or contact the maintainer through the repository. Please
do not include private data or credentials in reports. Reports are
acknowledged as soon as practical; fixes ship in a patch release
with a changelog entry.
