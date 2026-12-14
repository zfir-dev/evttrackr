# EvtTrackr

EvtTrackr is a free, open event app that runs natively on Salesforce. People
register for an event on a public page and get a ticket with a QR code, which
is also emailed to them. Organisers track events and tickets in Salesforce,
and staff check attendees in at the door by scanning the QR code with the
Salesforce mobile app.

It needs no external server and stores no Salesforce credentials.

## Repository layout

| Path | What it is |
| --- | --- |
| `packages/sfdx` | The Salesforce app: custom objects, Apex, Lightning web components, flow, email template, site pages, permission sets and unlocked package setup |
| `package.json` | npm workspace root with shortcuts into `packages/sfdx` |

Setup, deployment, scratch org steps and the manual post-deploy steps are in
[packages/sfdx/README.md](packages/sfdx/README.md).

## Common commands

```bash
npm install          # installs packages/sfdx dev dependencies
npm run lint         # ESLint for the LWC and Aura code
npm run test:lwc     # LWC Jest tests
npm run test:sfdx    # Apex tests in your default org (needs the Salesforce CLI, sf)
```

## History

Earlier versions were a Django app (`packages/app`) that synced to Salesforce.
It has been replaced by the native Salesforce app and removed.

## License

EvtTrackr is free and open source under the [MIT License](LICENSE). The
bundled QR code library (qrcode-generator by Kazuhiko Arase) is also MIT
licensed; its licence is in
`packages/sfdx/force-app/main/default/staticresources/qrcodegen/LICENSE`.
