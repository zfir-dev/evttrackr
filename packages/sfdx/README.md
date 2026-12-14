# EvtTrackr for Salesforce

EvtTrackr runs events inside Salesforce. People register for an event on a
public page and get a ticket with a QR code. Organisers track events and
tickets in Salesforce, and staff scan the QR codes at the door with the
Salesforce mobile app.

This is the native replacement for the Django app in `packages/app`. It needs
no external server and no stored Salesforce credentials.

## What's in it

| Part | Metadata |
| --- | --- |
| Events | `evttrackr_EvtTrackrEvent__c`: start and end, venue, description, capacity, Registration Open, Registration URL (formula) |
| Tickets | `evttrackr_EvtTrackrTicket__c`: event, attendee name and email, unique ticket code, Status (Registered, Checked In, Cancelled), Checked In At, Ticket URL (formula) |
| Settings | `evttrackr_Settings__c` hierarchy custom setting: public page URLs and the optional email sender address |
| Public registration | `evtRegister` LWC, `EvtRegister` Visualforce page, `EvtTrackrOut` Lightning Out app, `EvtRegistrationController` Apex |
| Ticket and QR code | `evtTicket` LWC and `EvtTicket` page. The QR code is drawn in the browser by the MIT-licensed [qrcode-generator](https://github.com/kazuhikoarase/qrcode-generator) 2.0.4 (static resource `qrcodegen`, licence included) |
| Check-in | `evtCheckIn` LWC on the **Check-In** tab, `EvtCheckInController` Apex. Scans with the camera in the Salesforce mobile app and falls back to typing the code |
| Ticket email | `EvtTrackr_Send_Ticket_Email` record-triggered flow (async path) calls `EvtTicketEmailService`, which sends the `EvtTrackr_Ticket` email template |
| Tickets created in Salesforce | `EvtTicketTrigger` fills in a code and the Registered status |
| App | **EvtTrackr** Lightning app with tabs, list views, layouts and record pages |
| Access | `EvtTrackr_Admin` (organisers and door staff) and `EvtTrackr_Guest` (site guest user) permission sets |

### How registration works

1. An organiser creates an event, ticks **Registration Open** and shares its
   **Registration URL** (`.../EvtRegister?eventId=<event id>`).
2. The attendee enters their name and email. `EvtRegistrationController`
   checks the input, locks the event row, refuses a full or ended event or a
   second registration with the same email, and creates the ticket with a
   random code from `Crypto.generateAesKey` (for example `3F9A-0C21-B7E4-58D0`).
3. The page shows the ticket and its QR code straight away. The flow then
   emails the attendee their code and a link to `.../EvtTicket?code=<code>`.
4. At the door, staff open **Check-In**, scan the QR code (or type the code)
   and the ticket becomes Checked In. A second scan says it's already checked
   in. Cancelled tickets are refused.

### Security model

- The guest user gets **no object or field access**. `EvtTrackr_Guest` grants
  only the two pages and `EvtRegistrationController`.
- `EvtRegistrationController` runs `without sharing` so it can read open events
  and create tickets for the guest. It only reads events with Registration
  Open ticked, only inserts tickets, validates every input and returns small
  DTOs with the fields the pages show (never the attendee email or record IDs
  of tickets).
- A ticket is looked up publicly only by its 64-bit random code, which is the
  secret in the QR code.
- Check-in runs `with sharing` in user mode, so only users with edit access
  to tickets (for example through `EvtTrackr_Admin`) can check people in.
- Because no record access is shared with the guest user, no guest sharing
  rules are needed.

## Local development

```bash
cd packages/sfdx
npm install --workspaces=false   # keeps node_modules in this folder
npm run lint                     # ESLint for LWC and Aura
npm run test:unit                # LWC Jest tests
npm run test:unit:coverage
```

## Scratch org

You need a Dev Hub (any production or Developer Edition org with Dev Hub
switched on in Setup).

```bash
cd packages/sfdx
sf org login web --set-default-dev-hub --alias evt-devhub
sf org create scratch --definition-file config/project-scratch-def.json --alias evttrackr --set-default --duration-days 7
sf project deploy start
sf org assign permset --name EvtTrackr_Admin
sf apex run --file scripts/apex/sample-data.apex
sf apex run test --test-level RunLocalTests --code-coverage --result-format human --wait 20
sf org open
# when you're done
sf org delete scratch --target-org evttrackr --no-prompt
```

## Deploy to an org

Straight from source:

```bash
sf project deploy start --target-org <alias> --test-level RunLocalTests
```

Or as an unlocked package (`sfdx-project.json` is already set up for one):

```bash
sf package create --name EvtTrackr --package-type Unlocked --path force-app --no-namespace --target-dev-hub evt-devhub
sf package version create --package EvtTrackr --installation-key-bypass --code-coverage --wait 30 --target-dev-hub evt-devhub
sf package version promote --package "EvtTrackr@1.0.0-1" --target-dev-hub evt-devhub
sf package install --package "EvtTrackr@1.0.0-1" --target-org <alias> --wait 20
```

`sf package create` adds the package ID to `packageAliases` in
`sfdx-project.json`. Commit that change.

## Manual steps after deploying

These can't be deployed as metadata because they depend on your org's domain
and users.

1. **Permission sets for staff.** Assign **EvtTrackr Admin** to organisers
   and door staff (`sf org assign permset --name EvtTrackr_Admin --on-behalf-of <username>`).
2. **Email.** In Setup, set **Deliverability** to *All email*. Add and verify
   an **Organization-Wide Email Address** (the flow runs as the Automated
   Process user, which must send from one). Either mark it as the default
   no-reply address or put it in **EvtTrackr Settings > Sender Address**.
3. **Public site.** In Setup > **Sites**, register a Sites domain if you
   don't have one, then create a site:
   - Site label `EvtTrackr`, default web address (path) `events`.
   - **Active Site Home Page**: `EvtRegister`.
   - Tick **Active**, and keep **Assign new records created by guest users to
     the default owner** on (tickets created by guests are owned by that
     user).
   - Under **Public Access Settings > View Users**, open the site guest user
     and assign the **EvtTrackr Guest** permission set. If the pages show
     "Authorization Required", also add `EvtRegister` and `EvtTicket` under
     the site's **Visualforce Pages**.
4. **EvtTrackr Settings.** In Setup > Custom Settings > EvtTrackr Settings >
   Manage, create the org default:
   - Register Page URL: `https://<your-site-domain>/events/EvtRegister`
   - Ticket Page URL: `https://<your-site-domain>/events/EvtTicket`
   - Sender Address (optional, see step 2)
5. **Mobile check-in.** In Setup > Salesforce Mobile App > **Mobile
   Navigation**, add the **Check-In** tab (or open the EvtTrackr app in the
   mobile app). QR scanning only works in the Salesforce mobile app; in a
   browser staff type the code instead.
6. **Open an event.** Tick **Registration Open** on the event and share its
   **Registration URL**.

### Using Experience Cloud instead

`evtRegister` and `evtTicket` are also exposed to Experience Builder. On an
Experience Cloud site, drop them on two public pages; with the Event ID or
Ticket Code property left blank they read `eventId` or `code` from the URL.
Assign **EvtTrackr Guest** to the site's guest user, give the guest user access
to `EvtRegistrationController` (the permission set does this), and point the
EvtTrackr Settings URLs at those pages.

## Upgrade notes

- The ticket Status values are now Registered, Checked In and Cancelled. The
  old "Not registered" value is removed from the restricted picklist, so
  existing records that use it keep it as an inactive value. Update them to
  one of the new values after deploying.
- The Django app in `packages/app` still exists and is not changed. Retire it
  once this app is live.
