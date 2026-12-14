import { LightningElement } from "lwc";
import { getBarcodeScanner } from "lightning/mobileCapabilities";
import checkIn from "@salesforce/apex/EvtCheckInController.checkIn";
import { reduceError } from "c/evtUtils";

/**
 * Door check-in. In the Salesforce mobile app it scans the ticket QR code
 * with the camera; anywhere else (or as a fallback) staff type the code.
 */
export default class EvtCheckIn extends LightningElement {
  scanner;
  code = "";
  result;
  error;
  busy = false;

  connectedCallback() {
    this.scanner = getBarcodeScanner();
  }

  get scanAvailable() {
    return Boolean(this.scanner && this.scanner.isAvailable());
  }

  get resultClass() {
    const theme =
      this.result && this.result.success
        ? "slds-theme_success"
        : "slds-theme_warning";
    return `slds-box slds-m-top_medium ${theme}`;
  }

  get manualDisabled() {
    return this.busy || !this.code;
  }

  handleCodeChange(evt) {
    this.code = evt.target.value;
  }

  async handleScan() {
    this.clear();
    try {
      const barcode = await this.scanner.beginCapture({
        barcodeTypes: [this.scanner.barcodeTypes.QR],
        instructionText: "Point the camera at the ticket QR code",
        successText: "Ticket scanned"
      });
      await this.submit(barcode.value);
    } catch (error) {
      if (!error || error.code !== "USER_DISMISSED") {
        this.error = reduceError(error);
      }
    } finally {
      this.scanner.endCapture();
    }
  }

  async handleManual() {
    this.clear();
    await this.submit(this.code);
  }

  async submit(code) {
    this.busy = true;
    try {
      this.result = await checkIn({ code });
      if (this.result.success) {
        this.code = "";
      }
    } catch (error) {
      this.error = reduceError(error);
    } finally {
      this.busy = false;
    }
  }

  clear() {
    this.result = undefined;
    this.error = undefined;
  }
}
