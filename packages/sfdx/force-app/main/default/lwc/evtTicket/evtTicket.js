import { LightningElement, api } from "lwc";
import { loadScript } from "lightning/platformResourceLoader";
import QR_LIBRARY from "@salesforce/resourceUrl/qrcodegen";
import getTicket from "@salesforce/apex/EvtRegistrationController.getTicket";
import { reduceError, readQueryParam } from "c/evtUtils";

const STATUS_THEMES = {
  Registered: "slds-badge slds-theme_info",
  "Checked In": "slds-badge slds-theme_success",
  Cancelled: "slds-badge slds-theme_error"
};

/**
 * Shows a ticket and its QR code. The ticket comes from the ticket-code
 * property, or else from the code query string parameter. The QR code
 * encodes the ticket code and is drawn in the browser with the MIT-licensed
 * qrcode-generator library (static resource qrcodegen).
 */
export default class EvtTicket extends LightningElement {
  @api ticketCode;

  ticket;
  error;
  loading = true;
  qrDataUrl;

  connectedCallback() {
    this.load();
  }

  async load() {
    const code = this.ticketCode || readQueryParam("code");
    if (!code) {
      this.error = "No ticket code was given.";
      this.loading = false;
      return;
    }
    try {
      const [ticket] = await Promise.all([
        getTicket({ code }),
        loadScript(this, QR_LIBRARY + "/qrcode.js")
      ]);
      this.ticket = ticket;
      this.qrDataUrl = buildQrDataUrl(ticket.code);
    } catch (error) {
      this.error = reduceError(error);
    } finally {
      this.loading = false;
    }
  }

  get statusClass() {
    return STATUS_THEMES[this.ticket.status] || "slds-badge";
  }

  get qrAltText() {
    return `QR code for ticket ${this.ticket.code}`;
  }
}

function buildQrDataUrl(text) {
  // Type number 0 picks the smallest QR version that fits; level M
  // survives some damage to a printed or cracked-screen code.
  const qr = window.qrcode(0, "M");
  qr.addData(text);
  qr.make();
  return qr.createDataURL(8, 4);
}
